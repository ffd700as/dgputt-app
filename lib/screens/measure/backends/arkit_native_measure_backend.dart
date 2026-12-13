import 'package:dgputt/screens/measure/backends/measure_ar_backend.dart';
import 'package:dgputt/services/measure_ar_codec.dart';
import 'package:dgputt/services/measure_ar_types.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:vector_math/vector_math_64.dart';

/// [MeasureArBackend] on ARKit via the app's own native view
/// (`ios/Runner/Measure/`): a Swift PlatformView running the ARSession and
/// an `ARSCNView` whose `SCNNode` tree reproduces the same node and
/// geometry conventions the Android renderer imitates, bridged over a
/// per-view method channel using [MeasureArCodec] shapes.
///
/// This replaces the arkit_plugin backend, which could not reach LiDAR at
/// all: the package exposes no scene reconstruction, no mesh anchors and no
/// `ARRaycastQuery`, and its only depth path serializes an entire depth map
/// over the method channel. On a LiDAR device this backend raycasts against
/// the reconstructed mesh - `MeasureArHitKind.mesh`, a real measured
/// surface the reticle can sit on - and reduces `ARFrame.sceneDepth`
/// natively into the bulk ground samples the observation grid locks heights
/// from. The two are deliberately distinct: the mesh is voxel-smoothed and
/// lags, only the per-frame depth map is measurement.
class ArkitNativeMeasureBackend extends MeasureArBackend {
  static const String _viewType = 'com.dgputt/measure_ar_view';

  MethodChannel? _channel;
  bool _disposed = false;
  bool _lidarSupported = false;
  bool _lidarActive = false;

  /// The basket's `ARAnchor` is the single origin authority here. ARKit
  /// relocalizes it with the world map, which is what the origin is for,
  /// and it moves for one reason only.
  @override
  bool get supportsWorldOriginAnchor => true;

  /// Off, precisely because [supportsWorldOriginAnchor] is on. Two
  /// authorities fight: a plane refinement would re-project the origin
  /// while the world anchor, which knows nothing of that correction, pulls
  /// it back on the next tick - visible as ring jitter, and as plane
  /// corrections quietly undoing themselves. ARKit plane anchors are
  /// coherent enough to re-project against, but the world anchor is the
  /// better of the two and only one of them can be in charge.
  @override
  bool get supportsPlaneOriginReprojection => false;

  /// Only once mesh raycasts are actually running. Without LiDAR every hit
  /// is a fitted plane, an estimated plane or a feature point, and promoting
  /// measured-surface kinds that can never arrive would just reorder an
  /// unchanged list.
  @override
  bool get prefersDepthHits => _lidarActive;

  @override
  bool get supportsBulkGroundSampling => _lidarSupported;

  @override
  bool get bulkGroundSamplingActive => _lidarActive;

  /// Whether this device has a LiDAR scanner at all - false on every
  /// non-Pro iPhone, where the admin switch has nothing to toggle.
  bool get lidarSupported => _lidarSupported;

  /// Fired when the native side reports its LiDAR capability at startup, or
  /// confirms a switch. The screen repaints its admin control from this.
  void Function()? onLidarChanged;

  @override
  Widget buildView() => UiKitView(
    viewType: _viewType,
    onPlatformViewCreated: _onViewCreated,
    creationParamsCodec: const StandardMessageCodec(),
  );

  void _onViewCreated(int viewId) {
    if (_disposed) return;
    final channel = MethodChannel('${_viewType}_$viewId');
    _channel = channel;
    channel.setMethodCallHandler(_onEvent);
    // The native view waits for this explicit start before running the
    // permission/session flow, so onReady and onSessionFailed can never
    // fire before the handler above is installed and be dropped.
    _invoke('start', null);
  }

  Future<Object?> _onEvent(MethodCall call) async {
    if (_disposed) return null;
    switch (call.method) {
      case 'onReady':
        final map = (call.arguments as Map?)?.cast<Object?, Object?>();
        _lidarSupported = map?['lidarSupported'] as bool? ?? false;
        _lidarActive = map?['lidarActive'] as bool? ?? false;
        onLidarChanged?.call();
        onReady?.call();
      case 'onLidarChanged':
        final map = (call.arguments as Map).cast<Object?, Object?>();
        _lidarSupported = map['lidarSupported'] as bool? ?? _lidarSupported;
        _lidarActive = map['lidarActive'] as bool? ?? false;
        onLidarChanged?.call();
      case 'onSessionFailed':
        final map = (call.arguments as Map).cast<Object?, Object?>();
        onSessionFailed?.call(switch (map['reason']) {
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
  /// not awaiting keeps the driver code synchronous without reordering
  /// risk; failures after teardown are ignored.
  void _invoke(String method, Object? arguments) {
    _channel?.invokeMethod<void>(method, arguments).catchError((_) {});
  }

  @override
  Future<void> setBulkGroundSampling(bool enabled) async {
    final channel = _channel;
    if (channel == null || _disposed || !_lidarSupported) return;
    try {
      // The native side answers with the state it actually reached, so a
      // reconfigure that failed cannot leave Dart believing LiDAR is on.
      final active = await channel.invokeMethod<bool>('setLidarEnabled', {
        'enabled': enabled,
      });
      _lidarActive = active ?? false;
      onLidarChanged?.call();
    } on PlatformException {
      // Leave the last known state alone; the native side will re-announce
      // through onLidarChanged if it recovers.
    }
  }

  @override
  Future<List<Vector3>> drainGroundSamples() async {
    final channel = _channel;
    if (channel == null || _disposed || !_lidarActive) return const [];
    try {
      final samples = await channel.invokeMethod<Object?>('drainGroundSamples');
      return MeasureArCodec.decodeGroundSamples(samples);
    } on PlatformException {
      return const [];
    }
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
  void applyNodeUpdates(List<MeasureArNodeUpdate> updates) {
    if (updates.isEmpty) return;
    _invoke('updateNodes', {
      'updates': MeasureArCodec.encodeNodeUpdates(updates),
    });
  }

  @override
  void dispose() {
    // The UiKitView leaving the tree tears down the native session; this
    // just stops event delivery into a dead widget tree.
    _disposed = true;
    _channel?.setMethodCallHandler(null);
    _channel = null;
  }
}
