import 'dart:math' as math;

import 'package:dgputt/services/data/normal_range_service.dart';

/// The normal range of JYLY *points*, from an exact Markov walk over the
/// game's own distance rule.
///
/// JYLY sends you one step further out for every putt you make: a set of `h`
/// hits puts the next set at ladder index `h + 1` (5m–10m), starting at 10m.
/// That is negative feedback - a good set moves you where it is harder, a bad
/// one where it is easier - and it makes the game far quieter mechanically
/// than its 100 putts suggest: the spread compresses to 0.68x binomial.
///
/// Which is exactly why the obvious baseline is the wrong one. Judged against
/// `Binomial(100, p)` a JYLY round looks unusually steady and every player
/// reads as more consistent than they are. The walk below *is* the baseline,
/// and against it JYLY turns out to carry more round-to-round movement than
/// twenty or fifty, not less.
///
/// A player is one number here - a skill offset applied to the population
/// curve on the logit scale - rather than six free per-distance rates. That
/// is the shrinkage: it keeps a player who has barely putted from 5m from
/// inventing a rate there, and it is the parameterisation the model was
/// fitted under.
///
/// See `Scripts/outputs/jyly_spread_findings.md` and `Scripts/jyly_spread.py`,
/// whose `score_pmf`/`mix_pmf` this ports. The distance rule itself is
/// confirmed both in `jyly.dart` and by replay against 4,211 stored rounds.
class JylyRangeService {
  const JylyRangeService();

  /// Population make rate at ladder indices 1–6 (5m–10m).
  ///
  /// Estimated from *twenty and fifty* rounds only, never from JYLY. Fed
  /// through this walk with no fitting they predict a mean within 2.6 points
  /// of observed, which is the strongest evidence the distance rule is right.
  static const List<double> populationRates = [
    0.830, // 5m
    0.768, // 6m
    0.712, // 7m
    0.632, // 8m
    0.503, // 9m
    0.413, // 10m
  ];

  /// Jyly's own fitted within-player wobble, in logit units. No longer the
  /// value used - kept because it is what validates the port, and because it
  /// is the independent check on the shared one below.
  static const double fittedWithinPlayerSigma = 0.288;

  /// Ladder index whose rho stands for the round. Jyly's servo parks most
  /// players around 8m whatever they open on, so that is where its wobble is
  /// really measured.
  static const int _representativeIndex = 4;

  static const int sets = 20;
  static const int puttsPerSet = 5;

  /// Ladder index the round opens at - 10m, the far end.
  static const int startIndex = 6;

  static const int firstIndex = 1;
  static const int lastIndex = 6;

  /// Rounds of history required before a range is worth showing.
  static const int minRounds = NormalRangeService.minRounds;

  /// Highest reachable points total: every putt made from 10m.
  static const int maxPoints = sets * puttsPerSet * 10;

  static const double _minRate = 0.02;
  static const double _maxRate = 0.98;
  static const double _maxOffset = 4;

  static const List<int> _binomial5 = [1, 5, 10, 10, 5, 1];

  /// Points a hit is worth at [ladderIndex] - the distance in metres.
  static int pointsPerHit(int ladderIndex) => ladderIndex + 4;

  /// The player's normal points range for a JYLY round.
  ///
  /// [hitsPerDst] and [puttsPerDst] are their per-distance totals over the
  /// comparison window, indexed on the 0–11 ladder. Null when the history is
  /// too thin, or when the round was not played on the 5m–10m ladder this
  /// curve describes (long mode putts 10m–15m and has no fitted curve).
  NormalRange? forRound({
    required List<int> hitsPerDst,
    required List<int> puttsPerDst,
    required int rounds,
  }) {
    if (rounds < minRounds) return null;
    // Long mode putts 10m-15m, off the end of this curve. Refuse rather than
    // stretch a 5m-10m fit over distances it never saw.
    for (var i = 0; i < puttsPerDst.length; i++) {
      if (i < firstIndex || i > lastIndex) {
        if (puttsPerDst[i] > 0) return null;
      }
    }
    final offset = estimateSkillOffset(
      hitsPerDst: hitsPerDst,
      puttsPerDst: puttsPerDst,
    );
    if (offset == null) return null;
    final pmf = mixedScorePmf(offset: offset, sigma: sigmaFor(offset));
    return NormalRangeService.rangeOf(pmf);
  }

  /// The round-to-round wobble to use, read off the shared rho table rather
  /// than jyly's own fit.
  ///
  /// The two agree: at a typical rate the global rho works out to 0.28-0.30
  /// logit units against the 0.288 jyly's own rounds gave. Two games, two
  /// analyses, one number - so taking the shared one costs nothing here and
  /// keeps every game's spread coming from the same place.
  static double sigmaFor(double offset) {
    final rate = _shift(
      populationRates[_representativeIndex - firstIndex],
      offset,
    );
    return NormalRangeService.sigmaFor(
      rho: NormalRangeService.rhoFor(
        distanceIndex: _representativeIndex,
        rate: rate,
      ),
      rate: rate,
    );
  }

  /// The single logit-scale offset that reconciles the population curve with
  /// what the player has actually made, weighted by where they putted.
  ///
  /// Solves `sum_d putts_d * expit(logit(pop_d) + offset) == sum_d hits_d` by
  /// bisection - the left side rises monotonically in the offset, so this is
  /// exact to the tolerance. Null when the window holds no putts on this
  /// ladder.
  static double? estimateSkillOffset({
    required List<int> hitsPerDst,
    required List<int> puttsPerDst,
  }) {
    var totalHits = 0;
    var totalPutts = 0;
    for (var i = firstIndex; i <= lastIndex; i++) {
      if (i >= puttsPerDst.length) break;
      final putts = puttsPerDst[i];
      if (putts <= 0) continue;
      totalPutts += putts;
      totalHits += i < hitsPerDst.length ? hitsPerDst[i] : 0;
    }
    if (totalPutts <= 0) return null;

    double predicted(double offset) {
      var made = 0.0;
      for (var i = firstIndex; i <= lastIndex; i++) {
        if (i >= puttsPerDst.length) break;
        final putts = puttsPerDst[i];
        if (putts <= 0) continue;
        made += putts * _shift(populationRates[i - firstIndex], offset);
      }
      return made;
    }

    var low = -_maxOffset;
    var high = _maxOffset;
    if (totalHits <= predicted(low)) return low;
    if (totalHits >= predicted(high)) return high;
    for (var i = 0; i < 60; i++) {
      final mid = (low + high) / 2;
      if (predicted(mid) < totalHits) {
        low = mid;
      } else {
        high = mid;
      }
    }
    return (low + high) / 2;
  }

  static double _shift(double rate, double offset) {
    final clamped = rate.clamp(_minRate, _maxRate);
    final x = math.log(clamped / (1 - clamped)) + offset;
    return 1 / (1 + math.exp(-x));
  }

  /// Points distribution for a player sitting exactly at [offset], with no
  /// round-to-round movement.
  ///
  /// Exact forward DP over (set, distance, points so far). The distance rule
  /// is what couples the axes: a set of `h` hits both scores
  /// `h * pointsPerHit(d)` and sends the next set to index `h + 1`, so the
  /// walk cannot be factored into independent sets.
  ///
  /// [inPoints] false scores a plain hit count instead, which is the quantity
  /// the published figures are quoted in and what the tests check against.
  static List<double> scorePmf({required double offset, bool inPoints = true}) {
    final rates = [for (final rate in populationRates) _shift(rate, offset)];
    // Per-distance chance of h hits in a set.
    final setOdds = [
      for (final p in rates)
        [
          for (var h = 0; h <= puttsPerSet; h++)
            _binomial5[h] *
                math.pow(p, h).toDouble() *
                math.pow(1 - p, puttsPerSet - h).toDouble(),
        ],
    ];

    final width = (inPoints ? maxPoints : sets * puttsPerSet) + 1;
    const lanes = lastIndex - firstIndex + 1;
    // state[(d - firstIndex) * width + score]
    var state = List<double>.filled(lanes * width, 0);
    state[(startIndex - firstIndex) * width] = 1;
    // Nothing above this is reachable yet, so the inner loop can stop there.
    var reached = 0;

    for (var set = 0; set < sets; set++) {
      final next = List<double>.filled(lanes * width, 0);
      var nextReached = reached;
      for (var lane = 0; lane < lanes; lane++) {
        final base = lane * width;
        final odds = setOdds[lane];
        final step = inPoints ? pointsPerHit(lane + firstIndex) : 1;
        for (var h = 0; h <= puttsPerSet; h++) {
          final chance = odds[h];
          if (chance == 0) continue;
          final gain = step * h;
          // h hits sends the next set to ladder index h + 1.
          final target = (h + 1 - firstIndex) * width;
          for (var score = 0; score <= reached; score++) {
            final mass = state[base + score];
            if (mass == 0) continue;
            next[target + score + gain] += mass * chance;
          }
          if (reached + gain > nextReached) nextReached = reached + gain;
        }
      }
      state = next;
      reached = math.min(nextReached, width - 1);
    }

    final pmf = List<double>.filled(width, 0);
    for (var lane = 0; lane < lanes; lane++) {
      final base = lane * width;
      for (var score = 0; score < width; score++) {
        pmf[score] += state[base + score];
      }
    }
    return pmf;
  }

  /// [scorePmf] with the player's offset spread over its round-to-round
  /// movement, `Normal(offset, sigma)`, by 40-node Gauss–Hermite.
  ///
  /// Degenerates to the single-offset walk at sigma zero, which is the right
  /// limit and also what a player with no measurable movement should get.
  static List<double> mixedScorePmf({
    required double offset,
    required double sigma,
    bool inPoints = true,
  }) {
    if (!(sigma > 0)) return scorePmf(offset: offset, inPoints: inPoints);

    // Forty walks over a 6 x 1001 grid runs about 40ms - fine once, but the
    // summary panel rebuilds on every setState (the save spinner alone does
    // it twice), and a player's offset does not move between those frames.
    // One slot is enough: the summary only ever asks about one player.
    final key = '$offset|$sigma|$inPoints';
    if (key == _cacheKey) return _cached!;

    List<double>? acc;
    var norm = 0.0;
    for (var i = 0; i < _nodes.length; i++) {
      final weight = _weights[i];
      if (weight <= 0) continue;
      final pmf = scorePmf(
        offset: offset + sigma * _nodes[i],
        inPoints: inPoints,
      );
      acc ??= List<double>.filled(pmf.length, 0);
      for (var s = 0; s < pmf.length; s++) {
        acc[s] += weight * pmf[s];
      }
      norm += weight;
    }
    if (acc == null || norm <= 0) {
      return scorePmf(offset: offset, inPoints: inPoints);
    }
    final pmf = [for (final v in acc) v / norm];
    _cacheKey = key;
    _cached = pmf;
    return pmf;
  }

  static String? _cacheKey;
  static List<double>? _cached;

  /// Drops the memoised distribution. Only needed by tests that care about
  /// the cost of a cold call.
  static void clearCache() {
    _cacheKey = null;
    _cached = null;
  }

  /// 40-node Gauss-Hermite quadrature for a standard normal (probabilists'
  /// weighting); the weights sum to 1. Constants rather than computed - they
  /// never change, and the root-finder has no other use here.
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
