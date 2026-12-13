import 'package:dgputt/services/compete/rating/field_rating_engine.dart';
import 'package:dgputt/services/compete/rating/player_rating_config.dart';
import 'package:dgputt/services/compete/rating/player_rating_engine.dart';
import 'package:flutter_test/flutter_test.dart';

FieldRatingEntrant entrant(
  String uid, {
  int rating = 1500,
  int played = 30,
  required int score,
}) {
  return FieldRatingEntrant(
    uid: uid,
    rating: rating,
    ratedMatchesPlayed: played,
    score: score,
  );
}

/// Equal, established field where [size] players finish 1st..last.
List<FieldRatingEntrant> ladder(int size) {
  return <FieldRatingEntrant>[
    for (int i = 0; i < size; i++) entrant('p$i', score: size - i),
  ];
}

void main() {
  group('reduces to the two-player engine', () {
    void expectMatchesPairEngine({
      required int scoreA,
      required int scoreB,
      required MatchOutcome outcomeForA,
      int ratingA = 1500,
      int ratingB = 1500,
      int playedA = 30,
      int playedB = 30,
    }) {
      const int putts = 20;
      const double distance = 8.0;

      final pair = PlayerRatingEngine.computeRatingUpdate(
        ratingA: ratingA,
        ratingB: ratingB,
        ratedMatchesPlayedA: playedA,
        ratedMatchesPlayedB: playedB,
        outcomeForA: outcomeForA,
        putts: putts,
        avgDistanceMeters: distance,
      );
      final field = FieldRatingEngine.computeFieldRatingUpdate(
        entrants: <FieldRatingEntrant>[
          entrant('a', rating: ratingA, played: playedA, score: scoreA),
          entrant('b', rating: ratingB, played: playedB, score: scoreB),
        ],
        putts: putts,
        avgDistanceMeters: distance,
      );

      final a = field.forUid('a')!;
      final b = field.forUid('b')!;
      expect(field.effectiveK, closeTo(pair.effectiveK, 1e-12));
      expect(field.puttFactor, closeTo(pair.puttFactor, 1e-12));
      expect(field.distanceFactor, closeTo(pair.distanceFactor, 1e-12));
      expect(a.expected, closeTo(pair.expectedA, 1e-12));
      expect(b.expected, closeTo(pair.expectedB, 1e-12));
      expect(a.actual, closeTo(pair.actualA, 1e-12));
      expect(b.actual, closeTo(pair.actualB, 1e-12));
      expect(a.confidence, closeTo(pair.confidenceA, 1e-12));
      expect(b.confidence, closeTo(pair.confidenceB, 1e-12));
      expect(a.rawDelta, closeTo(pair.rawDeltaA, 1e-12));
      expect(b.rawDelta, closeTo(pair.rawDeltaB, 1e-12));
      expect(a.roundedDelta, pair.roundedDeltaA);
      expect(b.roundedDelta, pair.roundedDeltaB);
      expect(a.ratingNew, pair.newRatingA);
      expect(b.ratingNew, pair.newRatingB);
    }

    test('win matches computeRatingUpdate', () {
      expectMatchesPairEngine(
        scoreA: 20,
        scoreB: 14,
        outcomeForA: MatchOutcome.win,
      );
    });

    test('loss matches computeRatingUpdate', () {
      expectMatchesPairEngine(
        scoreA: 11,
        scoreB: 18,
        outcomeForA: MatchOutcome.loss,
      );
    });

    test('draw matches computeRatingUpdate', () {
      expectMatchesPairEngine(
        scoreA: 15,
        scoreB: 15,
        outcomeForA: MatchOutcome.draw,
      );
    });

    test('provisional vs established matches computeRatingUpdate', () {
      expectMatchesPairEngine(
        scoreA: 21,
        scoreB: 12,
        outcomeForA: MatchOutcome.win,
        ratingA: 1420,
        ratingB: 1655,
        playedA: 2,
        playedB: 40,
      );
    });
  });

  group('field size invariance', () {
    test('winner and last move the same in a 5 and a 100 player field', () {
      final small = FieldRatingEngine.computeFieldRatingUpdate(
        entrants: ladder(5),
        putts: 36,
        avgDistanceMeters: PlayerRatingConfig.ratingDistanceMetersStormputt,
      );
      final large = FieldRatingEngine.computeFieldRatingUpdate(
        entrants: ladder(100),
        putts: 36,
        avgDistanceMeters: PlayerRatingConfig.ratingDistanceMetersStormputt,
      );

      expect(
        small.players.first.rawDelta,
        closeTo(large.players.first.rawDelta, 1e-9),
      );
      expect(
        small.players.last.rawDelta,
        closeTo(large.players.last.rawDelta, 1e-9),
      );
      expect(
        small.players.first.roundedDelta,
        large.players.first.roundedDelta,
      );
      expect(small.players.last.roundedDelta, large.players.last.roundedDelta);
      expect(small.effectiveK, closeTo(large.effectiveK, 1e-12));
    });

    test('mid-field finishers move by about nothing at any field size', () {
      for (final int size in <int>[5, 100]) {
        final result = FieldRatingEngine.computeFieldRatingUpdate(
          entrants: ladder(size),
          putts: 36,
          avgDistanceMeters: PlayerRatingConfig.ratingDistanceMetersStormputt,
        );
        final median = result.players[size ~/ 2];
        expect(median.rawDelta.abs(), lessThan(1.0));
      }
    });

    test('a delta never exceeds the effective K', () {
      for (final int size in <int>[2, 5, 37, 100]) {
        final result = FieldRatingEngine.computeFieldRatingUpdate(
          entrants: ladder(size),
          putts: 36,
          avgDistanceMeters: PlayerRatingConfig.ratingDistanceMetersStormputt,
        );
        for (final p in result.players) {
          expect(p.rawDelta.abs(), lessThanOrEqualTo(result.effectiveK + 1e-9));
        }
      }
    });
  });

  group('places and ties', () {
    test('ties share a place and score half a point per pair', () {
      final result = FieldRatingEngine.computeFieldRatingUpdate(
        entrants: <FieldRatingEntrant>[
          entrant('a', score: 30),
          entrant('b', score: 24),
          entrant('c', score: 24),
          entrant('d', score: 10),
        ],
        putts: 36,
        avgDistanceMeters: 7.5,
      );

      expect(result.forUid('a')!.place, 1);
      expect(result.forUid('b')!.place, 2);
      expect(result.forUid('c')!.place, 2);
      expect(result.forUid('d')!.place, 4);

      // b beats d, loses to a, ties c: (0 + 0.5 + 1) / 3.
      expect(result.forUid('b')!.actual, closeTo(0.5, 1e-12));
      expect(result.forUid('b')!.rawDelta, closeTo(0.0, 1e-9));
      expect(
        result.forUid('b')!.rawDelta,
        closeTo(result.forUid('c')!.rawDelta, 1e-12),
      );
    });

    test('an all-tied field moves nobody', () {
      final result = FieldRatingEngine.computeFieldRatingUpdate(
        entrants: <FieldRatingEntrant>[
          entrant('a', score: 18),
          entrant('b', score: 18),
          entrant('c', score: 18),
        ],
        putts: 36,
        avgDistanceMeters: 7.5,
      );
      for (final p in result.players) {
        expect(p.place, 1);
        expect(p.rawDelta, closeTo(0.0, 1e-9));
      }
    });
  });

  test('established field is zero sum', () {
    final result = FieldRatingEngine.computeFieldRatingUpdate(
      entrants: <FieldRatingEntrant>[
        entrant('a', rating: 1700, score: 30),
        entrant('b', rating: 1500, score: 25),
        entrant('c', rating: 1350, score: 25),
        entrant('d', rating: 1610, score: 12),
      ],
      putts: 36,
      avgDistanceMeters: 7.5,
    );
    final double sum = result.players.fold<double>(
      0.0,
      (acc, p) => acc + p.rawDelta,
    );
    expect(sum, closeTo(0.0, 1e-9));
    for (final p in result.players) {
      expect(p.confidence, 1.0);
    }
  });

  group('strength of field', () {
    test('a strong player gains less for winning and loses more for last', () {
      final List<FieldRatingEntrant> weakField = <FieldRatingEntrant>[
        for (int i = 0; i < 5; i++) entrant('w$i', rating: 1500, score: 20 - i),
      ];

      FieldRatingResult withChallenger(int rating, int score) {
        return FieldRatingEngine.computeFieldRatingUpdate(
          entrants: <FieldRatingEntrant>[
            entrant('x', rating: rating, score: score),
            ...weakField,
          ],
          putts: 36,
          avgDistanceMeters: 7.5,
        );
      }

      final strongWins = withChallenger(1700, 30).forUid('x')!;
      final equalWins = withChallenger(1500, 30).forUid('x')!;
      expect(strongWins.place, 1);
      expect(equalWins.place, 1);
      expect(strongWins.rawDelta, lessThan(equalWins.rawDelta));
      expect(strongWins.rawDelta, greaterThan(0));

      final strongLast = withChallenger(1700, 1).forUid('x')!;
      final equalLast = withChallenger(1500, 1).forUid('x')!;
      expect(strongLast.rawDelta, lessThan(equalLast.rawDelta));
      expect(strongLast.rawDelta, lessThan(0));
    });
  });

  group('provisional confidence', () {
    test('a newcomer takes full K while the field is damped against them', () {
      final result = FieldRatingEngine.computeFieldRatingUpdate(
        entrants: <FieldRatingEntrant>[
          entrant('new', played: 0, score: 30),
          entrant('a', played: 40, score: 20),
          entrant('b', played: 40, score: 10),
        ],
        putts: 36,
        avgDistanceMeters: 7.5,
      );

      final newcomer = result.forUid('new')!;
      expect(newcomer.confidence, PlayerRatingConfig.provisionalImpactFloor);
      // Ratio conf_other / conf_self clamps to 1, so the newcomer takes the
      // full swing: winning every pair against equals is K / 2.
      expect(newcomer.rawDelta, closeTo(result.effectiveK * 0.5, 1e-9));

      // The established players only feel a tenth of the newcomer pair.
      final a = result.forUid('a')!;
      final withoutNewcomer = FieldRatingEngine.computeFieldRatingUpdate(
        entrants: <FieldRatingEntrant>[
          entrant('a', played: 40, score: 20),
          entrant('b', played: 40, score: 10),
        ],
        putts: 36,
        avgDistanceMeters: 7.5,
      );
      expect(
        a.rawDelta.abs(),
        lessThan(withoutNewcomer.forUid('a')!.rawDelta.abs()),
      );
    });
  });

  group('validation', () {
    test('fewer than two entrants throws', () {
      expect(
        () => FieldRatingEngine.computeFieldRatingUpdate(
          entrants: <FieldRatingEntrant>[entrant('a', score: 10)],
          putts: 36,
          avgDistanceMeters: 7.5,
        ),
        throwsArgumentError,
      );
    });

    test('duplicate uids throw', () {
      expect(
        () => FieldRatingEngine.computeFieldRatingUpdate(
          entrants: <FieldRatingEntrant>[
            entrant('a', score: 10),
            entrant('a', score: 12),
          ],
          putts: 36,
          avgDistanceMeters: 7.5,
        ),
        throwsArgumentError,
      );
    });

    test('an empty uid throws', () {
      expect(
        () => FieldRatingEngine.computeFieldRatingUpdate(
          entrants: <FieldRatingEntrant>[
            entrant('', score: 10),
            entrant('b', score: 12),
          ],
          putts: 36,
          avgDistanceMeters: 7.5,
        ),
        throwsArgumentError,
      );
    });
  });

  group('calibration lock', () {
    test('Stormputt 36 at 7.5 m moves the winner +9 and last -9', () {
      final result = FieldRatingEngine.computeFieldRatingUpdate(
        entrants: ladder(8),
        putts: 36,
        avgDistanceMeters: PlayerRatingConfig.ratingDistanceMetersStormputt,
      );
      expect(result.effectiveK, closeTo(18.97, 0.01));
      expect(result.players.first.roundedDelta, inInclusiveRange(9, 10));
      expect(result.players.last.roundedDelta, inInclusiveRange(-10, -9));
    });

    test('Stormputt 18 at 7.5 m moves the winner +7', () {
      final result = FieldRatingEngine.computeFieldRatingUpdate(
        entrants: ladder(8),
        putts: 18,
        avgDistanceMeters: PlayerRatingConfig.ratingDistanceMetersStormputt,
      );
      expect(result.effectiveK, closeTo(13.42, 0.01));
      expect(result.players.first.roundedDelta, 7);
      expect(result.players.last.roundedDelta, -7);
    });

    test('Stations 30 putts at 8.0 m moves the winner +9', () {
      final result = FieldRatingEngine.computeFieldRatingUpdate(
        entrants: ladder(8),
        putts: 30,
        avgDistanceMeters: 8.0,
      );
      expect(result.effectiveK, closeTo(17.32, 0.01));
      expect(result.players.first.roundedDelta, 9);
      expect(result.players.last.roundedDelta, -9);
    });
  });
}
