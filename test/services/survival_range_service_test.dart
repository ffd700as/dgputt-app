import 'package:dgputt/services/data/player_distance_curve.dart';
import 'package:dgputt/services/data/survival_range_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final date = DateTime(2026, 8, 6);

  /// A stats snapshot whose all-games per-distance record follows the
  /// population curve scaled by [scale].
  Map<String, dynamic> statsAtLevel(double scale) {
    final hits = List<int>.filled(12, 0);
    final putts = List<int>.filled(12, 0);
    for (var d = 0; d < 12; d++) {
      putts[d] = 400;
      hits[d] =
          (400 * (PlayerDistanceCurve.population[d] * scale).clamp(0.02, 0.98))
              .round();
    }
    return {
      '2026': {
        '8': {'hitsPerDst': hits, 'puttsPerDst': putts},
      },
      'hitsPerDst': hits,
      'puttsPerDst': putts,
    };
  }

  PlayerDistanceCurve curveAtLevel(double scale) =>
      PlayerDistanceCurve.from(stats: statsAtLevel(scale), date: date);

  group('the walk', () {
    test('normalises, whichever mode', () {
      for (final rienk in [false, true]) {
        final pmf = SurvivalRangeService.scorePmf(
          curve: curveAtLevel(1),
          lives: 3,
          rienk: rienk,
        );
        expect(
          pmf.fold<double>(0, (a, b) => a + b),
          closeTo(1, 1e-12),
          reason: 'rienk=$rienk',
        );
      }
    });

    test('cannot score past the top rung plus surviving lives', () {
      const lives = 3;
      final pmf = SurvivalRangeService.scorePmf(
        curve: curveAtLevel(1),
        lives: lives,
        rienk: false,
      );
      expect(pmf.length, SurvivalRangeService.rungs - 1 + lives + 1);
    });

    test('more lives gets you further', () {
      double mean(int lives) {
        final pmf = SurvivalRangeService.scorePmf(
          curve: curveAtLevel(1),
          lives: lives,
          rienk: false,
        );
        var m = 0.0;
        for (var s = 0; s < pmf.length; s++) {
          m += s * pmf[s];
        }
        return m;
      }

      expect(mean(3), greaterThan(mean(2)));
      expect(mean(2), greaterThan(mean(1)));
    });

    test('a better putter gets further', () {
      double mean(double scale) {
        final pmf = SurvivalRangeService.scorePmf(
          curve: curveAtLevel(scale),
          lives: 3,
          rienk: false,
        );
        var m = 0.0;
        for (var s = 0; s < pmf.length; s++) {
          m += s * pmf[s];
        }
        return m;
      }

      expect(mean(1.15), greaterThan(mean(1.0)));
      expect(mean(1.0), greaterThan(mean(0.8)));
    });

    test('with one life, classic ends on the first miss', () {
      // A single life makes the walk a plain run of makes, so the chance of
      // scoring zero is exactly the chance of missing the first putt.
      final curve = curveAtLevel(1);
      final pmf = SurvivalRangeService.scorePmf(
        curve: curve,
        lives: 1,
        rienk: false,
      );
      expect(pmf[0], closeTo(1 - curve.rateAt(0), 1e-12));
    });
  });

  group('forRound', () {
    const service = SurvivalRangeService();

    test('bands the score, and a stronger player bands higher', () {
      final weak = service.forRound(
        stats: statsAtLevel(0.8),
        date: date,
        lives: 3,
        rienk: false,
      )!;
      final strong = service.forRound(
        stats: statsAtLevel(1.15),
        date: date,
        lives: 3,
        rienk: false,
      )!;
      expect(weak.low, lessThanOrEqualTo(weak.high));
      expect(strong.expected, greaterThan(weak.expected));
      expect(strong.high, greaterThanOrEqualTo(weak.high));
    });

    test('rienk differs from classic at the same life count', () {
      final classic = service.forRound(
        stats: statsAtLevel(1),
        date: date,
        lives: 3,
        rienk: false,
      )!;
      final rienk = service.forRound(
        stats: statsAtLevel(1),
        date: date,
        lives: 3,
        rienk: true,
      )!;
      // Rienk spends every life each rung, so it burns out sooner.
      expect(rienk.expected, lessThan(classic.expected));
    });

    test('no band without a single measured putt anywhere', () {
      expect(
        service.forRound(stats: null, date: date, lives: 3, rienk: false),
        isNull,
      );
      expect(
        service.forRound(stats: const {}, date: date, lives: 3, rienk: false),
        isNull,
      );
    });
  });
}
