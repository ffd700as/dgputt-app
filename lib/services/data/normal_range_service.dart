import 'dart:math' as math;

/// Where a result sits relative to a [NormalRange].
enum RangeVerdict {
  /// Below the 10th percentile - a worse round than usual.
  below,

  /// Inside the 10th–90th percentile band - an ordinary round.
  normal,

  /// Above the 90th percentile - a better round than usual.
  above,
}

/// A finer-grained read of where a score falls than [RangeVerdict] - splits
/// the band itself into thirds so copy can say "lower end" / "middle" /
/// "upper end" instead of just "in range".
enum RangePosition {
  /// Below the 10th percentile.
  below,

  /// Inside the band, in its bottom third.
  lowerEnd,

  /// Inside the band, in its middle third.
  middle,

  /// Inside the band, in its top third.
  upperEnd,

  /// Above the 90th percentile.
  above,
}

/// The player's normal scoring range for a set of putts - the 10th-to-90th
/// percentile band of scores implied by their recent average and the measured
/// round-level dependence (rho).
///
/// Bounds are inclusive integer scores.
class NormalRange {
  const NormalRange({
    required this.low,
    required this.high,
    required this.expected,
  });

  /// 10th percentile, inclusive.
  final int low;

  /// 90th percentile, inclusive.
  final int high;

  /// Mean of the modelled distribution.
  final double expected;

  bool contains(int score) => score >= low && score <= high;

  RangeVerdict verdictFor(int score) {
    if (score < low) return RangeVerdict.below;
    if (score > high) return RangeVerdict.above;
    return RangeVerdict.normal;
  }

  /// Where [score] falls, at the resolution of thirds-of-the-band. A
  /// zero-width band (low == high) counts as the middle rather than dividing
  /// by zero.
  RangePosition positionFor(int score) {
    if (score < low) return RangePosition.below;
    if (score > high) return RangePosition.above;
    final width = high - low;
    if (width <= 0) return RangePosition.middle;
    final t = (score - low) / width;
    if (t < 1 / 3) return RangePosition.lowerEnd;
    if (t < 2 / 3) return RangePosition.middle;
    return RangePosition.upperEnd;
  }

  @override
  String toString() => 'NormalRange($low-$high, expected: $expected)';
}

/// The stored history a single set of putts is judged against: how many putts
/// were taken from [distanceIndex] in the comparison window, and how many were
/// made.
class SetBaseline {
  const SetBaseline({
    required this.distanceIndex,
    required this.hits,
    required this.putts,
    required this.n,
  });

  /// Index on the fixed 0–11 distance ladder (unit independent).
  final int distanceIndex;

  /// Putts made from that distance across the comparison window.
  final int hits;

  /// Putts taken from that distance across the comparison window.
  final int putts;

  /// Putts in the set being judged (6 for a stormputt station).
  final int n;

  double get rate => putts > 0 ? hits / putts : 0;

  /// Whether the window holds anything to draw a rate from at this distance.
  ///
  /// Deliberately not "enough putts to cover this round's set". Taking more
  /// putts from a distance today than the window happens to hold says nothing
  /// about whether a band is meaningful - the band's width comes from the
  /// global rho table either way, and its centre only needs a rate. Gating on
  /// the ratio greyed out boxes that had a perfectly usable average behind
  /// them.
  bool get hasHistory => putts > 0 && hits > 0;
}

/// Computes "normal range" bands - the 10th-to-90th percentile of scores a
/// player would be expected to produce, given their stored average at a
/// distance and the measured round-level dependence between putts.
///
/// Putts inside one round are *not* independent: a player's true rate wobbles
/// day to day, so real scores spread wider than a binomial predicts. That is
/// captured by rho, the correlation between any two putts in the same round,
/// which turns the score distribution into a beta-binomial:
///
/// ```
/// k = (1 - rho) / rho;  alpha = p * k;  beta = (1 - p) * k
/// score ~ BetaBinomial(n, alpha, beta)
/// ```
///
/// See `PROMPT_normal_range_mvp.md` / `putt_dependence_findings.md` for the
/// analysis the rho table comes from. Every method returns null rather than
/// throwing when the history is too thin to say anything - a summary must never
/// block on this.
class NormalRangeService {
  const NormalRangeService();

  /// Rounds of a game required in the comparison window before any band is
  /// worth showing. One is enough to centre one: the *spread* comes from the
  /// global rho table rather than from the player, so a thin history makes
  /// the centre uncertain, not the width wrong.
  static const int minRounds = 1;

  /// Below this the centre is thin enough to be worth saying so out loud.
  static const int minRoundsForConfidence = 3;

  /// Stored rounds required before [fromStoredScores] will report a band.
  /// Higher than [minRounds] because an empirical percentile has no model
  /// smoothing it - the 10th of eight rounds is just the lowest one.
  static const int minStoredRounds = 10;

  /// Used when a rho cell cannot be resolved.
  static const double globalRho = 0.0184;

  /// How far the streak recursion runs before the remainder is negligible.
  static const int _maxStreak = 1000;

  /// The lowest a streak band may open at. See [forStreak].
  static const int minStreakBand = 1;

  static const double _minRho = 0.005;
  static const double _maxRho = 0.060;
  static const double _minRate = 0.02;
  static const double _maxRate = 0.98;

  /// rho per distance band (rows) and skill band (columns). Already shrunk
  /// toward the global mean for thin cells and clamped. Static by design - this
  /// table is measured, not fetched.
  static const List<List<double>> _rhoTable = [
    // <30%  30-45%  45-60%  60-75%  75-90%   90%+
    [0.0360, 0.0360, 0.0404, 0.0289, 0.0227, 0.0164], // 4-5m   (idx 0-1)
    [0.0244, 0.0204, 0.0195, 0.0194, 0.0109, 0.0056], // 6-7m   (idx 2-3)
    [0.0141, 0.0122, 0.0180, 0.0200, 0.0087, 0.0157], // 8-10m  (idx 4-6)
    [0.0169, 0.0169, 0.0159, 0.0233, 0.0233, 0.0233], // 11m+   (idx 7-11)
  ];

  /// Upper index of each distance band on the 0–11 ladder.
  static const List<int> _bandEnds = [1, 3, 6, 11];

  /// Skill band edges; a rate at or above an edge moves up one column.
  static const List<double> _skillEdges = [0.30, 0.45, 0.60, 0.75, 0.90];

  /// The dependence between two putts from [distanceIndex] for a player who
  /// makes them at rate [rate].
  ///
  /// All rho resolution goes through here: a future version shrinks a personal
  /// rho toward this table once a player has enough rounds at a distance, and
  /// that change should not have to touch anything else.
  static double rhoFor({required int distanceIndex, required double rate}) {
    double rho = globalRho;
    final band = _bandEnds.indexWhere((end) => distanceIndex <= end);
    if (distanceIndex >= 0 && band >= 0) {
      var skill = 0;
      for (final edge in _skillEdges) {
        if (rate >= edge) skill++;
      }
      rho = _rhoTable[band][skill];
    }
    return rho.clamp(_minRho, _maxRho);
  }

  /// [rho] as a Beta concentration - the same wobble written the way a
  /// first-passage walk wants it. A beta-binomial with correlation [rho] is
  /// `p ~ Beta(mean*k, (1-mean)*k)` with `k = (1 - rho) / rho`, so this is
  /// the identity, not an approximation.
  static double kappaFor(double rho) {
    final safe = rho.clamp(_minRho, _maxRho);
    return (1 - safe) / safe;
  }

  /// [rho] as a spread on the logit scale, at a given [rate] - the way a
  /// Markov walk over distances wants it.
  ///
  /// `Var(p) = rate * (1 - rate) * rho`, and the logit derivative at `rate`
  /// is `1 / (rate * (1 - rate))`, so the delta-method SD is
  /// `sqrt(rho / (rate * (1 - rate)))`. At a typical rate that lands on
  /// 0.28-0.30, against the 0.288 jyly's own data gave - two analyses of
  /// different games agreeing to within a couple of percent.
  static double sigmaFor({required double rho, required double rate}) {
    final p = rate.clamp(_minRate, _maxRate);
    return math.sqrt(rho.clamp(_minRho, _maxRho) / (p * (1 - p)));
  }

  /// Probability of each score 0..[n] for a player who makes putts at [rate]
  /// with dependence [rho].
  ///
  /// Uses the integer recurrence for the beta-binomial pmf rather than a
  /// gamma function, and a plain binomial when [rho] is zero (its limit). A
  /// normal approximation is deliberately avoided: above ~85% the distribution
  /// is squashed against the ceiling of [n] and visibly skewed, which is
  /// exactly where the strongest players sit.
  static List<double> distribution({
    required int n,
    required double rate,
    required double rho,
  }) {
    final p = rate.clamp(_minRate, _maxRate);
    final weights = List<double>.filled(n + 1, 0);
    weights[0] = 1;
    if (rho <= 0) {
      for (var i = 0; i < n; i++) {
        weights[i + 1] = weights[i] * ((n - i) / (i + 1)) * (p / (1 - p));
      }
    } else {
      final k = (1 - rho) / rho;
      final alpha = p * k;
      final beta = (1 - p) * k;
      for (var i = 0; i < n; i++) {
        weights[i + 1] =
            weights[i] *
            ((n - i) / (i + 1)) *
            ((i + alpha) / (n - i - 1 + beta));
      }
    }
    final total = weights.fold<double>(0, (sum, w) => sum + w);
    return [for (final w in weights) w / total];
  }

  /// Probability of needing each total number of putts to reach [target]
  /// hits, for a player who makes putts at [rate] with dependence [rho].
  ///
  /// The count-of-putts games (hundred, and each of its quarter boxes) are
  /// scored the other way round from the made-putts games: the number of
  /// successes is fixed and the number of trials is what varies. That makes
  /// this a beta-negative-binomial rather than a beta-binomial - the same
  /// latent-rate story, read from the other end. At `rho = 0` it collapses to
  /// the plain negative binomial with mean `target / rate`.
  ///
  /// The result is indexed by *total putts*, so it drops straight into
  /// [rangeOf] alongside the made-putts distributions; entries below [target]
  /// are zero, since you cannot reach it in fewer.
  static List<double> puttsToTarget({
    required int target,
    required double rate,
    required double rho,
  }) {
    final p = rate.clamp(_minRate, _maxRate);
    // Misses beyond which the remaining probability is negligible. Generous
    // enough to cover a very streaky low-rate player without unbounded work.
    final maxMisses = (target * 20).clamp(50, 20000).toInt();
    final misses = List<double>.filled(maxMisses + 1, 0);

    if (rho <= 0) {
      misses[0] = 1;
      for (var k = 0; k < maxMisses; k++) {
        misses[k + 1] = misses[k] * ((k + target) / (k + 1)) * (1 - p);
      }
    } else {
      final k = (1 - rho) / rho;
      final alpha = p * k;
      final beta = (1 - p) * k;
      // P(0 misses) = prod (alpha + i) / (alpha + beta + i), i < target.
      var first = 1.0;
      for (var i = 0; i < target; i++) {
        first *= (alpha + i) / (alpha + beta + i);
      }
      misses[0] = first;
      for (var j = 0; j < maxMisses; j++) {
        misses[j + 1] =
            misses[j] *
            ((j + target) / (j + 1)) *
            ((beta + j) / (alpha + beta + target + j));
      }
    }

    final total = misses.fold<double>(0, (sum, w) => sum + w);
    final byPutts = List<double>.filled(target + maxMisses + 1, 0);
    for (var j = 0; j <= maxMisses; j++) {
      byPutts[target + j] = misses[j] / total;
    }
    return byPutts;
  }

  /// Probability of each streak length for a player who makes putts at
  /// [rate] with dependence [rho] - the makes before the first miss.
  ///
  /// Streak is neither made-out-of-fixed nor putts-to-target: nothing is
  /// fixed but the stopping rule, so the count is geometric. Integrating the
  /// same wobble over it gives a beta-geometric, by the recurrence
  /// `P(0) = b/(a+b)`, `P(k+1)/P(k) = (a+k)/(a+b+k+1)`. At `rho = 0` it
  /// collapses to the plain geometric with mean `rate / (1 - rate)`.
  ///
  /// The tail is long - a strong putter's band runs well past their mean -
  /// so this carries far enough to close it and normalises what is left.
  static List<double> streakLength({
    required double rate,
    required double rho,
  }) {
    final p = rate.clamp(_minRate, _maxRate);
    final pmf = List<double>.filled(_maxStreak + 1, 0);
    if (rho <= 0) {
      var mass = 1 - p;
      for (var k = 0; k <= _maxStreak; k++) {
        pmf[k] = mass;
        mass *= p;
      }
    } else {
      final k = (1 - rho) / rho;
      final alpha = p * k;
      final beta = (1 - p) * k;
      pmf[0] = beta / (alpha + beta);
      for (var i = 0; i < _maxStreak; i++) {
        pmf[i + 1] = pmf[i] * (alpha + i) / (alpha + beta + i + 1);
      }
    }
    final total = pmf.fold<double>(0, (sum, v) => sum + v);
    if (total <= 0) return pmf;
    return [for (final v in pmf) v / total];
  }

  /// The 10th-to-90th percentile band of [scores] the player has actually
  /// posted, by nearest rank.
  ///
  /// The fallback for games whose scoring is path-dependent - where what you
  /// putt next depends on how the last putt went, so no closed-form model
  /// applies. Null below [minStoredRounds]: a band drawn from a handful of
  /// rounds would be noise.
  static NormalRange? fromStoredScores(List<int> scores) {
    if (scores.length < minStoredRounds) return null;
    final sorted = [...scores]..sort();
    int at(double quantile) {
      final rank = (quantile * sorted.length).ceil().clamp(1, sorted.length);
      return sorted[rank - 1];
    }

    final mean = sorted.fold<int>(0, (sum, s) => sum + s) / sorted.length;
    return NormalRange(low: at(0.10), high: at(0.90), expected: mean);
  }

  /// The distribution of the sum of two independent scores.
  static List<double> combine(List<double> a, List<double> b) {
    final out = List<double>.filled(a.length + b.length - 1, 0);
    for (var i = 0; i < a.length; i++) {
      if (a[i] == 0) continue;
      for (var j = 0; j < b.length; j++) {
        out[i + j] += a[i] * b[j];
      }
    }
    return out;
  }

  /// The inclusive 10th/90th percentile band of a score [distribution].
  static NormalRange rangeOf(List<double> distribution) {
    var cumulative = 0.0;
    var expected = 0.0;
    var low = 0;
    var high = distribution.length - 1;
    var lowFound = false;
    var highFound = false;
    for (var score = 0; score < distribution.length; score++) {
      expected += score * distribution[score];
      cumulative += distribution[score];
      if (!lowFound && cumulative >= 0.10) {
        low = score;
        lowFound = true;
      }
      if (!highFound && cumulative >= 0.90) {
        high = score;
        highFound = true;
      }
    }
    return NormalRange(low: low, high: high, expected: expected);
  }

  /// The normal range for one set of [SetBaseline.n] putts from a single
  /// distance. Null when fewer than [minRounds] rounds of history back it.
  NormalRange? forSet(SetBaseline baseline) {
    if (baseline.n <= 0 || !baseline.hasHistory) return null;
    return rangeOf(_setDistribution(baseline));
  }

  /// The normal range for a round built from independent sets at different
  /// distances (stormputt's six stations), as the convolution of each set's
  /// distribution. Null unless every set has enough history.
  ///
  /// Rho is measured within a set, where the rate is unambiguous; the sets are
  /// then combined as independent. Day-to-day form is shared across the whole
  /// round, so this band is, if anything, slightly narrow.
  NormalRange? forSets(List<SetBaseline> baselines) {
    if (baselines.isEmpty) return null;
    var combined = <double>[1.0];
    for (final baseline in baselines) {
      if (baseline.n <= 0 || !baseline.hasHistory) return null;
      combined = combine(combined, _setDistribution(baseline));
    }
    return rangeOf(combined);
  }

  /// The normal range of streak lengths from a single distance. Null until
  /// the window holds something to draw a rate from.
  ///
  /// The band never opens at zero, even when the 10th percentile lands there.
  /// Missing the first putt is common enough to be the 10th percentile for
  /// most players - 10% of rounds at a 90% rate, 30% at 70% - so by the
  /// arithmetic a duck is "the lower end of usual". Nobody reads it that way,
  /// and a range starting at zero says nothing. Flooring the band at one
  /// costs the zero atom's share of the coverage and buys a verdict players
  /// recognise.
  NormalRange? forStreak(SetBaseline baseline) {
    if (!baseline.hasHistory) return null;
    final band = rangeOf(
      streakLength(
        rate: baseline.rate,
        rho: rhoFor(distanceIndex: baseline.distanceIndex, rate: baseline.rate),
      ),
    );
    return NormalRange(
      low: math.min(math.max(band.low, minStreakBand), band.high),
      high: band.high,
      expected: band.expected,
    );
  }

  /// The normal range of *putts needed* to reach [target] hits from a single
  /// distance - hundred's whole round, and each of its quarter boxes.
  ///
  /// Null until the player has [minRounds] targets' worth of putts behind
  /// them at that distance, the same bar the made-putts games clear.
  NormalRange? forTarget({required SetBaseline baseline, required int target}) {
    if (target <= 0 || !baseline.hasHistory) return null;
    return rangeOf(
      puttsToTarget(
        target: target,
        rate: baseline.rate,
        rho: rhoFor(distanceIndex: baseline.distanceIndex, rate: baseline.rate),
      ),
    );
  }

  List<double> _setDistribution(SetBaseline baseline) {
    return distribution(
      n: baseline.n,
      rate: baseline.rate,
      rho: rhoFor(distanceIndex: baseline.distanceIndex, rate: baseline.rate),
    );
  }
}
