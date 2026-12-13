import 'package:dgputt/services/compete/rating/player_rating_config.dart';
import 'package:dgputt/services/compete/rating/player_rating_engine.dart';

/// One player entering a rated field round.
class FieldRatingEntrant {
  const FieldRatingEntrant({
    required this.uid,
    required this.rating,
    required this.ratedMatchesPlayed,
    required this.score,
  });

  final String uid;
  final int rating;
  final int ratedMatchesPlayed;

  /// Hits for the round (already weighted for Stations).
  final int score;
}

/// Per-player outcome of a field rating computation.
class FieldRatingPlayerResult {
  const FieldRatingPlayerResult({
    required this.uid,
    required this.place,
    required this.score,
    required this.ratingOld,
    required this.ratingNew,
    required this.expected,
    required this.actual,
    required this.confidence,
    required this.rawDelta,
    required this.roundedDelta,
  });

  final String uid;

  /// Competition ranking (1, 2, 2, 4) on [score] descending.
  final int place;
  final int score;
  final int ratingOld;
  final int ratingNew;

  /// Mean expected pairwise score against the rest of the field.
  final double expected;

  /// Mean actual pairwise score against the rest of the field.
  final double actual;
  final double confidence;
  final double rawDelta;
  final int roundedDelta;
}

/// Result of rating one round of one field event.
class FieldRatingResult {
  const FieldRatingResult({
    required this.fieldSize,
    required this.putts,
    required this.avgDistanceMeters,
    required this.puttFactor,
    required this.distanceFactor,
    required this.effectiveK,
    required this.players,
  });

  final int fieldSize;
  final int putts;
  final double avgDistanceMeters;
  final double puttFactor;
  final double distanceFactor;
  final double effectiveK;

  /// Ordered by [FieldRatingPlayerResult.place], then uid.
  final List<FieldRatingPlayerResult> players;

  FieldRatingPlayerResult? forUid(String uid) {
    for (final FieldRatingPlayerResult p in players) {
      if (p.uid == uid) return p;
    }
    return null;
  }
}

/// Normalised pairwise Elo for field events (Stormputt, Stations).
///
/// Every entrant is treated as having played one Elo game against every other
/// entrant, and the sum is divided by the number of opponents. Because the
/// average pairwise score and expectation both live in [0, 1] whatever the
/// field size is, `|delta| <= effectiveK` always: winning a 5-player event and
/// a 100-player event are worth the same.
///
/// At two entrants this reduces exactly to
/// [PlayerRatingEngine.computeRatingUpdate].
class FieldRatingEngine {
  const FieldRatingEngine._();

  static FieldRatingResult computeFieldRatingUpdate({
    required List<FieldRatingEntrant> entrants,
    required int putts,
    required double avgDistanceMeters,
  }) {
    if (entrants.length < PlayerRatingConfig.fieldMinEntrants) {
      throw ArgumentError.value(
        entrants.length,
        'entrants',
        'must be >= ${PlayerRatingConfig.fieldMinEntrants}',
      );
    }
    final Set<String> seen = <String>{};
    for (final FieldRatingEntrant e in entrants) {
      if (e.uid.trim().isEmpty) {
        throw ArgumentError.value(e.uid, 'uid', 'must not be empty');
      }
      if (!seen.add(e.uid)) {
        throw ArgumentError.value(e.uid, 'uid', 'duplicate entrant');
      }
      if (e.ratedMatchesPlayed < 0) {
        throw ArgumentError.value(
          e.ratedMatchesPlayed,
          'ratedMatchesPlayed',
          'must be >= 0',
        );
      }
    }

    final double puttFactor = PlayerRatingEngine.computePuttFactor(putts);
    final double distanceFactor = PlayerRatingEngine.computeDistanceFactor(
      avgDistanceMeters,
    );
    final double effectiveK =
        PlayerRatingConfig.kBase * puttFactor * distanceFactor;

    final int n = entrants.length;
    final List<double> confidences = <double>[
      for (final FieldRatingEntrant e in entrants)
        PlayerRatingEngine.computePlayerConfidence(e.ratedMatchesPlayed),
    ];
    final List<int> places = _competitionPlaces(entrants);
    final double opponents = (n - 1).toDouble();

    final List<FieldRatingPlayerResult> results = <FieldRatingPlayerResult>[];
    for (int i = 0; i < n; i++) {
      final FieldRatingEntrant self = entrants[i];
      double weightedSum = 0.0;
      double expectedSum = 0.0;
      double actualSum = 0.0;

      for (int j = 0; j < n; j++) {
        if (i == j) continue;
        final FieldRatingEntrant other = entrants[j];
        final double expected = PlayerRatingEngine.computeExpectedScore(
          self.rating,
          other.rating,
        );
        final double actual = self.score == other.score
            ? 0.5
            : (self.score > other.score ? 1.0 : 0.0);
        final double ratio = (confidences[j] / confidences[i]).clamp(0.0, 1.0);
        weightedSum += ratio * (actual - expected);
        expectedSum += expected;
        actualSum += actual;
      }

      final double rawDelta = effectiveK / opponents * weightedSum;
      final int roundedDelta = rawDelta.round();
      results.add(
        FieldRatingPlayerResult(
          uid: self.uid,
          place: places[i],
          score: self.score,
          ratingOld: self.rating,
          ratingNew: self.rating + roundedDelta,
          expected: expectedSum / opponents,
          actual: actualSum / opponents,
          confidence: confidences[i],
          rawDelta: rawDelta,
          roundedDelta: roundedDelta,
        ),
      );
    }

    results.sort((a, b) {
      final int byPlace = a.place.compareTo(b.place);
      return byPlace != 0 ? byPlace : a.uid.compareTo(b.uid);
    });

    return FieldRatingResult(
      fieldSize: n,
      putts: putts,
      avgDistanceMeters: avgDistanceMeters,
      puttFactor: puttFactor,
      distanceFactor: distanceFactor,
      effectiveK: effectiveK,
      players: List<FieldRatingPlayerResult>.unmodifiable(results),
    );
  }

  /// Competition ranking (1, 2, 2, 4) on score descending, in entrant order.
  static List<int> _competitionPlaces(List<FieldRatingEntrant> entrants) {
    final List<MapEntry<int, int>> scores = <MapEntry<int, int>>[
      for (int i = 0; i < entrants.length; i++)
        MapEntry<int, int>(i, entrants[i].score),
    ]..sort((a, b) => b.value.compareTo(a.value));

    final List<int> places = List<int>.filled(entrants.length, 0);
    for (int i = 0; i < scores.length; i++) {
      places[scores[i].key] = (i > 0 && scores[i].value == scores[i - 1].value)
          ? places[scores[i - 1].key]
          : i + 1;
    }
    return places;
  }
}
