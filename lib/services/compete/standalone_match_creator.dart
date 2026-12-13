import 'dart:math' as math;

import 'package:dgputt/services/compete/compete_match_service.dart';
import 'package:dgputt/services/compete/match_distances.dart';
import 'package:firebase_database/firebase_database.dart';

/// Creates a started standalone match between two players without going
/// through a challenge.
///
/// The challenge flow builds the same match server-side when the opponent
/// accepts (`transitionMatchChallenge`), so the payloads here mirror that
/// function field for field - a match started this way has to be
/// indistinguishable from an accepted one to every screen that reads it.
/// Used when both players are together and a challenge round-trip would only
/// be in the way, e.g. starting again against the opponent you just played.
class StandaloneMatchCreator {
  const StandaloneMatchCreator._();

  static Future<String> createActiveMatch({
    required DatabaseReference db,
    required String type,
    required String challengerUid,
    required String challengerName,
    required String opponentUid,
    required String opponentName,
    required bool isHandicap,
    required bool isRated,
    int? distanceIndex,
    int? player1DistanceIndex,
    int? player2DistanceIndex,
    int pointsToWin = 11,
    int losingScore = 7,
    String? starterUid,
  }) async {
    final DatabaseReference matchRef = CompeteMatchService.matchesRef(
      db,
    ).push();
    final String matchId =
        matchRef.key ?? DateTime.now().millisecondsSinceEpoch.toString();
    final String starter =
        starterUid ?? (math.Random().nextBool() ? challengerUid : opponentUid);
    final bool rated = isHandicap ? false : isRated;
    final String matchType = _matchType(type: type, isHandicap: isHandicap);

    final int sharedIndex =
        distanceIndex ?? player1DistanceIndex ?? MatchDistances.defaultIndex;
    final int player1Index = player1DistanceIndex ?? sharedIndex;
    final int player2Index = player2DistanceIndex ?? sharedIndex;

    final Map<String, Object?> payload;
    switch (matchType) {
      case 'cornhole':
        payload = <String, Object?>{
          'id': matchId,
          'type': 'cornhole',
          'context': 'standalone',
          'createdBy': challengerUid,
          'createdAt': ServerValue.timestamp,
          'updatedAt': ServerValue.timestamp,
          'status': 'active',
          'rated': rated,
          if (isHandicap) 'handicap': true,
          'starterUid': starter,
          'distanceIndex': player1Index,
          'player1DistanceIndex': player1Index,
          'player2DistanceIndex': player2Index,
          'pointsToWin': pointsToWin,
          'started': true,
          'finished': false,
          'player1': <String, Object?>{
            'uid': challengerUid,
            'displayName': challengerName,
            'sequences': <dynamic>[],
            'score': 0,
            'winner': false,
          },
          'player2': <String, Object?>{
            'uid': opponentUid,
            'displayName': opponentName,
            'sequences': <dynamic>[],
            'score': 0,
            'winner': false,
          },
        };
      case 'sevens':
        payload = <String, Object?>{
          'id': matchId,
          'type': 'sevens',
          'context': 'standalone',
          'createdBy': challengerUid,
          'createdAt': ServerValue.timestamp,
          'updatedAt': ServerValue.timestamp,
          'status': 'active',
          'rated': rated,
          if (isHandicap) 'handicap': true,
          'losingScore': losingScore,
          'distanceIndex': player1Index,
          'player1DistanceIndex': player1Index,
          'player2DistanceIndex': player2Index,
          'starterUid': starter,
          'currentTurn': starter,
          'board': 0,
          'started': true,
          'finished': false,
          'player1': <String, Object?>{
            'uid': challengerUid,
            'displayName': challengerName,
            'score': 0,
          },
          'player2': <String, Object?>{
            'uid': opponentUid,
            'displayName': opponentName,
            'score': 0,
          },
          'putts': <dynamic>[],
        };
      default:
        final bool isLong = !isHandicap && type == 'jylylong';
        final int player1Max = player1Index.clamp(5, 11);
        final int player2Max = player2Index.clamp(5, 11);
        final int player1Start = isHandicap
            ? player1Max
            : MatchDistances.jylyStartIndex;
        final int player2Start = isHandicap
            ? player2Max
            : MatchDistances.jylyStartIndex;
        final double player1Meters = _jylyDistanceMeters(
          player1Start,
          isLong: isLong,
          isHandicap: isHandicap,
        );
        final double player2Meters = _jylyDistanceMeters(
          player2Start,
          isLong: isLong,
          isHandicap: isHandicap,
        );
        payload = <String, Object?>{
          'id': matchId,
          'type': matchType,
          'context': 'standalone',
          'createdBy': challengerUid,
          'createdAt': ServerValue.timestamp,
          'updatedAt': ServerValue.timestamp,
          'status': 'active',
          'rated': rated,
          if (isHandicap) 'handicap': true,
          'starterUid': starter,
          'gameMode': isHandicap ? 'handicap' : (isLong ? 'long' : 'normal'),
          'distanceIndex': player1Start,
          if (isHandicap) ...<String, Object?>{
            'player1DistanceIndex': player1Max,
            'player2DistanceIndex': player2Max,
          },
          'distanceMeters': (player1Meters + player2Meters) / 2,
          'started': true,
          'finished': false,
          'totalRounds': 20,
          'roundIndex': 0,
          'player1': <String, Object?>{
            'uid': challengerUid,
            'displayName': challengerName,
            'score': 0,
            'distanceIndex': player1Start,
            if (isHandicap) 'maxDistanceIndex': player1Max,
            'distanceMeters': player1Meters,
          },
          'player2': <String, Object?>{
            'uid': opponentUid,
            'displayName': opponentName,
            'score': 0,
            'distanceIndex': player2Start,
            if (isHandicap) 'maxDistanceIndex': player2Max,
            'distanceMeters': player2Meters,
          },
          'history': <dynamic>[],
          'draftRound': null,
        };
    }

    final Map<String, dynamic> updates = <String, dynamic>{
      '_competeMatches/matches/$matchId': payload,
      ...CompeteMatchService.buildUpsertMatchesDataUpdates(
        matchId: matchId,
        challengeId: '',
        type: matchType,
        status: 'active',
        challengerUid: challengerUid,
        challengerName: challengerName,
        opponentUid: opponentUid,
        opponentName: opponentName,
        started: true,
        finished: false,
        player1Score: 0,
        player2Score: 0,
        distanceIndex: payload['distanceIndex'] as int?,
        player1DistanceIndex: player1Index,
        player2DistanceIndex: player2Index,
        rated: rated,
        handicap: isHandicap ? true : null,
      ),
    };
    await db.update(updates);
    return matchId;
  }

  /// Handicap jyly is stored as plain `jyly` with a handicap game mode, the
  /// same normalisation the accept path does.
  static String _matchType({required String type, required bool isHandicap}) {
    if (type == 'jylylong' && isHandicap) return 'jyly';
    return type;
  }

  static double _jylyDistanceMeters(
    int index, {
    required bool isLong,
    required bool isHandicap,
  }) {
    if (isHandicap) return (index.clamp(0, 11) + 4).toDouble();
    return ((isLong ? 10 : 5) + index.clamp(0, 5)).toDouble();
  }
}
