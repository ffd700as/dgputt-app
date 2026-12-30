import 'dart:math' as math;

import 'package:dgputt/models/experiment.dart';
import 'package:dgputt/services/putting_lab/best_chance.dart';
import 'package:dgputt/services/putting_lab/test_advice.dart';

enum LabVerdict { open, winner, noDifference }

/// What a run of an experiment says so far.
///
/// The player looks after every set and stops at an answer, which gives luck
/// many chances. So a clear winner needs far more than the usual 95%, and more
/// with every option there is. Simulated with checks every 10 putts: two equal
/// options get a false winner in about 5 of 100 experiments, and the best of
/// two to ten is found in at least 95 of 100 when it hits 10 per 100 more.
class LabResult {
  LabResult(Iterable<LabSession> sessions, {required int options})
    : hits = List.filled(options, 0),
      putts = List.filled(options, 0) {
    for (final LabSession session in sessions) {
      for (final LabSet set in session.sets) {
        _add(session, set);
      }
    }
  }

  LabResult.of(LabExperiment experiment)
    : this(experiment.current, options: experiment.options.length);

  LabResult._(this.hits, this.putts);

  void _add(LabSession session, LabSet set) {
    // Never there unless the data is broken.
    if (set.option >= options) return;
    hits[set.option] += set.hits;
    putts[set.option] += session.puttsPerSet;
    if (isEven) _even = LabResult._([...hits], [...putts]);
  }

  /// The result when every option last had as many putts.
  LabResult? _even;

  /// The latest result with as many putts for every option, which is the only
  /// one that says who is ahead. Null before there is one.
  LabResult? get fair => _even;

  /// The result as it stood along the way, each time every option had as many
  /// putts. Starts at [_raceStart] with each, as the first few putts jump
  /// between 0 and 100%.
  static List<LabResult> race(
    Iterable<LabSession> sessions, {
    required int options,
  }) {
    final List<LabResult> all = [];
    final LabResult now = LabResult(const [], options: options);
    for (final LabSession session in sessions) {
      for (final LabSet set in session.sets) {
        now._add(session, set);
        if (now.isEven && now.putts[0] >= _raceStart) {
          all.add(now._even!);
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

  int get options => putts.length;

  /// How far the best must be from the next, in standard errors. By number of
  /// options, from two.
  static const List<double> _winnerZ = [
    2.81,
    3.03,
    3.15,
    3.23,
    3.29,
    3.34,
    3.39,
    3.42,
    3.45,
  ];
  double get _clearZ => _winnerZ[options - 2];

  /// 90% interval for "no real difference".
  static const double _sameZ = 1.645;

  /// Smaller differences than this are not worth a choice.
  static const double sameMargin = 0.08;
  static const int minPutts = 50;

  /// What an experiment usually takes per option, before its own numbers say
  /// anything.
  int get _typicalPutts => TestAdvice.puttsForAnswer(options) ~/ options;

  int get totalPutts => putts.fold(0, (int a, int b) => a + b);
  int get totalHits => hits.fold(0, (int a, int b) => a + b);

  bool get isEven => putts.every((int p) => p == putts[0]);

  /// Whether every option has been putted with.
  bool get hasAll => putts.every((int p) => p > 0);

  double rate(int option) =>
      putts[option] == 0 ? 0 : hits[option] / putts[option];

  /// The chance of each option being the player's best.
  late final List<double> chances = bestChances(hits, putts);

  /// The options, the most likely best first. Equal ones keep their order.
  late final List<int> ranking = [for (int o = 0; o < options; o++) o]
    ..sort((int a, int b) {
      final double gap = chances[b] - chances[a];
      return gap.abs() < _equal ? a.compareTo(b) : gap.sign.toInt();
    });

  static const double _equal = 1e-9;

  /// The most likely best, null when others are just as likely.
  int? get leader =>
      chances[ranking[0]] - chances[ranking[1]] < _equal ? null : ranking[0];

  /// Of one option's rate, with a hit and a miss added so that a perfect
  /// start is not taken for certainty.
  double _variance(int option) {
    final double p = (hits[option] + 1) / (putts[option] + 2);
    return p * (1 - p);
  }

  double errorOf(int option) =>
      putts[option] == 0 ? 0 : math.sqrt(_variance(option) / putts[option]);

  double _error(int a, int b) =>
      math.sqrt(_variance(a) / putts[a] + _variance(b) / putts[b]);

  /// The best against the next, and against the last.
  double get _lead => rate(ranking.first) - rate(ranking[1]);
  double get _range => rate(ranking.first) - rate(ranking.last);

  /// Only fair with as many putts for each. In the middle of a round the
  /// answer is still the one from before it.
  late final LabVerdict verdict =
      (isEven ? this : _even)?._verdict() ?? LabVerdict.open;

  LabVerdict _verdict() {
    if (putts[0] < minPutts) return LabVerdict.open;
    if (_lead > _clearZ * _error(ranking.first, ranking[1])) {
      return LabVerdict.winner;
    }
    if (_range + _sameZ * _error(ranking.first, ranking.last) < sameMargin) {
      return LabVerdict.noDifference;
    }
    return LabVerdict.open;
  }

  /// Putts per option an answer takes, if the rates stay as they are.
  int get _needed {
    if (putts.reduce(math.min) < minPutts) return _typicalPutts;
    final double winner = _lead <= 0
        ? double.infinity
        : math.pow(_clearZ / _lead, 2) *
              (_variance(ranking.first) + _variance(ranking[1]));
    final double same = _range >= sameMargin
        ? double.infinity
        : math.pow(_sameZ / (sameMargin - _range), 2) *
              (_variance(ranking.first) + _variance(ranking.last));
    // Hardly any experiment takes far more than usual, whatever its numbers
    // say halfway.
    return math.min(winner, same).clamp(minPutts, 1.5 * _typicalPutts).round();
  }

  /// 0 to 1. Only an answer is all the way.
  double get progress {
    if (verdict != LabVerdict.open) return 1;
    return (totalPutts / options / _needed).clamp(0, 0.95).toDouble();
  }

  /// Roughly how many more putts with each, in tens.
  int get puttsLeft {
    final double each = totalPutts / options;
    // Past the estimate, a tenth more is as good a guess as any.
    return math.max(1, (math.max(_needed - each, each / 10) / 10).ceil()) * 10;
  }
}
