import 'package:dgputt/services/data/player_distance_curve.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final date = DateTime(2026, 8, 6);

  Map<String, dynamic> stats({
    Map<int, (int, int)> window = const {},
    Map<int, (int, int)> lifetime = const {},
  }) {
    List<int> hits(Map<int, (int, int)> m) => [
      for (var d = 0; d < 12; d++) m[d]?.$1 ?? 0,
    ];
    List<int> putts(Map<int, (int, int)> m) => [
      for (var d = 0; d < 12; d++) m[d]?.$2 ?? 0,
    ];
    return {
      '2026': {
        '8': {'hitsPerDst': hits(window), 'puttsPerDst': putts(window)},
      },
      'hitsPerDst': hits(lifetime),
      'puttsPerDst': putts(lifetime),
    };
  }

  group('population curve', () {
    test('falls monotonically with distance', () {
      for (var d = 1; d < PlayerDistanceCurve.rungs; d++) {
        expect(
          PlayerDistanceCurve.population[d],
          lessThan(PlayerDistanceCurve.population[d - 1]),
          reason: 'rung $d',
        );
      }
    });

    test('keeps the fitted 5-10m values exactly', () {
      const fitted = [0.830, 0.768, 0.712, 0.632, 0.503, 0.413];
      for (var i = 0; i < fitted.length; i++) {
        expect(PlayerDistanceCurve.population[i + 1], closeTo(fitted[i], 1e-9));
      }
    });
  });

  group('the cascade', () {
    test('prefers the recent window when it has enough putts', () {
      final curve = PlayerDistanceCurve.from(
        stats: stats(
          window: {5: (80, 100)}, // 80% lately
          lifetime: {5: (20, 100)}, // 20% historically
        ),
        date: date,
      );
      expect(curve.rateAt(5), closeTo(0.80, 1e-9));
      expect(curve.isMeasured(5), isTrue);
    });

    test('falls back to all-time for a rung not visited lately', () {
      final curve = PlayerDistanceCurve.from(
        stats: stats(
          window: {5: (2, 3)}, // under the putt floor
          lifetime: {5: (30, 100)},
        ),
        date: date,
      );
      expect(curve.rateAt(5), closeTo(0.30, 1e-9));
    });

    test('a rung with putts but no makes is censoring, not a measurement', () {
      // This is exactly what survival leaves behind on the rung you died on.
      final curve = PlayerDistanceCurve.from(
        stats: stats(
          window: {8: (0, 40)}, // 40 putts, never made one
          lifetime: {8: (12, 100)},
        ),
        date: date,
      );
      expect(curve.rateAt(8), closeTo(0.12, 1e-9));
      expect(curve.rateAt(8), greaterThan(0));
    });

    test('a rung never putted from falls to the curve at the player level', () {
      // Measured only up to 8m, and well above population there.
      final measured = {
        for (var d = 0; d <= 4; d++)
          d: ((400 * PlayerDistanceCurve.population[d] * 1.1).round(), 400),
      };
      final curve = PlayerDistanceCurve.from(
        stats: stats(window: measured, lifetime: measured),
        date: date,
      );
      expect(curve.isMeasured(11), isFalse);
      // Never zero, always below the nearer rungs, and lifted by the
      // player's own level rather than sitting on the population value.
      expect(curve.rateAt(11), greaterThan(0));
      expect(curve.rateAt(11), lessThan(curve.rateAt(8)));
      expect(curve.skillOffset, greaterThan(0));
      expect(curve.rateAt(11), greaterThan(PlayerDistanceCurve.population[11]));
    });

    test('a weaker player is shifted down, not just clipped', () {
      final weak = PlayerDistanceCurve.from(
        stats: stats(
          window: {
            for (var d = 0; d <= 4; d++)
              d: ((400 * PlayerDistanceCurve.population[d] * 0.7).round(), 400),
          },
        ),
        date: date,
      );
      expect(weak.skillOffset, lessThan(0));
      expect(weak.rateAt(11), lessThan(PlayerDistanceCurve.population[11]));
    });

    test('reports no history when there is genuinely none', () {
      expect(
        PlayerDistanceCurve.from(stats: null, date: date).hasHistory,
        isFalse,
      );
      expect(
        PlayerDistanceCurve.from(stats: stats(), date: date).hasHistory,
        isFalse,
      );
    });

    test('a rate is always finite and inside (0, 1)', () {
      for (final scale in [0.1, 1.0, 5.0]) {
        final curve = PlayerDistanceCurve.from(
          stats: stats(
            window: {
              for (var d = 0; d < 12; d++)
                d: (
                  (400 *
                          (PlayerDistanceCurve.population[d] * scale).clamp(
                            0.0,
                            1.0,
                          ))
                      .round(),
                  400,
                ),
            },
          ),
          date: date,
        );
        for (var d = 0; d < 12; d++) {
          final rate = curve.rateAt(d);
          expect(rate, greaterThan(0));
          expect(rate, lessThan(1));
        }
      }
    });
  });
}
