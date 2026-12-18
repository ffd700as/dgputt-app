import 'dart:math';

import 'package:material_ui/material_ui.dart';

class Shot {
  final double x;
  final double y;
  Shot(this.x, this.y);
}

class ShotStats {
  /// Accuracy: Distance from mean shot location to [aim], normalized 0-100
  static double accuracyScore(List<Shot> shots, Offset aim, double w) {
    if (shots.isEmpty) return 0.0;
    final meanX = shots.map((s) => s.x).reduce((a, b) => a + b) / shots.length;
    final meanY = shots.map((s) => s.y).reduce((a, b) => a + b) / shots.length;
    final accuracy = sqrt(pow(meanX - aim.dx, 2) + pow(meanY - aim.dy, 2));
    final score = (1 - (accuracy / w)) * 100;
    return score.clamp(0, 100);
  }

  /// Accuracy on a single axis, normalized 0-100
  static double accuracyScore1D(
    List<Shot> shots,
    double aimVal,
    double w,
    double Function(Shot) axis,
  ) {
    if (shots.isEmpty) return 0.0;
    final mean = shots.map(axis).reduce((a, b) => a + b) / shots.length;
    final dist = (mean - aimVal).abs();
    return ((1 - (dist / w)) * 100).clamp(0, 100);
  }

  /// Precision on a single axis, normalized 0-100
  static double precisionScore1D(
    List<Shot> shots,
    double w,
    double Function(Shot) axis,
  ) {
    if (shots.isEmpty) return 0.0;
    final mean = shots.map(axis).reduce((a, b) => a + b) / shots.length;
    final dists = shots.map((s) => (axis(s) - mean).abs()).toList();
    final meanDist = dists.reduce((a, b) => a + b) / dists.length;
    return ((1 - (meanDist / w)) * 100).clamp(0, 100);
  }

  /// Precision: Mean distance to group mean, normalized 0-100
  static double precisionScore(List<Shot> shots, double w) {
    if (shots.isEmpty) return 0.0;
    final meanX = shots.map((s) => s.x).reduce((a, b) => a + b) / shots.length;
    final meanY = shots.map((s) => s.y).reduce((a, b) => a + b) / shots.length;
    final dists = shots
        .map((s) => sqrt(pow(s.x - meanX, 2) + pow(s.y - meanY, 2)))
        .toList();
    final meanDist = dists.reduce((a, b) => a + b) / dists.length;
    final score = (1 - (meanDist / w)) * 100;
    return score.clamp(0, 100);
  }
}
