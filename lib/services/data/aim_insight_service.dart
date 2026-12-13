import 'dart:math' as math;

import 'package:flutter/painting.dart';

/// The one thing the round's hit pattern says loudest.
///
/// The aim summary deliberately makes a single claim rather than reciting
/// every statistic: a bias is where the *group centre* sits against the aim
/// point (an accuracy problem), a spread shape is which way the group
/// stretches (a precision problem), and a precision delta is the group being
/// unusually tight or loose against the player's own average.
enum AimInsightType {
  /// Group centred left of the aim point.
  biasLeft,

  /// Group centred right of the aim point.
  biasRight,

  /// Group centred above the aim point.
  biasHigh,

  /// Group centred below the aim point.
  biasLow,

  /// Group clearly wider than tall - line varies more than pace.
  spreadHorizontal,

  /// Group clearly taller than wide - pace varies more than line.
  spreadVertical,

  /// Noticeably tighter group than the player's average precision.
  precisionUp,

  /// Noticeably looser group than the player's average precision.
  precisionDown,

  /// Nothing stands out - centred group, even spread.
  balanced,

  /// Too few marked putts to say anything honest.
  tooFewShots,
}

/// The most prominent feature of a finished aim round, with the copy that
/// names it.
class AimInsight {
  const AimInsight({
    required this.type,
    required this.headline,
    required this.detail,
  });

  final AimInsightType type;

  /// Short bold label ("Leaning left", "Tight group").
  final String headline;

  /// One sentence saying what the data shows and what it is worth.
  final String detail;
}

/// Reads a round's marked hitpoints and names their most prominent feature.
///
/// Each candidate feature carries a prominence score normalised so that 1.0
/// means "clearly there": bias is a t-statistic against the group's own
/// scatter, shape is the stretch ratio between the axes, and the precision
/// delta is percentage points against the player's average. The loudest one
/// past that bar gets the single line; below it the honest summary is that
/// the round was balanced.
class AimInsightService {
  const AimInsightService();

  /// Marked putts needed before bias or shape is worth claiming. Below this
  /// the group's centre and stretch are mostly noise.
  static const int minShots = 5;

  /// Same normalisation width the accuracy/precision scores use: an offset
  /// of this many basket-widths costs the full 100 points.
  static const double _w = 0.33;

  /// t-statistic at which a group-centre offset counts as a real lean.
  static const double _biasT = 2.0;

  /// Axis-stretch ratio at which a group counts as directional.
  static const double _shapeRatio = 1.5;

  /// Percentage points off the player's average precision that count as an
  /// unusually tight or loose day.
  static const double _precisionDelta = 6.0;

  AimInsight build({
    required List<Offset> shots,
    required Offset? aimPoint,
    required double precision,
    required double? avgPrecision,
  }) {
    if (shots.length < minShots) {
      return const AimInsight(
        type: AimInsightType.tooFewShots,
        headline: 'Not enough marked putts',
        detail:
            'Mark where each putt lands and the summary can read your '
            'pattern next round.',
      );
    }

    final n = shots.length;
    final meanX = shots.map((s) => s.dx).reduce((a, b) => a + b) / n;
    final meanY = shots.map((s) => s.dy).reduce((a, b) => a + b) / n;
    final sdX = _sd(shots.map((s) => s.dx), meanX);
    final sdY = _sd(shots.map((s) => s.dy), meanY);

    AimInsight? best;
    var bestScore = 1.0;
    void consider(double score, AimInsight Function() build) {
      if (score >= bestScore) {
        bestScore = score;
        best = build();
      }
    }

    if (aimPoint != null) {
      final biasX = meanX - aimPoint.dx;
      final biasY = meanY - aimPoint.dy;
      final tX = _t(biasX, sdX, n);
      final tY = _t(biasY, sdY, n);
      if (tX >= tY) {
        consider(tX / _biasT, () => _bias(biasX, horizontal: true));
      } else {
        consider(tY / _biasT, () => _bias(biasY, horizontal: false));
      }
    }

    if (sdX > 0 || sdY > 0) {
      final wide = sdX >= sdY;
      final ratio = wide
          ? sdX / math.max(sdY, 1e-6)
          : sdY / math.max(sdX, 1e-6);
      consider(ratio / _shapeRatio, () => _shape(wide: wide));
    }

    if (avgPrecision != null) {
      final delta = precision - avgPrecision;
      consider(
        delta.abs() / _precisionDelta,
        () => _precisionShift(precision, avgPrecision),
      );
    }

    return best ??
        const AimInsight(
          type: AimInsightType.balanced,
          headline: 'Nothing to fix',
          detail:
              'Centred group, even spread - no lean for the basket to '
              'punish. Keep doing that.',
        );
  }

  /// How many accuracy points the group-centre offset [bias] alone is worth,
  /// under the same normalisation the accuracy score uses.
  static int _accuracyCost(double bias) =>
      (bias.abs() / _w * 100).round().clamp(1, 100);

  AimInsight _bias(double bias, {required bool horizontal}) {
    final cost = _accuracyCost(bias);
    // Image coordinates: x grows rightward, y grows downward.
    if (horizontal) {
      final left = bias < 0;
      return AimInsight(
        type: left ? AimInsightType.biasLeft : AimInsightType.biasRight,
        headline: left ? 'Leaning left' : 'Leaning right',
        detail:
            'Your putts centred ${left ? 'left' : 'right'} of your aim point - '
            'that lean alone cost about $cost accuracy points. Your line is '
            'consistent; it just needs to start a touch '
            '${left ? 'further right' : 'further left'}.',
      );
    }
    final high = bias < 0;
    return AimInsight(
      type: high ? AimInsightType.biasHigh : AimInsightType.biasLow,
      headline: high ? 'Riding high' : 'Coming in low',
      detail:
          'Your putts centred ${high ? 'above' : 'below'} your aim point - '
          'about $cost accuracy points of pure pace. The line is there; '
          '${high ? 'ease off a touch' : 'give it a touch more'}.',
    );
  }

  AimInsight _shape({required bool wide}) {
    if (wide) {
      return const AimInsight(
        type: AimInsightType.spreadHorizontal,
        headline: 'Spraying side to side',
        detail:
            'Your group is clearly wider than it is tall: your pace is '
            'repeating but your line is not. Worth a look at the release.',
      );
    }
    return const AimInsight(
      type: AimInsightType.spreadVertical,
      headline: 'Pace is the variable',
      detail:
          'Your group is clearly taller than it is wide: the line '
          'repeats but the pace does not. Same putt, same speed, is the '
          'session to chase.',
    );
  }

  AimInsight _precisionShift(double precision, double avgPrecision) {
    final now = precision.round();
    final usual = avgPrecision.round();
    if (precision >= avgPrecision) {
      return AimInsight(
        type: AimInsightType.precisionUp,
        headline: 'Tight group',
        detail:
            'Precision $now% against your usual $usual% - your tightest '
            'grouping is showing up. Misses this close start becoming makes.',
      );
    }
    return AimInsight(
      type: AimInsightType.precisionDown,
      headline: 'Looser than usual',
      detail:
          'Precision $now% against your usual $usual% - the spread, more '
          'than the aim, is what cost you today.',
    );
  }

  static double _sd(Iterable<double> values, double mean) {
    var sum = 0.0;
    var n = 0;
    for (final v in values) {
      sum += (v - mean) * (v - mean);
      n++;
    }
    if (n < 2) return 0;
    return math.sqrt(sum / (n - 1));
  }

  /// t-statistic of the group centre sitting [bias] away from the aim point
  /// given per-shot scatter [sd]. A perfectly repeated point some way off the
  /// aim is treated as decisive rather than divided by zero.
  static double _t(double bias, double sd, int n) {
    if (sd <= 1e-9) return bias.abs() > 1e-9 ? double.infinity : 0;
    return bias.abs() / (sd / math.sqrt(n));
  }
}
