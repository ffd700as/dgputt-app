import 'package:dgputt/services/measure_ar_types.dart';
import 'package:flutter/widgets.dart';
import 'package:vector_math/vector_math_64.dart';

/// The platform seam of the Measure tool: everything `MeasureArSession`
/// needs from an AR runtime, and nothing else. `ArkitNativeMeasureBackend`
/// maps it onto the app's own native ARKit view; `ArcoreMeasureBackend`
/// onto the native ARCore view. All calibration, surface-learning and ring-placement logic
/// lives above this interface and is written once.
///
/// Lifecycle: the screen embeds [buildView]; once the native session is
/// running the backend fires [onReady], after which the query/scene methods
/// are live. Before that they are safe no-ops (null / empty results).
abstract class MeasureArBackend {
  /// Whether detected-plane transforms are stable enough to re-project a
  /// placed origin when the platform reports plane refinements.
  ///
  /// ARKit plane anchors behave coherently for this use. ARCore Plane
  /// center poses can slide as the plane grows or merges on grass, which
  /// makes a fixed basket marker drift if we follow those updates.
  bool get supportsPlaneOriginReprojection => true;

  /// Whether this runtime can maintain a dedicated world anchor at the
  /// basket independently of detected-plane center updates.
  bool get supportsWorldOriginAnchor => false;

  /// Whether depth hits should outrank fitted plane hits for ground reads.
  /// ARCore depth is especially useful on low-texture, non-planar grass.
  bool get prefersDepthHits => false;

  /// Whether this runtime has a depth sensor bulk sampling could use at
  /// all. Static hardware capability, unlike [bulkGroundSamplingActive].
  bool get supportsBulkGroundSampling => false;

  /// Turns bulk depth sampling on or off. No-op where unsupported.
  Future<void> setBulkGroundSampling(bool enabled) async {}

  /// Whether the runtime is currently measuring ground in bulk rather than
  /// one raycast at a time.
  ///
  /// False on runtimes with no depth sensor, and false while an admin has
  /// switched LiDAR off, so this is a live question and not a static
  /// capability.
  bool get bulkGroundSamplingActive => false;

  /// World-space ground the runtime has measured since the last drain.
  ///
  /// Draining is destructive: each point is returned once. Empty when
  /// [bulkGroundSamplingActive] is false, so callers may drain
  /// unconditionally.
  Future<List<Vector3>> drainGroundSamples() async => const [];

  /// Average local-unit advance per rendered text character. The measure
  /// scene uses this only to place separately-rendered labels consecutively.
  /// SceneKit's text geometry is approximately 18 units per character.
  double get textCharacterWidthUnits => 18;

  /// A horizontal plane was detected or refined.
  void Function(MeasureArPlane plane)? onPlaneChanged;

  /// A detected plane was removed (typically merged into another).
  void Function(String planeId)? onPlaneRemoved;

  void Function(MeasureArTrackingState state)? onTrackingChanged;

  /// The session cannot run - camera permission denied, AR runtime
  /// missing/declined, or a fatal session error.
  void Function(MeasureArFailureReason reason)? onSessionFailed;

  /// The native view is created and the AR session is running.
  void Function()? onReady;

  /// The platform AR view, embedded full-screen behind the overlay UI.
  Widget buildView();

  /// Current camera pose in world space (right-handed, Y up, camera looks
  /// along local −Z, local +Y is the top of the display), or null while
  /// unavailable.
  Future<Matrix4?> cameraPose();

  /// Hit test from the screen center against the tracked world, best
  /// results first as ranked by the platform.
  Future<List<MeasureArHit>> hitTestScreenCenter();

  /// Creates or replaces the basket's world anchor at [position]. Returns
  /// the runtime's initial tracked position, or null when unsupported or
  /// temporarily unavailable.
  Future<Vector3?> setOriginAnchor(Vector3 position) async => null;

  /// Current tracked basket-anchor position. The numerical world pose may
  /// change as the runtime improves its map while remaining physically fixed.
  Future<Vector3?> originAnchorPosition() async => null;

  /// Releases the dedicated basket anchor, if any.
  void clearOriginAnchor() {}

  /// Adds a node; a null [geometry] is an invisible grouping node.
  /// [parentName] must name a previously added node; without it the node is
  /// a world-space root. Exactly one of [position] (identity rotation) or
  /// [transform] may be given; omitting both places the node at its
  /// parent's origin.
  void addNode({
    required String name,
    MeasureArGeometry? geometry,
    String? parentName,
    Vector3? position,
    Matrix4? transform,
    bool hidden = false,
  });

  /// Moves a node, preserving its rotation and scale.
  void setPosition(String name, Vector3 position);

  void setTransform(String name, Matrix4 transform);

  void setHidden(String name, bool hidden);

  /// Restyles a node's geometry in place.
  void setMaterial(String name, MeasureArMaterial material);

  /// Removes a node and its whole subtree.
  void removeNode(String name);

  /// Applies many nodes' changes as one scene update.
  ///
  /// A depth drain settles dozens of cells at once, and restating each one's
  /// position, style and caption separately costs a platform message per
  /// field per node. Backends that can cross the platform boundary once
  /// override this; the default forwards to the single-node methods in
  /// order, which is exactly what the caller would otherwise have written.
  void applyNodeUpdates(List<MeasureArNodeUpdate> updates) {
    for (final update in updates) {
      final position = update.position;
      final transform = update.transform;
      final material = update.material;
      final hidden = update.hidden;
      if (transform != null) {
        setTransform(update.name, transform);
      } else if (position != null) {
        setPosition(update.name, position);
      }
      if (material != null) setMaterial(update.name, material);
      if (hidden != null) setHidden(update.name, hidden);
    }
  }

  /// Tears down the native session. No calls are valid afterwards.
  void dispose();
}
