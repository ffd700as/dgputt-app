/// Platform-agnostic data types for the Measure tool's AR backend seam.
///
/// `MeasureArSession` drives an abstract `MeasureArBackend` in terms of
/// these types only; the ARKit and ARCore backends translate them to and
/// from their native representations. Pure data, unit-testable - no AR or
/// UI dependencies.
library;

import 'dart:ui' show Color;

import 'package:vector_math/vector_math_64.dart';

/// Camera tracking quality, the common denominator of ARKit's
/// `ARTrackingState` and ARCore's `TrackingState`.
enum MeasureArTrackingState { normal, limited, notAvailable }

/// Why the AR session cannot run. On iOS the only real-world cause is a
/// denied camera permission; Android adds two more, kept distinct so the
/// failure copy never tells an incapable phone to wait for an install
/// prompt that isn't coming:
///  - [arCoreUnavailable] - Google Play Services for AR is missing,
///    outdated, or its install was declined; installing/updating it can
///    resolve this.
///  - [deviceIncompatible] - the hardware itself fails ARCore's
///    compatibility check; no install can fix it.
enum MeasureArFailureReason {
  cameraPermission,
  arCoreUnavailable,
  deviceIncompatible,
}

/// How a screen hit intersected the tracked world, ordered from most to
/// least trustworthy. The first two hit a detected plane's actual observed
/// surface; [depth] is a per-frame depth-sensor reading with no plane
/// anchor; [mesh] hit a reconstructed scene mesh - measured surface, but
/// voxel-smoothed and lagging the camera, so it is a fitted surface for
/// every purpose that matters here; [planeInfinite] hit the plane's
/// infinite mathematical extension (ground that was never observed);
/// [estimated] is a surface estimate fitted to nearby feature points;
/// [featurePoint] is a bare observed point with no fitted surface or
/// orientation at all.
///
/// ARKit: existingPlaneUsingGeometry / existingPlaneUsingExtent /
/// estimatedPlane against the reconstructed mesh / existingPlane /
/// estimatedPlane without a mesh / featurePoint. ARCore: plane hit
/// with isPoseInPolygon / isPoseInExtents / neither, DepthPoint, or
/// feature-point hit.
enum MeasureArHitKind {
  planeGeometry,
  planeExtent,
  depth,
  mesh,
  planeInfinite,
  estimated,
  featurePoint,
}

/// A detected horizontal plane, in world coordinates.
class MeasureArPlane {
  const MeasureArPlane({
    required this.id,
    required this.center,
    required this.extentMeters,
    required this.transform,
  });

  /// Stable identity across refinements of the same plane.
  final String id;

  /// World-space center of the detected surface.
  final Vector3 center;

  /// Largest horizontal extent of the detected surface.
  final double extentMeters;

  /// World pose of the plane's local frame. Any rigid frame attached to
  /// the plane works: the session expresses the origin in this frame so
  /// later refinements re-project it coherently.
  final Matrix4 transform;
}

/// One result of a screen-center hit test, in world coordinates.
class MeasureArHit {
  const MeasureArHit({
    required this.kind,
    required this.position,
    required this.distanceMeters,
    this.planeId,
    this.surfaceNormalUp,
  });

  final MeasureArHitKind kind;

  /// World-space ground point that was hit.
  final Vector3 position;

  /// Length of the raycast from the camera to [position].
  final double distanceMeters;

  /// Identifier of the detected plane that was hit, when the backend knows
  /// it - used to anchor the origin to that plane.
  final String? planeId;

  /// Dot product of the hit surface normal with world up: 1 is horizontal
  /// upward-facing ground, 0 is vertical. Null when the backend cannot
  /// provide a reliable surface orientation.
  final double? surfaceNormalUp;

  /// Hits on a detected plane, including its unobserved infinite extension.
  bool get onDetectedPlane =>
      kind == MeasureArHitKind.planeGeometry ||
      kind == MeasureArHitKind.planeExtent ||
      kind == MeasureArHitKind.planeInfinite;

  /// Hits on actually observed surface data - a fitted plane surface, a
  /// reconstructed mesh, or a depth-map reading.
  bool get onRealGeometry =>
      kind == MeasureArHitKind.planeGeometry ||
      kind == MeasureArHitKind.planeExtent ||
      kind == MeasureArHitKind.depth ||
      kind == MeasureArHitKind.mesh;

  /// Hits on a surface the runtime derived rather than measured point by
  /// point: a fitted plane polygon or the smoothed reconstruction mesh.
  /// Both read consistently and both sit on top of vegetation rather than
  /// on the ground, so neither may commit a cell's height.
  bool get onFittedSurface =>
      kind == MeasureArHitKind.planeGeometry ||
      kind == MeasureArHitKind.planeExtent ||
      kind == MeasureArHitKind.mesh;

  /// Hits carrying a genuinely observed 3D position but no fitted surface -
  /// the only ground evidence available on terrain too irregular for the
  /// runtime to ever fit a plane (roots, needles, rocky dirt). Noisier than
  /// [onRealGeometry], so these only count as ground after clearing a
  /// temporal stability gate.
  bool get onObservedPoint =>
      kind == MeasureArHitKind.estimated ||
      kind == MeasureArHitKind.featurePoint;

  /// Any hit on real observed data, however it was derived.
  bool get onObservedGround => onRealGeometry || onObservedPoint;
}

/// Fullbright unlit color for a scene node; [alpha] below 1 lets the grass
/// show through so rings read as an overlay, not paint.
class MeasureArMaterial {
  const MeasureArMaterial({required this.color, this.alpha = 1});

  final Color color;
  final double alpha;
}

/// One existing node's accumulated scene changes, for
/// `MeasureArBackend.applyNodeUpdates`. Null fields are left alone, so an
/// update carries only what actually moved.
///
/// Deliberately cannot create or remove nodes: those carry geometry and are
/// rare, while this exists for the per-frame churn of restating positions
/// and transforms on nodes that already exist.
class MeasureArNodeUpdate {
  const MeasureArNodeUpdate({
    required this.name,
    this.position,
    this.transform,
    this.material,
    this.hidden,
  });

  final String name;

  /// Moves the node, preserving rotation and scale. Ignored when
  /// [transform] is also set, which carries a pose outright.
  final Vector3? position;
  final Matrix4? transform;
  final MeasureArMaterial? material;
  final bool? hidden;
}

/// Geometry for a scene node. Local axis conventions follow SceneKit (and
/// the ARCore renderer reproduces them): boxes are centered on the origin
/// with width/height/length along X/Y/Z; cylinders and tubes are centered
/// with their axis along Y; text lies in the XY plane, anchored at the
/// bottom-left of its baseline, with glyphs about 36 local units tall.
sealed class MeasureArGeometry {
  const MeasureArGeometry({required this.material});

  final MeasureArMaterial material;
}

class MeasureArBox extends MeasureArGeometry {
  const MeasureArBox({
    required this.width,
    required this.height,
    required this.length,
    required super.material,
  });

  final double width;
  final double height;
  final double length;
}

class MeasureArCylinder extends MeasureArGeometry {
  const MeasureArCylinder({
    required this.radius,
    required this.height,
    required super.material,
  });

  final double radius;
  final double height;
}

class MeasureArTube extends MeasureArGeometry {
  const MeasureArTube({
    required this.innerRadius,
    required this.outerRadius,
    required this.height,
    required super.material,
  });

  final double innerRadius;
  final double outerRadius;
  final double height;
}

class MeasureArText extends MeasureArGeometry {
  const MeasureArText({required this.text, required super.material});

  final String text;
}
