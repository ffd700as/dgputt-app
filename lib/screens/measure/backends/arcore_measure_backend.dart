import 'package:dgputt/screens/measure/backends/measure_ar_backend.dart';
import 'package:dgputt/services/measure_ar_codec.dart';
import 'package:dgputt/services/measure_ar_types.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart' show PlatformViewHitTestBehavior;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:vector_math/vector_math_64.dart';

/// [MeasureArBackend] on ARCore via the app's own native view
/// (`android/.../measure/`): a Kotlin PlatformView that runs the ARCore
/// session and a minimal unlit GLES renderer reproducing SceneKit's node
/// and geometry conventions, bridged over a per-view method channel using
/// [MeasureArCodec] shapes.
///
/// The native side owns camera permission and the Google Play Services for
/// AR install flow, reporting failures through `onSessionFailed` exactly
/// like a denied camera does on iOS.
class ArcoreMeasureBackend extends MeasureArBackend {
  static const String _viewType = 'com.dgputt/measure_ar_view';

  MethodChannel? _channel;
  bool _disposed = false;

  @override
  bool get supportsPlaneOriginReprojection => false;

  @override
  bool get supportsWorldOriginAnchor => true;

  @override
  bool get prefersDepthHits => true;

  /// Android renders Roboto at 14 local units with an average glyph advance
  /// of roughly half that size. This keeps adjacent text nodes connected
  /// instead of using SceneKit's much wider estimate.
  @override
  double get textCharacterWidthUnits => 7;

  /// Hybrid composition, explicitly: the native view is a GLSurfaceView,
  /// and the default texture-layer mode may fall back to virtual-display
  /// embedding where SurfaceViews render black.
  @override
  Widget buildView() => PlatformViewLink(
    viewType: _viewType,
    surfaceFactory: (context, controller) => AndroidViewSurface(
      controller: controller as AndroidViewController,
      gestureRecognizers: const <Factory<OneSequenceGestureRecognizer>>{},
      hitTestBehavior: PlatformViewHitTestBehavior.opaque,
    ),
    onCreatePlatformView: (params) {
      final controller = PlatformViewsService.initExpensiveAndroidView(
        id: params.id,
        viewType: _viewType,
        layoutDirection: TextDirection.ltr,
      );
      controller.addOnPlatformViewCreatedListener(params.onPlatformViewCreated);
      controller.addOnPlatformViewCreatedListener(_onViewCreated);
      controller.create();
      return controller;
    },
  );

  void _onViewCreated(int viewId) {
    if (_disposed) return;
    final channel = MethodChannel('${_viewType}_$viewId');
    _channel = channel;
    channel.setMethodCallHandler(_onEvent);
    // The native view waits for this explicit start before running the
    // permission/install/session flow, so onReady and onSessionFailed can
    // never fire before the handler above is installed and be dropped.
    _invoke('start', null);
  }

  Future<Object?> _onEvent(MethodCall call) async {
    if (_disposed) return null;
    switch (call.method) {
      case 'onReady':
        onReady?.call();
      case 'onSessionFailed':
        final map = (call.arguments as Map).cast<Object?, Object?>();
        onSessionFailed?.call(switch (map['reason']) {
          'arCoreUnavailable' => MeasureArFailureReason.arCoreUnavailable,
          'deviceIncompatible' => MeasureArFailureReason.deviceIncompatible,
          _ => MeasureArFailureReason.cameraPermission,
        });
      case 'onTrackingChanged':
        final map = (call.arguments as Map).cast<Object?, Object?>();
        onTrackingChanged?.call(
          MeasureArCodec.decodeTrackingState(map['state']),
        );
      case 'onPlaneChanged':
        onPlaneChanged?.call(MeasureArCodec.decodePlane(call.arguments));
      case 'onPlaneRemoved':
        final map = (call.arguments as Map).cast<Object?, Object?>();
        onPlaneRemoved?.call(map['id'] as String);
    }
    return null;
  }

  /// Fire-and-forget scene call. Channel calls stay strictly ordered, so
  /// not awaiting keeps the driver code synchronous (like the SceneKit
  /// node setters on iOS) without reordering risk; failures after teardown
  /// are ignored.
  void _invoke(String method, Object? arguments) {
    _channel?.invokeMethod<void>(method, arguments).catchError((_) {});
  }

  @override
  void applyNodeUpdates(List<MeasureArNodeUpdate> updates) {
    if (updates.isEmpty) return;
    _invoke('updateNodes', {
      'updates': MeasureArCodec.encodeNodeUpdates(updates),
    });
  }

  @override
  Future<Matrix4?> cameraPose() async {
    final channel = _channel;
    if (channel == null || _disposed) return null;
    try {
      final pose = await channel.invokeMethod<Object?>('getCameraPose');
      if (pose == null) return null;
      return MeasureArCodec.decodeMatrix4(pose);
    } on PlatformException {
      return null;
    }
  }

  @override
  Future<List<MeasureArHit>> hitTestScreenCenter() async {
    final channel = _channel;
    if (channel == null || _disposed) return const [];
    try {
      final hits = await channel.invokeMethod<Object?>('hitTestCenter');
      if (hits == null) return const [];
      return MeasureArCodec.decodeHits(hits);
    } on PlatformException {
      return const [];
    }
  }

  @override
  Future<Vector3?> setOriginAnchor(Vector3 position) async {
    final channel = _channel;
    if (channel == null || _disposed) return null;
    try {
      final value = await channel.invokeMethod<Object?>('setOriginAnchor', {
        'position': MeasureArCodec.encodeVector3(position),
      });
      return value == null ? null : MeasureArCodec.decodeVector3(value);
    } on PlatformException {
      return null;
    }
  }

  @override
  Future<Vector3?> originAnchorPosition() async {
    final channel = _channel;
    if (channel == null || _disposed) return null;
    try {
      final value = await channel.invokeMethod<Object?>('getOriginAnchor');
      return value == null ? null : MeasureArCodec.decodeVector3(value);
    } on PlatformException {
      return null;
    }
  }

  @override
  void clearOriginAnchor() => _invoke('clearOriginAnchor', null);

  @override
  void addNode({
    required String name,
    MeasureArGeometry? geometry,
    String? parentName,
    Vector3? position,
    Matrix4? transform,
    bool hidden = false,
  }) {
    _invoke('addNode', {
      'name': name,
      if (parentName != null) 'parent': parentName,
      if (geometry != null) 'geometry': MeasureArCodec.encodeGeometry(geometry),
      if (position != null) 'position': MeasureArCodec.encodeVector3(position),
      if (transform != null)
        'transform': MeasureArCodec.encodeMatrix4(transform),
      'hidden': hidden,
    });
  }

  @override
  void setPosition(String name, Vector3 position) {
    _invoke('setPosition', {
      'name': name,
      'position': MeasureArCodec.encodeVector3(position),
    });
  }

  @override
  void setTransform(String name, Matrix4 transform) {
    _invoke('setTransform', {
      'name': name,
      'transform': MeasureArCodec.encodeMatrix4(transform),
    });
  }

  @override
  void setHidden(String name, bool hidden) {
    _invoke('setHidden', {'name': name, 'hidden': hidden});
  }

  @override
  void setMaterial(String name, MeasureArMaterial material) {
    _invoke('setMaterial', {
      'name': name,
      ...MeasureArCodec.encodeMaterial(material),
    });
  }

  @override
  void removeNode(String name) {
    _invoke('removeNode', {'name': name});
  }

  @override
  void dispose() {
    // The AndroidView leaving the tree tears down the native session; this
    // just stops event delivery into a dead widget tree.
    _disposed = true;
    _channel?.setMethodCallHandler(null);
    _channel = null;
  }
}
