import 'dart:math' as math;

import 'package:dgputt/services/data/jyly_range_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const service = JylyRangeService();

  (double, double) moments(List<double> pmf) {
    var mean = 0.0;
    var second = 0.0;
    for (var s = 0; s < pmf.length; s++) {
      mean += s * pmf[s];
      second += s * s * pmf[s];
    }
    return (mean, math.sqrt(second - mean * mean));
  }

  group('port matches the reference', () {
    test(
      'the population curve predicts the published mean and mechanism SD',
      () {
        // The out-of-sample check that validates the distance rule: rates taken
        // from twenty/fifty only, no fitting, no wobble.
        final pmf = JylyRangeService.scorePmf(offset: 0, inPoints: false);
        final (mean, sd) = moments(pmf);
        expect(mean, closeTo(60.007, 0.01)); // findings quote 59.99
        // The feedback rule compresses spread to 0.68x binomial; this is the
        // "mechanism-only" SD the findings put at 3.36.
        expect(sd, closeTo(3.349, 0.01));
      },
    );

    test(
      'is far quieter than the binomial baseline it is often judged against',
      () {
        final pmf = JylyRangeService.scorePmf(offset: 0, inPoints: false);
        final (mean, sd) = moments(pmf);
        final binomialSd = math.sqrt(100 * (mean / 100) * (1 - mean / 100));
        expect(sd / binomialSd, closeTo(0.68, 0.02));
      },
    );

    test('within-player wobble reproduces the published within-player SD', () {
      final pmf = JylyRangeService.mixedScorePmf(
        offset: 0,
        sigma: JylyRangeService.fittedWithinPlayerSigma,
        inPoints: false,
      );
      final (mean, sd) = moments(pmf);
      expect(mean, closeTo(59.957, 0.01));
      expect(sd, closeTo(5.621, 0.01)); // findings quote 5.66
    });

    test('and is wider than the mechanism alone, by the documented factor', () {
      final (_, mech) = moments(
        JylyRangeService.scorePmf(offset: 0, inPoints: false),
      );
      final (_, withWobble) = moments(
        JylyRangeService.mixedScorePmf(
          offset: 0,
          sigma: JylyRangeService.fittedWithinPlayerSigma,
          inPoints: false,
        ),
      );
      expect(withWobble / mech, closeTo(1.68, 0.02));
    });
  });

  group('the walk itself', () {
    test('normalises', () {
      for (final offset in [-1.0, 0.0, 1.0]) {
        final pmf = JylyRangeService.scorePmf(offset: offset);
        expect(pmf.fold<double>(0, (a, b) => a + b), closeTo(1, 1e-9));
      }
    });

    test('cannot score above every putt made from the far end', () {
      final pmf = JylyRangeService.scorePmf(offset: 0);
      expect(pmf.length, JylyRangeService.maxPoints + 1);
      expect(pmf.last, greaterThan(0)); // a perfect round holds you at 10m
      final (mean, _) = moments(pmf);
      expect(mean, lessThan(JylyRangeService.maxPoints.toDouble()));
    });

    test(
      'a perfect round is exactly 1000 points, and its odds are p(10m)^100',
      () {
        // 5 hits keeps the next set at index 6, so a flawless round never
        // leaves 10m: 100 putts x 10m.
        final pmf = JylyRangeService.scorePmf(offset: 0);
        final rate = JylyRangeService.populationRates.last;
        expect(pmf.last, closeTo(math.pow(rate, 100).toDouble(), 1e-30));
      },
    );

    test('a better player scores more', () {
      final (weak, _) = moments(JylyRangeService.scorePmf(offset: -0.5));
      final (mid, _) = moments(JylyRangeService.scorePmf(offset: 0));
      final (strong, _) = moments(JylyRangeService.scorePmf(offset: 0.5));
      expect(weak, lessThan(mid));
      expect(mid, lessThan(strong));
    });

    test('degenerates to the plain walk when there is no wobble', () {
      final plain = JylyRangeService.scorePmf(offset: 0.2);
      final mixed = JylyRangeService.mixedScorePmf(offset: 0.2, sigma: 0);
      for (var s = 0; s < plain.length; s++) {
        expect(mixed[s], closeTo(plain[s], 1e-15));
      }
    });
  });

  group('skill offset', () {
    List<int> putts(int each) => [
      0,
      for (var i = 0; i < 6; i++) each,
      0,
      0,
      0,
      0,
      0,
    ];

    test('a player exactly on the population curve reads as zero offset', () {
      final perDistance = putts(1000);
      final hits = <int>[
        0,
        for (var i = 0; i < 6; i++)
          (1000 * JylyRangeService.populationRates[i]).round(),
        0,
        0,
        0,
        0,
        0,
      ];
      final offset = JylyRangeService.estimateSkillOffset(
        hitsPerDst: hits,
        puttsPerDst: perDistance,
      )!;
      expect(offset, closeTo(0, 0.005));
    });

    test('moves with the player, in the right direction', () {
      final perDistance = putts(1000);
      double offsetFor(double rateScale) =>
          JylyRangeService.estimateSkillOffset(
            hitsPerDst: [
              0,
              for (var i = 0; i < 6; i++)
                (1000 * JylyRangeService.populationRates[i] * rateScale)
                    .round()
                    .clamp(0, 1000),
              0,
              0,
              0,
              0,
              0,
            ],
            puttsPerDst: perDistance,
          )!;
      expect(offsetFor(0.8), lessThan(0));
      expect(offsetFor(1.15), greaterThan(0));
    });

    test('a perfect record clamps instead of dividing by zero', () {
      final offset = JylyRangeService.estimateSkillOffset(
        hitsPerDst: putts(1000),
        puttsPerDst: putts(1000),
      );
      expect(offset, isNotNull);
      expect(offset!.isFinite, isTrue);
      final pmf = JylyRangeService.scorePmf(offset: offset);
      expect(pmf.fold<double>(0, (a, b) => a + b), closeTo(1, 1e-9));
    });

    test('is null with no putts on the 5-10m ladder', () {
      expect(
        JylyRangeService.estimateSkillOffset(
          hitsPerDst: List<int>.filled(12, 0),
          puttsPerDst: List<int>.filled(12, 0),
        ),
        isNull,
      );
    });
  });

  group('memoisation', () {
    test('a repeat call returns the same distribution, and fast', () {
      JylyRangeService.clearCache();
      final cold = Stopwatch()..start();
      final first = JylyRangeService.mixedScorePmf(offset: 0.1, sigma: 0.288);
      cold.stop();
      final warm = Stopwatch()..start();
      final second = JylyRangeService.mixedScorePmf(offset: 0.1, sigma: 0.288);
      warm.stop();
      expect(identical(first, second), isTrue);
      expect(warm.elapsedMicroseconds, lessThan(cold.elapsedMicroseconds));
    });

    test('a different player is not served the previous one cache', () {
      final a = JylyRangeService.mixedScorePmf(offset: -0.4, sigma: 0.288);
      final b = JylyRangeService.mixedScorePmf(offset: 0.4, sigma: 0.288);
      var meanA = 0.0;
      var meanB = 0.0;
      for (var s = 0; s < a.length; s++) {
        meanA += s * a[s];
        meanB += s * b[s];
      }
      expect(meanA, lessThan(meanB));
    });
  });

  group('forRound', () {
    List<int> ladderPutts(int each) => [
      0,
      for (var i = 0; i < 6; i++) each,
      0,
      0,
      0,
      0,
      0,
    ];

    test('bands the points a population-average player posts', () {
      final range = service.forRound(
        hitsPerDst: [
          0,
          for (var i = 0; i < 6; i++)
            (1000 * JylyRangeService.populationRates[i]).round(),
          0,
          0,
          0,
          0,
          0,
        ],
        puttsPerDst: ladderPutts(1000),
        rounds: 40,
      )!;
      // Points, not hits: mean ~472 with the within-player wobble.
      expect(range.expected, closeTo(471.8, 1));
      expect(range.low, closeTo(390, 3));
      expect(range.high, closeTo(555, 3));
      expect(range.low, lessThan(range.high));
    });

    test('one round of history is enough', () {
      expect(
        service.forRound(
          hitsPerDst: ladderPutts(400),
          puttsPerDst: ladderPutts(1000),
          rounds: 0,
        ),
        isNull,
      );
      expect(
        service.forRound(
          hitsPerDst: ladderPutts(400),
          puttsPerDst: ladderPutts(1000),
          rounds: 1,
        ),
        isNotNull,
      );
    });

    test('refuses a ladder the population curve does not cover', () {
      // Long mode putts 10-15m, ladder indices 6-11. Only index 6 overlaps,
      // so stretching this 5-10m curve over it would be invention.
      final longMode = List<int>.filled(12, 0);
      for (var i = 6; i <= 11; i++) {
        longMode[i] = 500;
      }
      expect(
        service.forRound(
          hitsPerDst: [for (final p in longMode) (p * 0.4).round()],
          puttsPerDst: longMode,
          rounds: 40,
        ),
        isNull,
      );
    });
  });
}
