import 'package:cloud_functions/cloud_functions.dart';
import 'package:dgputt/models/match_rating_audit.dart';
import 'package:dgputt/services/compete/rating/player_rating_engine.dart';
import 'package:dgputt/services/compete/rating/player_rating_store.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/foundation.dart';

/// Rates two-player matches (cornhole, sevens, JYLY).
///
/// The rating is computed and written by the applyMatchRating Cloud Function
/// (functions/helpers/rating). It reads the players, the outcome and the putt
/// count from the stored match in `_competeMatches/matches/{matchId}`, so
/// [outcomeForA] and [putts] are only used here to skip matches that cannot
/// be rated. The function uses the same claim and player locks the app used,
/// so older app versions rating the same match cannot rate it twice.
class PlayerRatingService {
  const PlayerRatingService._();

  static Future<MatchRatingAudit?> applyRatingUpdate({
    required DatabaseReference db,
    required String matchId,
    required String playerAId,
    required String playerBId,
    required MatchOutcome outcomeForA,
    required int putts,
    required double avgDistanceMeters,
  }) async {
    if (matchId.trim().isEmpty) {
      throw ArgumentError.value(matchId, 'matchId', 'must not be empty');
    }
    if (!PlayerRatingStore.isRealPlayer(playerAId) ||
        !PlayerRatingStore.isRealPlayer(playerBId)) {
      return null;
    }

    try {
      final HttpsCallableResult<dynamic> result = await FirebaseFunctions
          .instance
          .httpsCallable('applyMatchRating')
          .call(<String, Object>{
            'matchId': matchId,
            'playerAId': playerAId,
            'playerBId': playerBId,
            'avgDistanceMeters': avgDistanceMeters,
          });
      final Object? data = result.data;
      final Object? audit = data is Map ? data['audit'] : null;
      if (audit is! Map) return null;
      return MatchRatingAudit.fromJson(Map<dynamic, dynamic>.from(audit));
    } on FirebaseFunctionsException catch (e) {
      debugPrint(
        'applyMatchRating failed for $matchId: ${e.code} ${e.message}',
      );
      return null;
    }
  }
}
