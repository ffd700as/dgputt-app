import 'dart:math' as math;

import 'package:dgputt/services/data/normal_range_service.dart';
import 'package:dgputt/services/data/player_distance_curve.dart';

/// The normal range of survival scores - how far up the ladder a player gets
/// before running out of lives.
///
/// Survival is an absorbing walk over (distance, lives). Classic takes one
/// putt a rung: a make moves you up, a miss costs a life and leaves you where
/// you are. Rienk takes as many putts as you have lives left, and however
/// many you make becomes your new life count - miss them all and the round is
/// over. Either way the score is the rung you finish on, plus whatever lives
/// survive a cleared ladder.
///
/// That is exact to compute: every step either moves you up a rung or costs a
/// life, so the walk cannot revisit a state and a single forward pass covers
/// it. What it needs is a make rate per rung, and survival's *own* record
/// cannot supply one - see [PlayerDistanceCurve] for why its rates are
/// censored downward and pinned at zero on the furthest rung. The curve comes
/// from every game the player has played instead.
class SurvivalRangeService {
  const SurvivalRangeService({this.curve});

  /// Injectable for tests; normally read from the stats snapshot.
  final PlayerDistanceCurve? curve;

  static const int rungs = PlayerDistanceCurve.rungs;

  /// Ladder rung whose rho stands for the round, as the walk crosses many.
  static const int _representativeRung = 4;

  static const List<List<int>> _pascal = [
    [1],
    [1, 1],
    [1, 2, 1],
    [1, 3, 3, 1],
    [1, 4, 6, 4, 1],
    [1, 5, 10, 10, 5, 1],
    [1, 6, 15, 20, 15, 6, 1],
  ];

  /// The player's normal score range for a survival round.
  ///
  /// [lives] is the starting life or disc count, [rienk] which mode. Null
  /// when the player has no measured putts anywhere to anchor the curve.
  NormalRange? forRound({
    required Map? stats,
    required DateTime date,
    required int lives,
    required bool rienk,
  }) {
    final distances =
        curve ?? PlayerDistanceCurve.from(stats: stats, date: date);
    if (!distances.hasHistory) return null;
    if (lives <= 0 || lives >= _pascal.length) return null;
    return NormalRangeService.rangeOf(
      mixedScorePmf(curve: distances, lives: lives, rienk: rienk),
    );
  }

  /// Score distribution for a player putting exactly at [curve]'s rates,
  /// with no round-to-round movement.
  ///
  /// One forward pass over (rung, lives). Lives are walked downward within a
  /// rung so that classic's stay-put miss - which drops a life without
  /// moving - is picked up later in the same pass.
  static List<double> scorePmf({
    required PlayerDistanceCurve curve,
    required int lives,
    required bool rienk,
    double offset = 0,
  }) {
    final maxScore = rungs - 1 + lives;
    final pmf = List<double>.filled(maxScore + 1, 0);
    // state[rung][livesLeft]
    final state = [
      for (var d = 0; d < rungs; d++) List<double>.filled(lives + 1, 0),
    ];
    state[0][lives] = 1;

    for (var d = 0; d < rungs; d++) {
      final rate = _shifted(curve.rateAt(d), offset);
      final last = d == rungs - 1;
      for (var l = lives; l >= 1; l--) {
        final mass = state[d][l];
        if (mass == 0) continue;

        if (!rienk) {
          // One putt: make and move up, or miss and lose a life in place.
          final made = mass * rate;
          if (last) {
            pmf[d + l] += made;
          } else {
            state[d + 1][l] += made;
          }
          final missed = mass * (1 - rate);
          if (l == 1) {
            pmf[d] += missed;
          } else {
            state[d][l - 1] += missed;
          }
        } else {
          // As many putts as lives; the makes become the new life count.
          final row = _pascal[l];
          for (var h = 0; h <= l; h++) {
            final chance =
                row[h] * _pow(rate, h) * _pow(1 - rate, l - h) * mass;
            if (chance == 0) continue;
            if (h == 0) {
              pmf[d] += chance;
            } else if (last) {
              pmf[d + h] += chance;
            } else {
              state[d + 1][h] += chance;
            }
          }
        }
      }
    }
    return pmf;
  }

  /// [scorePmf] with the player's level spread over its round-to-round
  /// movement, the same wobble every other game reads off the shared rho
  /// table, by 40-node Gauss–Hermite.
  static List<double> mixedScorePmf({
    required PlayerDistanceCurve curve,
    required int lives,
    required bool rienk,
  }) {
    final rate = curve.rateAt(_representativeRung);
    final sigma = NormalRangeService.sigmaFor(
      rho: NormalRangeService.rhoFor(
        distanceIndex: _representativeRung,
        rate: rate,
      ),
      rate: rate,
    );
    if (!(sigma > 0)) {
      return scorePmf(curve: curve, lives: lives, rienk: rienk);
    }

    List<double>? acc;
    var norm = 0.0;
    for (var i = 0; i < _nodes.length; i++) {
      final weight = _weights[i];
      if (weight <= 0) continue;
      final pmf = scorePmf(
        curve: curve,
        lives: lives,
        rienk: rienk,
        offset: sigma * _nodes[i],
      );
      acc ??= List<double>.filled(pmf.length, 0);
      for (var s = 0; s < pmf.length; s++) {
        acc[s] += weight * pmf[s];
      }
      norm += weight;
    }
    if (acc == null || norm <= 0) {
      return scorePmf(curve: curve, lives: lives, rienk: rienk);
    }
    return [for (final v in acc) v / norm];
  }

  static double _shifted(double rate, double offset) {
    if (offset == 0) return rate;
    final p = rate.clamp(0.02, 0.98);
    final x = _ln(p / (1 - p)) + offset;
    return 1 / (1 + _exp(-x));
  }

  static double _pow(double base, int exponent) {
    var result = 1.0;
    for (var i = 0; i < exponent; i++) {
      result *= base;
    }
    return result;
  }

  static double _ln(double x) => math.log(x);
  static double _exp(double x) => math.exp(x);

  /// 40-node Gauss-Hermite for a standard normal; weights sum to 1.
  static const List<double> _nodes = [
    -11.45337784154873,
    -10.481560534674268,
    -9.673556366934031,
    -8.949504543855554,
    -8.278940623659476,
    -7.646163764541461,
    -7.041738406453829,
    -6.459423377583767,
    -5.894805675372018,
    -5.344605445720086,
    -4.8062871920938735,
    -4.2778261563627495,
    -3.757559776168986,
    -3.24408873299987,
    -2.736208340465431,
    -2.232859218634872,
    -1.7330905906317213,
    -1.2360320047991582,
    -0.7408707252859305,
    -0.24683289602272435,
    0.24683289602272435,
    0.7408707252859305,
    1.2360320047991582,
    1.7330905906317213,
    2.232859218634872,
    2.736208340465431,
    3.24408873299987,
    3.757559776168986,
    4.2778261563627495,
    4.8062871920938735,
    5.344605445720086,
    5.894805675372018,
    6.459423377583767,
    7.041738406453829,
    7.646163764541461,
    8.278940623659476,
    8.949504543855554,
    9.673556366934031,
    10.481560534674268,
    11.45337784154873,
  ];

  static const List<double> _weights = [
    1.461839873869401e-29,
    4.820467940200727e-25,
    1.4486094315515697e-21,
    1.12227520682712e-18,
    3.3898534432482856e-16,
    4.968088529197818e-14,
    4.037638581695203e-12,
    1.9891185260277719e-10,
    6.32589718854888e-09,
    1.360342421574878e-07,
    2.0488974360814553e-06,
    2.221177143247588e-05,
    0.00017707292879924041,
    0.0010558790169018133,
    0.004773544881823359,
    0.016537844142569407,
    0.04427455520227685,
    0.09217657917006077,
    0.14992111176357076,
    0.19105900966199035,
    0.19105900966199035,
    0.14992111176357076,
    0.09217657917006077,
    0.04427455520227685,
    0.016537844142569407,
    0.004773544881823359,
    0.0010558790169018133,
    0.00017707292879924041,
    2.221177143247588e-05,
    2.0488974360814553e-06,
    1.360342421574878e-07,
    6.32589718854888e-09,
    1.9891185260277719e-10,
    4.037638581695203e-12,
    4.968088529197818e-14,
    3.3898534432482856e-16,
    1.12227520682712e-18,
    1.4486094315515697e-21,
    4.820467940200727e-25,
    1.461839873869401e-29,
  ];
}
