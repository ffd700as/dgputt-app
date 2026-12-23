import 'dart:math' as math;

import 'package:dgputt/models/experiment.dart';

enum LabVerdict { open, winner, noDifference }

/// What a run of an experiment says so far.
///
/// The player looks after every set and stops at an answer, which gives luck
/// many chances. So a winner needs far more than the usual 95%. Simulated with
/// checks every 10 putts: two equal options get a false winner in about 5 of
/// 100 experiments, and a real difference of 10 putts per 100 is found in 94.
class LabResult {
  LabResult(Iterable<LabSession> sessions) : hits = [0, 0], putts = [0, 0] {
    for (final LabSession session in sessions) {
      for (final LabSet set in session.sets) {
        hits[set.option] += set.hits;
        putts[set.option] += session.puttsPerSet;
      }
    }
  }

  LabResult._(this.hits, this.putts);

  /// The result as it stood along the way, each time both options had as many
  /// putts. Starts at [_raceStart] with each, as the first few putts jump
  /// between 0 and 100%.
  static List<LabResult> race(Iterable<LabSession> sessions) {
    final List<LabResult> all = [];
    final List<int> hits = [0, 0];
    final List<int> putts = [0, 0];
    for (final LabSession session in sessions) {
      for (final LabSet set in session.sets) {
        hits[set.option] += set.hits;
        putts[set.option] += session.puttsPerSet;
        if (putts[0] == putts[1] && putts[0] >= _raceStart) {
          all.add(LabResult._([...hits], [...putts]));
        }
      }
    }
    if (all.length <= _racePoints) return all;
    return [
      for (int i = 0; i < _racePoints; i++)
        all[i * (all.length - 1) ~/ (_racePoints - 1)],
    ];
  }

  static const int _raceStart = 10;
  static const int _racePoints = 40;

  /// Per option, A first.
  final List<int> hits;
  final List<int> putts;

  /// How far apart the options must be, in standard errors.
  static const double _winnerZ = 2.81;

  /// 90% interval for "no real difference".
  static const double _sameZ = 1.645;
  static const double _shownZ = 1.96;

  /// Smaller differences than this are not worth a choice.
  static const double sameMargin = 0.08;
  static const int minPutts = 50;

  /// What an experiment usually takes per option, before its own numbers say
  /// anything.
  static const int _typicalPutts = 270;

  /// Hardly any experiment takes more, whatever its numbers say halfway.
  static const int _mostPutts = 450;

  int get totalPutts => putts[0] + putts[1];
  int get totalHits => hits[0] + hits[1];

  double rate(int option) =>
      putts[option] == 0 ? 0 : hits[option] / putts[option];

  /// A minus B.
  double get difference => rate(0) - rate(1);

  /// The option with the higher rate, null when they are level.
  int? get leader => difference == 0
      ? null
      : difference > 0
      ? 0
      : 1;

  /// Of one option's rate, with a hit and a miss added so that a perfect
  /// start is not taken for certainty.
  double _variance(int option) {
    final double p = (hits[option] + 1) / (putts[option] + 2);
    return p * (1 - p);
  }

  double errorOf(int option) =>
      putts[option] == 0 ? 0 : math.sqrt(_variance(option) / putts[option]);

  double get _error =>
      math.sqrt(_variance(0) / putts[0] + _variance(1) / putts[1]);

  LabVerdict get verdict {
    // Only fair with as many putts for each.
    if (putts[0] != putts[1] || putts[0] < minPutts) return LabVerdict.open;
    final double gap = difference.abs();
    if (gap > _winnerZ * _error) return LabVerdict.winner;
    if (gap + _sameZ * _error < sameMargin) return LabVerdict.noDifference;
    return LabVerdict.open;
  }

  /// How many more putts per 100 the leader makes, at least and at most.
  (int, int) get extraPer100 {
    final double gap = difference.abs();
    return (
      math.max(1, (100 * (gap - _shownZ * _error)).round()),
      (100 * (gap + _shownZ * _error)).round(),
    );
  }

  /// Putts per option an answer takes, if the rates stay as they are.
  int get _needed {
    final int n = math.min(putts[0], putts[1]);
    if (n < minPutts) return _typicalPutts;
    final double gap = difference.abs();
    final double spread = _variance(0) + _variance(1);
    final double winner = gap == 0
        ? double.infinity
        : math.pow(_winnerZ / gap, 2) * spread;
    final double same = gap >= sameMargin
        ? double.infinity
        : math.pow(_sameZ / (sameMargin - gap), 2) * spread;
    return math.min(winner, same).clamp(minPutts, _mostPutts).round();
  }

  /// 0 to 1. Only an answer is all the way.
  double get progress {
    if (verdict != LabVerdict.open) return 1;
    return (totalPutts / 2 / _needed).clamp(0, 0.95).toDouble();
  }

  /// Roughly how many more putts with each, in tens.
  int get puttsLeft {
    final double each = totalPutts / 2;
    // Past the estimate, a tenth more is as good a guess as any.
    return math.max(1, (math.max(_needed - each, each / 10) / 10).ceil()) * 10;
  }
}
