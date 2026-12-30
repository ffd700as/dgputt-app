import 'dart:math' as math;

/// What it takes to tell the best option from the others, and how often it
/// wins a battle. Both for a best option that hits 70% where the others hit
/// 60%, a clear but ordinary difference.
abstract final class TestAdvice {
  /// The difference this is about, in hits per 100 putts.
  static const int extraPer100 = 10;
  static const double _best = 0.7;
  static const double _others = 0.6;

  /// By number of options, from two: putts in all until the answer is clear.
  /// The median of 1200 simulated comparisons, rounded.
  static const List<int> _putts = [
    600,
    1400,
    2200,
    3200,
    4200,
    5000,
    6200,
    7500,
    8500,
  ];

  static int puttsForAnswer(int options) => _putts[options - 2];

  /// The chance that the best of [options] wins a battle of [rounds]. A shared
  /// title counts for its share.
  static double battleWin(int options, int rounds) {
    final List<double> best = _binomial(rounds, _best);
    final List<double> other = _binomial(rounds, _others);
    double chance = 0;
    double below = 0;
    for (int hits = 0; hits <= rounds; hits++) {
      final double upTo = below + other[hits];
      chance +=
          best[hits] *
          (math.pow(upTo, options) - math.pow(below, options)) /
          (options * other[hits]);
      below = upTo;
    }
    return chance;
  }

  /// The chance of 0, 1, 2 and so on hits in [putts].
  static List<double> _binomial(int putts, double rate) {
    final List<double> all = [math.pow(1 - rate, putts).toDouble()];
    for (int hits = 1; hits <= putts; hits++) {
      all.add(all.last * (putts - hits + 1) / hits * rate / (1 - rate));
    }
    return all;
  }
}
