import 'dart:convert';
import 'dart:io';

import 'package:dgputt/services/compete/rating/field_rating_engine.dart';
import 'package:dgputt/services/compete/rating/field_rating_service.dart';
import 'package:dgputt/services/compete/rating/player_rating_engine.dart';
import 'package:flutter_test/flutter_test.dart';

/// Ratings are computed by Cloud Functions (functions/helpers/rating) and,
/// in older app versions, by the app. Both must give the same numbers.
///
/// test/fixtures/rating_vectors.json holds inputs and the JS results; it is
/// written by `node functions/helpers/rating/generateVectors.js`.
void main() {
  final Map<String, dynamic> vectors =
      jsonDecode(File('test/fixtures/rating_vectors.json').readAsStringSync())
          as Map<String, dynamic>;

  MatchOutcome outcome(String value) =>
      MatchOutcome.values.firstWhere((o) => o.name == value);

  test('two-player ratings match the Cloud Function', () {
    for (final dynamic raw in vectors['matches'] as List<dynamic>) {
      final Map<String, dynamic> input = raw['input'] as Map<String, dynamic>;
      final Map<String, dynamic> expected =
          raw['expected'] as Map<String, dynamic>;
      final RatingUpdateResult r = PlayerRatingEngine.computeRatingUpdate(
        ratingA: input['ratingA'] as int,
        ratingB: input['ratingB'] as int,
        ratedMatchesPlayedA: input['ratedMatchesPlayedA'] as int,
        ratedMatchesPlayedB: input['ratedMatchesPlayedB'] as int,
        outcomeForA: outcome(input['outcomeForA'] as String),
        putts: input['putts'] as int,
        avgDistanceMeters: (input['avgDistanceMeters'] as num).toDouble(),
      );
      final String why = 'input $input';
      expect(r.roundedDeltaA, expected['roundedDeltaA'], reason: why);
      expect(r.roundedDeltaB, expected['roundedDeltaB'], reason: why);
      expect(r.newRatingA, expected['newRatingA'], reason: why);
      expect(r.newRatingB, expected['newRatingB'], reason: why);
      expect(r.rawDeltaA, closeTo(expected['rawDeltaA'] as num, 1e-9));
      expect(r.rawDeltaB, closeTo(expected['rawDeltaB'] as num, 1e-9));
      expect(r.effectiveK, closeTo(expected['effectiveK'] as num, 1e-9));
    }
  });

  test('field ratings and results hashes match the Cloud Function', () {
    for (final dynamic raw in vectors['fields'] as List<dynamic>) {
      final Map<String, dynamic> input = raw['input'] as Map<String, dynamic>;
      final Map<String, dynamic> expected =
          raw['expected'] as Map<String, dynamic>;
      final List<dynamic> entrants = input['entrants'] as List<dynamic>;
      final int putts = input['putts'] as int;
      final double distance = (input['avgDistanceMeters'] as num).toDouble();

      final FieldRatingResult r = FieldRatingEngine.computeFieldRatingUpdate(
        entrants: <FieldRatingEntrant>[
          for (final dynamic e in entrants)
            FieldRatingEntrant(
              uid: e['uid'] as String,
              rating: e['rating'] as int,
              ratedMatchesPlayed: e['ratedMatchesPlayed'] as int,
              score: e['score'] as int,
            ),
        ],
        putts: putts,
        avgDistanceMeters: distance,
      );
      final List<dynamic> players = expected['players'] as List<dynamic>;
      expect(r.players.length, players.length);
      for (int i = 0; i < players.length; i++) {
        final Map<String, dynamic> p = players[i] as Map<String, dynamic>;
        final FieldRatingPlayerResult got = r.players[i];
        final String why = 'field $i in ${jsonEncode(input)}';
        expect(got.uid, p['uid'], reason: why);
        expect(got.place, p['place'], reason: why);
        expect(got.roundedDelta, p['roundedDelta'], reason: why);
        expect(got.ratingNew, p['ratingNew'], reason: why);
        expect(got.rawDelta, closeTo(p['rawDelta'] as num, 1e-9));
      }

      final String hash = FieldRatingService.resultsHash(
        entrants: <FieldRatingEntry>[
          for (final dynamic e in entrants)
            FieldRatingEntry(uid: e['uid'] as String, score: e['score'] as int),
        ],
        putts: putts,
        avgDistanceMeters: distance,
        format: input['format'] as String,
      );
      expect(hash, expected['resultsHash']);
    }
  });
}
