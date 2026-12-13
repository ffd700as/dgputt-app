import 'dart:math';

import 'package:vector_math/vector_math_64.dart';

/// Pure geometry and formatting helpers for the Measure AR tool.
///
/// Everything in this file is side-effect free and independently unit
/// testable. AR/SceneKit specifics live in the measure screen's session
/// helper; reactive state lives in [MeasureProvider].
class MeasureGeometry {
  MeasureGeometry._();

  static const double feetPerMeter = 3.28084;

  /// Plausible band for the phone's height above the origin ground plane
  /// right after Confirm - the user stands ~1–1.5 m from the basket aiming
  /// down at the pole base, so the camera sits roughly chest-high. Outside
  /// this band the detected "ground" is probably wrong (a bench, the basket
  /// tray, a mis-detected plane), so the user is warned to recalibrate.
  static const double minPlausibleCameraHeightMeters = 0.5;
  static const double maxPlausibleCameraHeightMeters = 2.5;

  /// The Circle 1 boundary - emphasised in gold on the green.
  static const double circleOneRadiusMeters = 10;

  /// Ring radii in metres: every metre from 4 m to 15 m.
  static const List<double> ringRadiiMeters = [
    4,
    5,
    6,
    7,
    8,
    9,
    10,
    11,
    12,
    13,
    14,
    15,
  ];

  static double metersToFeet(double meters) => meters * feetPerMeter;

  static bool isCircleOne(double radiusMeters) =>
      radiusMeters == circleOneRadiusMeters;

  /// Horizontal (map) distance between two world points, ignoring height.
  ///
  /// Ring distances are defined as horizontal distance from the basket
  /// center, so elevation differences between the two points do not count.
  static double horizontalDistanceMeters({
    required double x1,
    required double z1,
    required double x2,
    required double z2,
  }) {
    final dx = x2 - x1;
    final dz = z2 - z1;
    return sqrt(dx * dx + dz * dz);
  }

  /// Whether [heightMeters] - the camera's height above the origin ground
  /// plane at Confirm - is believable for a user standing near the basket.
  static bool isPlausibleCameraHeight(double heightMeters) =>
      heightMeters >= minPlausibleCameraHeightMeters &&
      heightMeters <= maxPlausibleCameraHeightMeters;

  /// World-space horizontal displacement for a screen-relative nudge of the
  /// ring origin: [rightMeters] along the user's screen-right and
  /// [forwardMeters] along screen-up (away from the user), both mapped into
  /// the horizontal ground plane so a nudge never changes the origin height.
  ///
  /// Screen-up is the camera view direction ([cameraPose] local −Z)
  /// projected onto the ground. When the user aims straight down that
  /// projection degenerates, so it falls back to the camera's local +Y
  /// (the top edge of a pitched-down phone), which is then near-horizontal.
  /// Screen-right is derived from the forward direction (forward × up) so
  /// the two axes stay perpendicular in the ground plane.
  static Vector3 screenNudgeWorldDelta({
    required Matrix4 cameraPose,
    required double rightMeters,
    required double forwardMeters,
  }) {
    final rotation = cameraPose.getRotation();
    var forward = _horizontal(rotation.transform(Vector3(0, 0, -1)));
    if (forward.length < 1e-3) {
      forward = _horizontal(rotation.transform(Vector3(0, 1, 0)));
    }
    if (forward.length < 1e-6) return Vector3.zero();
    forward.normalize();
    final right = forward.cross(Vector3(0, 1, 0));
    return right * rightMeters + forward * forwardMeters;
  }

  static Vector3 _horizontal(Vector3 v) => Vector3(v.x, 0, v.z);

  /// Component-wise mean of [points]. Callers guarantee a non-empty list.
  static Vector3 averagePosition(List<Vector3> points) {
    final sum = points.fold(Vector3.zero(), (a, b) => a + b);
    return sum / points.length.toDouble();
  }

  /// Largest horizontal (XZ) distance between any two of [points] - the
  /// stillness measure for calibration sampling.
  static double maxHorizontalSpreadMeters(List<Vector3> points) {
    var maxSpread = 0.0;
    for (var i = 0; i < points.length; i++) {
      for (var j = i + 1; j < points.length; j++) {
        final spread = horizontalDistanceMeters(
          x1: points[i].x,
          z1: points[i].z,
          x2: points[j].x,
          z2: points[j].z,
        );
        maxSpread = max(maxSpread, spread);
      }
    }
    return maxSpread;
  }

  /// Yaw (rotation about world Y) for a ground-flat ring label so its glyph
  /// tops point away from a reader standing at bearing ([ux], [uz]) from the
  /// origin - like road markings read while approaching. [flipped] turns the
  /// label 180° for reading from the far (basket) side.
  static double labelYawRadians({
    required double ux,
    required double uz,
    required bool flipped,
  }) => atan2(ux, uz) + (flipped ? pi : 0);

  /// Formats a distance for a ring label in the active unit,
  /// e.g. `10 m` or `33 ft`. Feet are rounded to the nearest whole foot.
  static String ringLabel(double radiusMeters, {required bool useMeters}) {
    if (useMeters) {
      return '${_trimTrailingZero(radiusMeters)} m';
    }
    return '${metersToFeet(radiusMeters).round()} ft';
  }

  /// Label for the Circle 1 ring showing both units, active unit first,
  /// e.g. `10 m · 33 ft`.
  static String circleOneLabel({required bool useMeters}) {
    final meters = '${_trimTrailingZero(circleOneRadiusMeters)} m';
    final feet = '${metersToFeet(circleOneRadiusMeters).round()} ft';
    return useMeters ? '$meters · $feet' : '$feet · $meters';
  }

  /// Formats a live distance readout in the active unit, e.g. `7.34 m`
  /// or `24.08 ft`.
  static String formatLiveDistance(double meters, {required bool useMeters}) {
    if (useMeters) {
      return '${meters.toStringAsFixed(2)} m';
    }
    return '${metersToFeet(meters).toStringAsFixed(2)} ft';
  }

  /// Formats elevation relative to the origin for the small ring label,
  /// e.g. `+1ft↑`, `-2ft↓`, `+0.2m↑`, `-1.2m↓`. Feet round to the
  /// nearest whole foot; metres keep one decimal. Values that round to zero
  /// retain an upward marker (`0ft↑` / `0.0m↑`).
  static String altitudeLabel(double deltaMeters, {required bool useMeters}) {
    if (useMeters) {
      final rounded = (deltaMeters * 10).round() / 10;
      if (rounded == 0) return '0.0m↑';
      final sign = rounded > 0 ? '+' : '';
      final arrow = rounded > 0 ? '↑' : '↓';
      return '$sign${rounded.toStringAsFixed(1)}m$arrow';
    }
    final feet = metersToFeet(deltaMeters).round();
    if (feet == 0) return '0ft↑';
    final sign = feet > 0 ? '+' : '';
    final arrow = feet > 0 ? '↑' : '↓';
    return '$sign${feet}ft$arrow';
  }

  static String _trimTrailingZero(double value) {
    if (value == value.roundToDouble()) {
      return value.round().toString();
    }
    return value.toString();
  }
}
