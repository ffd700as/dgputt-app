import 'package:dgputt/services/compete/rating/player_rating_config.dart';
import 'package:dgputt/services/compete/rating/player_rating_engine.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('PlayerRatingEngine helpers', () {
    test('computePlayerConfidence follows provisional curve', () {
      expect(PlayerRatingEngine.computePlayerConfidence(0), 0.1);
      expect(
        PlayerRatingEngine.computePlayerConfidence(3),
        closeTo(0.2, 0.0001),
      );
      expect(
        PlayerRatingEngine.computePlayerConfidence(6),
        closeTo(0.4, 0.0001),
      );
      expect(PlayerRatingEngine.computePlayerConfidence(15), 1.0);
      expect(PlayerRatingEngine.computePlayerConfidence(30), 1.0);
      expect(PlayerRatingEngine.computePlayerConfidence(80), 1.0);
    });

    test('computePuttFactor clamps correctly', () {
      expect(PlayerRatingEngine.computePuttFactor(1), 0.5);
      expect(PlayerRatingEngine.computePuttFactor(10), 0.5);
      expect(PlayerRatingEngine.computePuttFactor(40), closeTo(1.0, 0.0001));
      expect(PlayerRatingEngine.computePuttFactor(200), 1.5);
    });

    test('computeDistanceFactor uses the right buckets', () {
      expect(PlayerRatingEngine.computeDistanceFactor(6.0), 0.8);
      expect(PlayerRatingEngine.computeDistanceFactor(8.0), 1.0);
      expect(PlayerRatingEngine.computeDistanceFactor(10.0), 1.2);
      expect(PlayerRatingEngine.computeDistanceFactor(10.1), 1.4);
    });
  });

  group('PlayerRatingEngine.computeRatingUpdate', () {
    test('equal established players behaves like normal Elo', () {
      final result = PlayerRatingEngine.computeRatingUpdate(
        ratingA: 1500,
        ratingB: 1500,
        ratedMatchesPlayedA: 30,
        ratedMatchesPlayedB: 30,
        outcomeForA: MatchOutcome.win,
        putts: 40,
        avgDistanceMeters: 7.0,
      );

      expect(result.effectiveK, 20);
      expect(result.roundedDeltaA, 10);
      expect(result.roundedDeltaB, -10);
      expect(result.newRatingA, 1510);
      expect(result.newRatingB, 1490);
    });

    test(
      'new player beating established player gains a lot, opponent loses little',
      () {
        final result = PlayerRatingEngine.computeRatingUpdate(
          ratingA: 1500,
          ratingB: 1700,
          ratedMatchesPlayedA: 6,
          ratedMatchesPlayedB: 80,
          outcomeForA: MatchOutcome.win,
          putts: 40,
          avgDistanceMeters: 7.0,
        );

        expect(result.confidenceA, closeTo(0.4, 0.0001));
        expect(result.confidenceB, 1.0);
        expect(result.roundedDeltaA, 15);
        expect(result.roundedDeltaB, -6);
        expect(result.newRatingA, 1515);
        expect(result.newRatingB, 1694);
      },
    );

    test(
      'established player beating new player gains little, opponent loses more',
      () {
        final result = PlayerRatingEngine.computeRatingUpdate(
          ratingA: 1700,
          ratingB: 1500,
          ratedMatchesPlayedA: 80,
          ratedMatchesPlayedB: 6,
          outcomeForA: MatchOutcome.win,
          putts: 40,
          avgDistanceMeters: 7.0,
        );

        expect(result.roundedDeltaA, 2);
        expect(result.roundedDeltaB, -5);
        expect(result.newRatingA, 1702);
        expect(result.newRatingB, 1495);
      },
    );

    test('low-impact opponent produces smaller opponent rating change', () {
      final result = PlayerRatingEngine.computeRatingUpdate(
        ratingA: 1500,
        ratingB: 1700,
        ratedMatchesPlayedA: 3,
        ratedMatchesPlayedB: 80,
        outcomeForA: MatchOutcome.win,
        putts: 40,
        avgDistanceMeters: 7.0,
      );

      expect(result.confidenceA, closeTo(0.2, 0.0001));
      expect(result.confidenceB, 1.0);
      expect(result.roundedDeltaA, 15);
      expect(result.roundedDeltaB, -3);
    });

    test('short match produces smaller absolute movement than long match', () {
      final shortMatch = PlayerRatingEngine.computeRatingUpdate(
        ratingA: 1500,
        ratingB: 1500,
        ratedMatchesPlayedA: 30,
        ratedMatchesPlayedB: 30,
        outcomeForA: MatchOutcome.win,
        putts: 10,
        avgDistanceMeters: 7.0,
      );
      final longMatch = PlayerRatingEngine.computeRatingUpdate(
        ratingA: 1500,
        ratingB: 1500,
        ratedMatchesPlayedA: 30,
        ratedMatchesPlayedB: 30,
        outcomeForA: MatchOutcome.win,
        putts: 80,
        avgDistanceMeters: 7.0,
      );

      expect(shortMatch.roundedDeltaA, lessThan(longMatch.roundedDeltaA));
      expect(
        shortMatch.roundedDeltaB.abs(),
        lessThan(longMatch.roundedDeltaB.abs()),
      );
    });

    test(
      'long-distance match produces bigger movement than short-distance match',
      () {
        final shortDistance = PlayerRatingEngine.computeRatingUpdate(
          ratingA: 1500,
          ratingB: 1500,
          ratedMatchesPlayedA: 30,
          ratedMatchesPlayedB: 30,
          outcomeForA: MatchOutcome.win,
          putts: 40,
          avgDistanceMeters: 5.0,
        );
        final longDistance = PlayerRatingEngine.computeRatingUpdate(
          ratingA: 1500,
          ratingB: 1500,
          ratedMatchesPlayedA: 30,
          ratedMatchesPlayedB: 30,
          outcomeForA: MatchOutcome.win,
          putts: 40,
          avgDistanceMeters: 11.0,
        );

        expect(shortDistance.roundedDeltaA, 8);
        expect(longDistance.roundedDeltaA, 14);
        expect(shortDistance.roundedDeltaB, -8);
        expect(longDistance.roundedDeltaB, -14);
      },
    );

    test('provisional threshold at 15 matches reaches established state', () {
      final result14 = PlayerRatingEngine.computeRatingUpdate(
        ratingA: 1500,
        ratingB: 1500,
        ratedMatchesPlayedA: 14,
        ratedMatchesPlayedB: 15,
        outcomeForA: MatchOutcome.win,
        putts: 40,
        avgDistanceMeters: 7.0,
      );
      final result15 = PlayerRatingEngine.computeRatingUpdate(
        ratingA: 1500,
        ratingB: 1500,
        ratedMatchesPlayedA: 15,
        ratedMatchesPlayedB: 15,
        outcomeForA: MatchOutcome.win,
        putts: 40,
        avgDistanceMeters: 7.0,
      );

      expect(result14.confidenceA, closeTo(14 / 15, 0.0001));
      expect(result15.confidenceA, 1.0);
      expect(
        result15.roundedDeltaA,
        greaterThanOrEqualTo(result14.roundedDeltaA),
      );
    });

    test('fixed match rating inputs produce intended per-game movement', () {
      RatingUpdateResult updateFor(int putts, double avgDistanceMeters) {
        return PlayerRatingEngine.computeRatingUpdate(
          ratingA: 1500,
          ratingB: 1500,
          ratedMatchesPlayedA: 30,
          ratedMatchesPlayedB: 30,
          outcomeForA: MatchOutcome.win,
          putts: putts,
          avgDistanceMeters: avgDistanceMeters,
        );
      }

      expect(
        updateFor(PlayerRatingConfig.ratingPuttsSevens, 8.0).roundedDeltaA,
        5,
      );
      expect(
        updateFor(PlayerRatingConfig.ratingPuttsCornhole, 8.0).roundedDeltaA,
        7,
      );
      expect(
        updateFor(
          PlayerRatingConfig.ratingPuttsJyly,
          PlayerRatingConfig.ratingDistanceMetersJyly,
        ).roundedDeltaA,
        15,
      );
      expect(
        updateFor(
          PlayerRatingConfig.ratingPuttsJyly,
          PlayerRatingConfig.ratingDistanceMetersJylyLong,
        ).roundedDeltaA,
        21,
      );
    });
  });
}
