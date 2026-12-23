import 'dart:math' as math;

/// The chance of each option being the player's best, adding up to 1. Give the
/// hits and putts of every option.
///
/// Options are taken to be a bit alike: their true hit rates spread around a
/// common level, which can be anything. So a lucky start says little, and the
/// chances only move apart as putts come in.
List<double> bestChances(List<int> hits, List<int> putts) {
  final int count = hits.length;
  final List<List<double>> fits = [
    for (int o = 0; o < count; o++) _fit(hits[o], putts[o]),
  ];
  final List<double> chances = List.filled(count, 0);
  final List<double> below = List.filled(count, 0);
  final List<double> share = List.filled(count, 0);
  final List<double> before = List.filled(count + 1, 1);

  for (int level = 0; level < _steps; level++) {
    below.fillRange(0, count, 0);
    for (int i = 0; i < _steps; i++) {
      final double prior = _priors[(i - level).abs()] / _totals[level];
      // The chance that everyone before this option is below it.
      for (int o = 0; o < count; o++) {
        share[o] = prior * fits[o][i];
        // An equal rate counts half.
        before[o + 1] = before[o] * (below[o] + share[o] / 2);
      }
      double after = 1;
      for (int o = count - 1; o >= 0; o--) {
        chances[o] += share[o] * before[o] * after;
        after *= below[o] + share[o] / 2;
      }
      for (int o = 0; o < count; o++) {
        below[o] += share[o];
      }
    }
  }
  final double all = chances.fold(0, (double a, double b) => a + b);
  return [for (final double c in chances) c / all];
}

/// Hit rates from 0.5% to 99.5%.
const int _steps = 199;

/// How far the options are usually from their common level.
const double _spread = 0.05;

double _rateAt(int i) => (i + 1) / (_steps + 1);

/// By the distance from the common level.
final List<double> _priors = [
  for (int i = 0; i < _steps; i++)
    math.exp(-0.5 * math.pow(i / (_steps + 1) / _spread, 2)),
];

/// What the priors around each level add up to; less near 0 and 1.
final List<double> _totals = [
  for (int level = 0; level < _steps; level++)
    [for (int i = 0; i < _steps; i++) _priors[(i - level).abs()]]
        .fold(0, (double a, double b) => a + b),
];

/// How well every hit rate explains the putts, 1 at the best.
List<double> _fit(int hits, int putts) {
  final List<double> logs = [
    for (int i = 0; i < _steps; i++)
      hits * math.log(_rateAt(i)) + (putts - hits) * math.log(1 - _rateAt(i)),
  ];
  final double top = logs.reduce(math.max);
  return [for (final double l in logs) math.exp(l - top)];
}
