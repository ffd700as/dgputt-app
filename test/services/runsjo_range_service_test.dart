import 'dart:math' as math;

import 'package:dgputt/services/data/runsjo_range_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const service = RunsjoRangeService();

  /// Mean and SD of a stations pmf, for comparing against the fitted figures
  /// in runsjo_spread_findings.md.
  (double, double) moments(List<double> pmf) {
    var mean = 0.0;
    var second = 0.0;
    for (var n = 0; n < pmf.length; n++) {
      mean += n * pmf[n];
      second += n * n * pmf[n];
    }
    return (mean, math.sqrt(second - mean * mean));
  }

  group('port matches the reference fit', () {
    // model_sd_stations from Scripts/outputs/runsjo_checkpoint_results.json,
    // each at the (rate, kappa, split) it was fitted with.
    const expected = {0: 3.712, 1: 5.319, 2: 5.768};

    for (final level in expected.keys) {
      test('runsjo$level reproduces the published model SD', () {
        final ladder = RunsjoRangeService.ladders[level]!;
        final pmf = RunsjoRangeService.mixedRoundPmf(
          ladder: ladder,
          rate: ladder.rate,
          kappa: ladder.kappa,
          conditionOnClean: true,
        )!;
        final (_, sd) = moments(pmf);
        expect(sd, closeTo(expected[level]!, 0.005));
      });
    }

    test('reproduces the reference mean to six decimals', () {
      const means = {0: 7.685564, 1: 9.631365, 2: 10.237472};
      for (final level in means.keys) {
        final ladder = RunsjoRangeService.ladders[level]!;
        final pmf = RunsjoRangeService.mixedRoundPmf(
          ladder: ladder,
          rate: ladder.rate,
          kappa: ladder.kappa,
          conditionOnClean: true,
        )!;
        final (mean, _) = moments(pmf);
        expect(mean, closeTo(means[level]!, 1e-6), reason: 'runsjo$level');
      }
    });

    test(
      'reproduces the published percentile table under its conditioning',
      () {
        // "Revised practical numbers (levels 0-2)" in the findings doc. Those
        // percentiles were taken over clean rounds only, so they only line up
        // when the model is conditioned the same way.
        const published = {0: (10, 24), 1: (10, 32), 2: (10, 34)};
        for (final level in published.keys) {
          final ladder = RunsjoRangeService.ladders[level]!;
          final pmf = RunsjoRangeService.mixedRoundPmf(
            ladder: ladder,
            rate: ladder.rate,
            kappa: ladder.kappa,
            conditionOnClean: true,
          )!;
          var cumulative = 0.0;
          int? low;
          int? high;
          for (var n = 0; n < pmf.length; n++) {
            cumulative += pmf[n];
            if (low == null && cumulative >= 0.10) low = 2 * n;
            if (high == null && cumulative >= 0.90) high = 2 * n;
          }
          final (p10, p90) = published[level]!;
          expect(low, p10, reason: 'runsjo$level p10');
          expect(high, p90, reason: 'runsjo$level p90');
        }
      },
    );
  });

  group('the 100-putt cap', () {
    test('a round that runs out of putts scores 100 and is counted', () {
      final ladder = RunsjoRangeService.ladders[3]!;
      final pmf = RunsjoRangeService.mixedRoundPmf(
        ladder: ladder,
        rate: ladder.rate,
        kappa: ladder.kappa,
      )!;
      // The cap is a real outcome with real mass on it, not a truncation.
      expect(pmf[RunsjoRangeService.maxStations], greaterThan(0.05));
      expect(pmf.fold<double>(0, (a, b) => a + b), closeTo(1, 1e-12));
    });

    test('counting the capped rounds widens the band, as it must', () {
      final ladder = RunsjoRangeService.ladders[2]!;
      (int, int) bandOf({required bool clean}) {
        final pmf = RunsjoRangeService.mixedRoundPmf(
          ladder: ladder,
          rate: ladder.rate,
          kappa: ladder.kappa,
          conditionOnClean: clean,
        )!;
        var c = 0.0;
        int? lo;
        int? hi;
        for (var n = 0; n < pmf.length; n++) {
          c += pmf[n];
          if (lo == null && c >= 0.10) lo = n;
          if (hi == null && c >= 0.90) hi = n;
        }
        return (lo!, hi!);
      }

      final (cleanLo, cleanHi) = bandOf(clean: true);
      final (allLo, allHi) = bandOf(clean: false);
      // Dropping the rounds that ran long is what made the old band flattering.
      expect(allHi, greaterThan(cleanHi));
      expect(allLo, cleanLo);
    });

    test('the bottom rung reflects rather than swallowing the round', () {
      // A back-step at the boundary costs two putts and no ground, so the
      // mass stays in play instead of leaving the population.
      final bouncy = RunsjoRangeService.legPmf(rate: 0.35, netAdvances: 3);
      final dropped = RunsjoRangeService.legPmf(
        rate: 0.35,
        netAdvances: 3,
        dropReflected: true,
      );
      expect(
        bouncy.fold<double>(0, (a, b) => a + b),
        greaterThan(dropped.fold<double>(0, (a, b) => a + b)),
      );
    });
  });

  group('long ladders', () {
    test('every level now reports a band', () {
      for (var level = 0; level <= 8; level++) {
        expect(
          RunsjoRangeService.supportsLevel(level),
          isTrue,
          reason: 'runsjo$level',
        );
        expect(
          service.forRound(level: level, hits: 7000, putts: 10000, rounds: 40),
          isNotNull,
          reason: 'runsjo$level',
        );
      }
      expect(RunsjoRangeService.supportsLevel(9), isFalse);
    });

    test('a long ladder takes longer than a short one', () {
      final short = service.forRound(
        level: 0,
        hits: 7000,
        putts: 10000,
        rounds: 40,
      )!;
      final long = service.forRound(
        level: 3,
        hits: 7000,
        putts: 10000,
        rounds: 40,
      )!;
      expect(long.expected, greaterThan(short.expected));
      expect(long.low, greaterThan(short.low));
    });

    test('never reports a round longer than the cap', () {
      for (var level = 0; level <= 8; level++) {
        final range = service.forRound(
          level: level,
          hits: 4000, // a weak player, so the cap really bites
          putts: 10000,
          rounds: 40,
        )!;
        expect(range.high, lessThanOrEqualTo(100), reason: 'runsjo$level');
      }
    });
  });

  group('leg pmf', () {
    test('cannot finish in fewer stations than it needs advances', () {
      final pmf = RunsjoRangeService.legPmf(rate: 0.8, netAdvances: 3);
      expect(pmf[0], 0);
      expect(pmf[1], 0);
      expect(pmf[2], 0);
      expect(pmf[3], closeTo(math.pow(0.8 * 0.8, 3).toDouble(), 1e-12));
    });

    test('leaves out the paths still walking at the cap', () {
      final pmf = RunsjoRangeService.legPmf(rate: 0.6, netAdvances: 4);
      final total = pmf.fold<double>(0, (a, b) => a + b);
      expect(total, lessThan(1));
      expect(total, greaterThan(0));
    });

    test('a perfect rate never divides by zero and finishes at once', () {
      final pmf = RunsjoRangeService.legPmf(rate: 1, netAdvances: 3);
      expect(pmf.every((v) => v.isFinite), isTrue);
      expect(pmf[3], closeTo(1, 1e-12));
    });
  });

  group('round pmf', () {
    test('the shortest round is R stations', () {
      final ladder = RunsjoRangeService.ladders[0]!;
      final pmf = RunsjoRangeService.roundPmf(ladder: ladder, rate: 0.8)!;
      for (var n = 0; n < ladder.netAdvances; n++) {
        expect(pmf[n], 0, reason: 'n=$n is below R');
      }
      expect(pmf[ladder.netAdvances], greaterThan(0));
    });

    test('normalises to one', () {
      final pmf = RunsjoRangeService.roundPmf(
        ladder: RunsjoRangeService.ladders[1]!,
        rate: 0.7,
      )!;
      expect(pmf.fold<double>(0, (a, b) => a + b), closeTo(1, 1e-12));
    });

    test('the leg split is symmetric, as a convolution must be', () {
      const a = RunsjoLadder(up: 1, down: 4, rate: 0.75, kappa: 12);
      const b = RunsjoLadder(up: 4, down: 1, rate: 0.75, kappa: 12);
      final pa = RunsjoRangeService.roundPmf(ladder: a, rate: 0.75)!;
      final pb = RunsjoRangeService.roundPmf(ladder: b, rate: 0.75)!;
      for (var n = 0; n < pa.length; n++) {
        expect(pb[n], closeTo(pa[n], 1e-12));
      }
    });
  });

  group('wobble', () {
    test('spreads the distribution well beyond a single rate', () {
      final ladder = RunsjoRangeService.ladders[0]!;
      final single = RunsjoRangeService.roundPmf(
        ladder: ladder,
        rate: ladder.rate,
      )!;
      final mixed = RunsjoRangeService.mixedRoundPmf(
        ladder: ladder,
        rate: ladder.rate,
        kappa: ladder.kappa,
      )!;
      final (_, singleSd) = moments(single);
      final (_, mixedSd) = moments(mixed);
      // The whole finding: ignoring round-to-round wobble reports a range far
      // too narrow.
      expect(mixedSd, greaterThan(singleSd * 1.4));
    });

    test('degenerates to the single-rate walk as kappa grows', () {
      final ladder = RunsjoRangeService.ladders[0]!;
      final single = RunsjoRangeService.roundPmf(ladder: ladder, rate: 0.8)!;
      for (final kappa in [5000.0, 1e9]) {
        final mixed = RunsjoRangeService.mixedRoundPmf(
          ladder: ladder,
          rate: 0.8,
          kappa: kappa,
        )!;
        for (var n = 0; n < single.length; n++) {
          expect(mixed[n], closeTo(single[n], 1e-12), reason: 'kappa=$kappa');
        }
      }
    });
  });

  group('forRound', () {
    test('reports an even, inclusive band in putts', () {
      final range = service.forRound(
        level: 0,
        hits: 8313,
        putts: 10000,
        rounds: 40,
      )!;
      expect(range.low.isEven, isTrue);
      expect(range.high.isEven, isTrue);
      expect(range.low, lessThan(range.high));
      // Two putts a station, and a level-0 round needs five stations.
      expect(range.low, greaterThanOrEqualTo(10));
      expect(range.high, lessThanOrEqualTo(100));
    });

    test('a stronger putter finishes sooner', () {
      final strong = service.forRound(
        level: 0,
        hits: 9200,
        putts: 10000,
        rounds: 40,
      )!;
      final weak = service.forRound(
        level: 0,
        hits: 7000,
        putts: 10000,
        rounds: 40,
      )!;
      expect(strong.expected, lessThan(weak.expected));
      expect(strong.high, lessThan(weak.high));
    });

    test('one round of history is enough', () {
      expect(
        service.forRound(level: 0, hits: 800, putts: 1000, rounds: 0),
        isNull,
      );
      expect(
        service.forRound(level: 0, hits: 800, putts: 1000, rounds: 1),
        isNotNull,
      );
    });

    test('an unknown level reports nothing', () {
      expect(RunsjoRangeService.supportsLevel(9), isFalse);
      expect(
        service.forRound(level: 9, hits: 800, putts: 1000, rounds: 40),
        isNull,
      );
    });

    test('a perfect record does not divide by zero', () {
      final range = service.forRound(
        level: 0,
        hits: 1000,
        putts: 1000,
        rounds: 40,
      );
      expect(range, isNotNull);
      expect(range!.expected.isFinite, isTrue);
    });
  });
}
