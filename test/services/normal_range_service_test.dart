import 'package:dgputt/services/data/normal_range_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const service = NormalRangeService();

  NormalRange range(int n, double rate, double rho) =>
      NormalRangeService.rangeOf(
        NormalRangeService.distribution(n: n, rate: rate, rho: rho),
      );

  group('beta-binomial percentiles', () {
    // Verified against the reference implementation in the putt-dependence
    // analysis; see PROMPT_normal_range_mvp.md.
    const vectors = [
      (20, 0.35, 0.0204, 4, 10),
      (20, 0.55, 0.0195, 8, 14),
      (20, 0.70, 0.0194, 11, 17),
      (20, 0.85, 0.0227, 14, 19),
      (20, 0.95, 0.0164, 18, 20),
      (50, 0.35, 0.0204, 11, 24),
      (50, 0.55, 0.0195, 21, 34),
      (50, 0.70, 0.0194, 29, 41),
      (50, 0.85, 0.0227, 38, 47),
      (50, 0.95, 0.0164, 45, 50),
    ];

    for (final (n, rate, rho, low, high) in vectors) {
      test('n=$n p=$rate rho=$rho -> [$low, $high]', () {
        final result = range(n, rate, rho);
        expect(result.low, low);
        expect(result.high, high);
        expect(result.expected, closeTo(n * rate, 0.05));
      });
    }

    test('distribution sums to 1 and stays inside [0, n]', () {
      final pmf = NormalRangeService.distribution(n: 6, rate: 0.72, rho: 0.02);
      expect(pmf, hasLength(7));
      expect(pmf.fold<double>(0, (a, b) => a + b), closeTo(1, 1e-12));
      expect(pmf.every((p) => p >= 0), isTrue);
    });

    test('rho = 0 degenerates to the plain binomial', () {
      final pmf = NormalRangeService.distribution(n: 4, rate: 0.5, rho: 0);
      expect(pmf[0], closeTo(0.0625, 1e-12));
      expect(pmf[1], closeTo(0.25, 1e-12));
      expect(pmf[2], closeTo(0.375, 1e-12));
      expect(range(20, 0.7, 0), const TypeMatcher<NormalRange>());
    });

    test('dependence widens the band, and more so for fifty than twenty', () {
      final twenty = range(20, 0.70, 0.0194);
      final twentyIndependent = range(20, 0.70, 0);
      final fifty = range(50, 0.70, 0.0194);
      final fiftyIndependent = range(50, 0.70, 0);
      expect(
        twenty.high - twenty.low,
        greaterThanOrEqualTo(twentyIndependent.high - twentyIndependent.low),
      );
      expect(
        fifty.high - fifty.low,
        greaterThan(fiftyIndependent.high - fiftyIndependent.low),
      );
    });

    test('a perfect rate does not divide by zero', () {
      final result = range(6, 1.0, 0.02);
      expect(result.high, 6);
      expect(result.expected, lessThanOrEqualTo(6));
    });
  });

  group('positionFor', () {
    const wide = NormalRange(low: 21, high: 33, expected: 27); // width 12

    test('below and above the band', () {
      expect(wide.positionFor(20), RangePosition.below);
      expect(wide.positionFor(34), RangePosition.above);
    });

    test('splits the inside of the band into thirds', () {
      expect(wide.positionFor(21), RangePosition.lowerEnd); // t = 0
      expect(wide.positionFor(24), RangePosition.lowerEnd); // t = 0.25
      expect(wide.positionFor(25), RangePosition.middle); // t = 1/3
      expect(wide.positionFor(27), RangePosition.middle); // t = 0.5
      expect(wide.positionFor(28), RangePosition.middle); // t = 7/12
      expect(wide.positionFor(29), RangePosition.upperEnd); // t = 2/3
      expect(wide.positionFor(33), RangePosition.upperEnd); // t = 1
    });

    test(
      'a zero-width band counts as the middle rather than dividing by zero',
      () {
        const point = NormalRange(low: 6, high: 6, expected: 6);
        expect(point.positionFor(6), RangePosition.middle);
        expect(point.positionFor(5), RangePosition.below);
        expect(point.positionFor(7), RangePosition.above);
      },
    );
  });

  group('puttsToTarget', () {
    NormalRange target(int r, double rate, double rho) =>
        NormalRangeService.rangeOf(
          NormalRangeService.puttsToTarget(target: r, rate: rate, rho: rho),
        );

    test('with no dependence it is the plain negative binomial', () {
      // Mean trials to r successes at rate p is r / p.
      for (final rate in [0.5, 0.7, 0.85]) {
        expect(target(100, rate, 0).expected, closeTo(100 / rate, 0.05));
      }
    });

    test('never reports fewer putts than hits', () {
      final pmf = NormalRangeService.puttsToTarget(
        target: 25,
        rate: 0.9,
        rho: 0.02,
      );
      expect(pmf.take(25).every((p) => p == 0), isTrue);
      expect(pmf.fold<double>(0, (a, b) => a + b), closeTo(1, 1e-9));
    });

    test('dependence widens the band around a similar centre', () {
      final independent = target(100, 0.7, 0);
      final dependent = target(100, 0.7, 0.0194);
      expect(dependent.expected, closeTo(independent.expected, 2));
      expect(
        dependent.high - dependent.low,
        greaterThan(independent.high - independent.low),
      );
    });

    test('a better rate needs fewer putts', () {
      final strong = target(100, 0.85, 0.0227);
      final average = target(100, 0.7, 0.0194);
      expect(strong.expected, lessThan(average.expected));
      expect(strong.low, lessThan(average.low));
      expect(strong.high, lessThan(average.high));
    });

    test('forTarget needs one target worth of history', () {
      const none = SetBaseline(distanceIndex: 3, hits: 0, putts: 0, n: 100);
      expect(service.forTarget(baseline: none, target: 100), isNull);
      const one = SetBaseline(distanceIndex: 3, hits: 70, putts: 100, n: 100);
      expect(service.forTarget(baseline: one, target: 100), isNotNull);
    });
  });

  group('streakLength', () {
    NormalRange streak(double rate, double rho) => NormalRangeService.rangeOf(
      NormalRangeService.streakLength(rate: rate, rho: rho),
    );

    test('with no dependence it is the plain geometric', () {
      // Mean makes before the first miss is p / (1 - p).
      for (final rate in [0.5, 0.8, 0.9, 0.95]) {
        expect(
          streak(rate, 0).expected,
          closeTo(rate / (1 - rate), 0.01),
          reason: 'p=$rate',
        );
      }
    });

    test(
      'normalises and starts at zero - a first-putt miss is a real round',
      () {
        final pmf = NormalRangeService.streakLength(rate: 0.8, rho: 0.0194);
        expect(pmf.fold<double>(0, (a, b) => a + b), closeTo(1, 1e-9));
        expect(pmf[0], greaterThan(0));
      },
    );

    test('a better putter runs longer', () {
      expect(
        streak(0.9, 0.0194).expected,
        greaterThan(streak(0.7, 0.0194).expected),
      );
      expect(streak(0.9, 0.0194).high, greaterThan(streak(0.7, 0.0194).high));
    });

    test('dependence lengthens the tail', () {
      final flat = streak(0.9, 0);
      final wobbly = streak(0.9, 0.0194);
      expect(wobbly.high, greaterThan(flat.high));
    });

    test('a perfect rate does not run away or divide by zero', () {
      final range = streak(1, 0.0194);
      expect(range.expected.isFinite, isTrue);
      expect(range.high, greaterThan(range.low));
    });

    test('a duck always reads as below usual, never as the low end of it', () {
      // Missing the first putt is the 10th percentile for most players - 10%
      // of rounds at a 90% rate - so the arithmetic alone would call it
      // ordinary. It is floored out of the band instead.
      for (final rate in [0.6, 0.7, 0.8, 0.9, 0.95]) {
        final band = service.forStreak(
          SetBaseline(
            distanceIndex: 3,
            hits: (rate * 1000).round(),
            putts: 1000,
            n: 1,
          ),
        )!;
        expect(band.verdictFor(0), RangeVerdict.below, reason: 'p=$rate');
        // The floor lifts the bound off zero and does nothing else - where
        // the percentile already sat above one it is left alone, so a strong
        // putter's short run still reads short.
        final natural = NormalRangeService.rangeOf(
          NormalRangeService.streakLength(
            rate: rate,
            rho: NormalRangeService.rhoFor(distanceIndex: 3, rate: rate),
          ),
        );
        expect(band.low, natural.low < 1 ? 1 : natural.low, reason: 'p=$rate');
      }
    });

    test('forStreak needs something behind it', () {
      const nothing = SetBaseline(distanceIndex: 3, hits: 0, putts: 0, n: 1);
      expect(service.forStreak(nothing), isNull);
      const some = SetBaseline(distanceIndex: 3, hits: 40, putts: 50, n: 1);
      expect(service.forStreak(some), isNotNull);
    });
  });

  group('fromStoredScores', () {
    test('reports the 10th and 90th by nearest rank', () {
      final scores = [for (var i = 1; i <= 20; i++) i * 10]; // 10..200
      final range = NormalRangeService.fromStoredScores(scores)!;
      expect(range.low, 20); // 2nd of 20
      expect(range.high, 180); // 18th of 20
      expect(range.expected, closeTo(105, 1e-9));
    });

    test('is order independent', () {
      final range = NormalRangeService.fromStoredScores([
        540,
        320,
        460,
        380,
        500,
        340,
        420,
        360,
        480,
        440,
        520,
        400,
      ])!;
      expect(range.low, 340);
      expect(range.high, 520);
    });

    test('returns null below ten rounds', () {
      expect(
        NormalRangeService.fromStoredScores([1, 2, 3, 4, 5, 6, 7, 8, 9]),
        isNull,
      );
      expect(
        NormalRangeService.fromStoredScores([1, 2, 3, 4, 5, 6, 7, 8, 9, 10]),
        isNotNull,
      );
    });
  });

  group('rho lookup', () {
    test('reads the documented distance and skill cells', () {
      expect(
        NormalRangeService.rhoFor(distanceIndex: 1, rate: 0.95),
        closeTo(0.0164, 1e-9),
      );
      expect(
        NormalRangeService.rhoFor(distanceIndex: 3, rate: 0.50),
        closeTo(0.0195, 1e-9),
      );
      expect(
        NormalRangeService.rhoFor(distanceIndex: 6, rate: 0.20),
        closeTo(0.0141, 1e-9),
      );
      expect(
        NormalRangeService.rhoFor(distanceIndex: 11, rate: 0.99),
        closeTo(0.0233, 1e-9),
      );
    });

    test('falls back to the global value off the ladder', () {
      expect(
        NormalRangeService.rhoFor(distanceIndex: 12, rate: 0.5),
        closeTo(NormalRangeService.globalRho, 1e-9),
      );
      expect(
        NormalRangeService.rhoFor(distanceIndex: -1, rate: 0.5),
        closeTo(NormalRangeService.globalRho, 1e-9),
      );
    });

    test('rho converts to the shapes the other games need', () {
      const rho = 0.0194;
      // A beta-binomial with this rho *is* Beta(p*k, (1-p)*k) with this k.
      expect(NormalRangeService.kappaFor(rho), closeTo((1 - rho) / rho, 1e-12));
      // And on the logit scale it lands on jyly's own fitted 0.288, from a
      // completely separate analysis.
      expect(
        NormalRangeService.sigmaFor(rho: rho, rate: 0.6),
        closeTo(0.288, 0.01),
      );
    });
  });

  group('forSet', () {
    SetBaseline baseline(int rounds, double rate) => SetBaseline(
      distanceIndex: 3,
      hits: (rounds * 6 * rate).round(),
      putts: rounds * 6,
      n: 6,
    );

    test('one round of history is enough to centre a band', () {
      // The width comes from the global rho table, so a thin history makes
      // the centre uncertain rather than the band wrong.
      expect(service.forSet(baseline(1, 0.7)), isNotNull);
      expect(service.forSet(baseline(5, 0.7)), isNotNull);
    });

    test('history shorter than the set being judged still bands it', () {
      // Six putts from this distance today against four in the window. The
      // old ratio gate greyed this out; the average behind it is fine.
      const stretched = SetBaseline(distanceIndex: 3, hits: 3, putts: 4, n: 6);
      final range = service.forSet(stretched)!;
      expect(range.low, lessThan(range.high));
      expect(range.expected, closeTo(6 * 0.75, 0.3));
    });

    test('only a distance with nothing behind it goes unbanded', () {
      const nothing = SetBaseline(distanceIndex: 3, hits: 0, putts: 0, n: 6);
      expect(service.forSet(nothing), isNull);
      // Putts but no makes gives no usable rate either.
      const noMakes = SetBaseline(distanceIndex: 3, hits: 0, putts: 30, n: 6);
      expect(service.forSet(noMakes), isNull);
    });

    test('returns null with no history at all', () {
      expect(
        service.forSet(
          const SetBaseline(distanceIndex: 3, hits: 0, putts: 0, n: 6),
        ),
        isNull,
      );
    });

    test('a set is only normal-perfect when clearing it is common', () {
      // Makes 95% from close range: 6/6 happens often enough to be ordinary.
      final strong = service.forSet(
        const SetBaseline(distanceIndex: 1, hits: 570, putts: 600, n: 6),
      )!;
      expect(strong.verdictFor(6), RangeVerdict.normal);

      // Makes 60% from range: 6/6 is a step above their norm.
      final average = service.forSet(
        const SetBaseline(distanceIndex: 5, hits: 360, putts: 600, n: 6),
      )!;
      expect(average.verdictFor(6), RangeVerdict.above);
      expect(average.verdictFor(1), RangeVerdict.below);
    });
  });

  group('forSets', () {
    List<SetBaseline> stations(List<double> rates) => [
      for (var i = 0; i < rates.length; i++)
        SetBaseline(
          distanceIndex: i + 1,
          hits: (600 * rates[i]).round(),
          putts: 600,
          n: 6,
        ),
    ];

    test('combines stations into a round-level band around their sum', () {
      final rates = [0.95, 0.90, 0.82, 0.72, 0.62, 0.50];
      final result = service.forSets(stations(rates))!;
      final expected = rates.fold<double>(0, (sum, r) => sum + r * 6);
      expect(result.expected, closeTo(expected, 0.2));
      expect(result.low, lessThan(result.expected));
      expect(result.high, greaterThan(result.expected));
      expect(result.high, lessThanOrEqualTo(36));
    });

    test('returns null when any station has no history at all', () {
      final none = [
        ...stations([0.9, 0.9, 0.9, 0.9, 0.9]),
        const SetBaseline(distanceIndex: 6, hits: 0, putts: 0, n: 6),
      ];
      expect(service.forSets(none), isNull);
      expect(service.forSets(const []), isNull);
    });
  });
}
