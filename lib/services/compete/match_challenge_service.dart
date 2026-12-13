import 'package:cloud_functions/cloud_functions.dart';
import 'package:dgputt/services/compete/compete_match_service.dart';
import 'package:firebase_database/firebase_database.dart';

class PendingChallengeResult {
  const PendingChallengeResult({
    required this.challengeId,
    required this.matchId,
  });

  final String challengeId;
  final String matchId;
}

class MatchChallengeService {
  const MatchChallengeService._();

  static Future<Map<String, dynamic>?> _callChallengeTransition({
    required String action,
    String challengeId = '',
    Map<String, dynamic>? payload,
  }) async {
    try {
      final HttpsCallable callable = FirebaseFunctions.instance.httpsCallable(
        'transitionMatchChallenge',
      );
      final HttpsCallableResult<dynamic> result = await callable
          .call(<String, dynamic>{
            'action': action,
            if (challengeId.trim().isNotEmpty) 'challengeId': challengeId,
            if (payload != null) ...payload,
          });
      final dynamic data = result.data;
      if (data is Map) {
        return Map<String, dynamic>.from(data);
      }
      return null;
    } on FirebaseFunctionsException catch (_) {
      return null;
    } catch (_) {
      return null;
    }
  }

  static Map<String, dynamic> buildRemoveOpenChallengeUpdates({
    required String challengerUid,
    required String opponentUid,
  }) {
    final Map<String, dynamic> updates = <String, dynamic>{};
    if (challengerUid.trim().isNotEmpty) {
      updates['_competeMatches/openChallengeByUser/$challengerUid'] = null;
    }
    if (opponentUid.trim().isNotEmpty) {
      updates['_competeMatches/openChallengeByUser/$opponentUid'] = null;
    }
    return updates;
  }

  static Future<void> _removeMatchAndIndexes({
    required DatabaseReference db,
    required String challengeId,
    required String matchId,
    required String challengerUid,
    required String opponentUid,
  }) async {
    final Map<String, dynamic> updates = <String, dynamic>{
      ...buildRemoveOpenChallengeUpdates(
        challengerUid: challengerUid,
        opponentUid: opponentUid,
      ),
      ...CompeteMatchService.buildRemoveMatchesDataUpdates(
        matchId: matchId,
        challengerUid: challengerUid,
        opponentUid: opponentUid,
      ),
    };
    if (challengeId.trim().isNotEmpty) {
      updates['_matchChallenges/$challengeId'] = null;
    }
    if (matchId.trim().isNotEmpty) {
      updates['_competeMatches/matches/$matchId'] = null;
    }
    if (updates.isEmpty) {
      return;
    }
    await db.update(updates);
  }

  static Future<({String matchId, String challengerUid, String opponentUid})>
  _resolveChallengeParticipants({
    required DatabaseReference db,
    required String challengeId,
    required String fallbackChallengerUid,
    required String fallbackOpponentUid,
  }) async {
    final DataSnapshot challengeSnap = await db
        .child('_matchChallenges/$challengeId')
        .get();
    return (
      matchId: challengeSnap.child('matchId').value?.toString() ?? '',
      challengerUid:
          challengeSnap.child('challengerUid').value?.toString() ??
          fallbackChallengerUid,
      opponentUid:
          challengeSnap.child('opponentUid').value?.toString() ??
          fallbackOpponentUid,
    );
  }

  static Future<PendingChallengeResult> createPendingChallenge({
    required String type,
    required String challengerUid,
    required String challengerName,
    required String opponentUid,
    required String opponentName,
    Map<String, dynamic> extraData = const <String, dynamic>{},
  }) async {
    final Map<String, dynamic>? result = await _callChallengeTransition(
      action: 'create',
      payload: <String, dynamic>{
        'type': type,
        'challengerUid': challengerUid,
        'challengerName': challengerName,
        'opponentUid': opponentUid,
        'opponentName': opponentName,
        'extraData': extraData,
      },
    );
    final String challengeId = (result?['challengeId'] ?? '').toString();
    final String matchId = (result?['matchId'] ?? '').toString();
    if (result == null) {
      throw StateError('Failed to create challenge.');
    }
    if (result['ok'] != true || challengeId.isEmpty || matchId.isEmpty) {
      throw StateError(
        'One of the players already has an unresolved challenge.',
      );
    }

    return PendingChallengeResult(challengeId: challengeId, matchId: matchId);
  }

  static Future<void> cancelMatchOrChallenge({
    required DatabaseReference db,
    required String matchId,
    required String challengeId,
    required String fallbackChallengerUid,
    required String fallbackOpponentUid,
  }) async {
    if (challengeId.trim().isEmpty) {
      await _removeMatchAndIndexes(
        db: db,
        challengeId: '',
        matchId: matchId,
        challengerUid: fallbackChallengerUid,
        opponentUid: fallbackOpponentUid,
      );
      return;
    }

    final challenge = await _resolveChallengeParticipants(
      db: db,
      challengeId: challengeId,
      fallbackChallengerUid: fallbackChallengerUid,
      fallbackOpponentUid: fallbackOpponentUid,
    );
    await _removeMatchAndIndexes(
      db: db,
      challengeId: challengeId,
      matchId: challenge.matchId.isNotEmpty ? challenge.matchId : matchId,
      challengerUid: challenge.challengerUid,
      opponentUid: challenge.opponentUid,
    );
  }

  static Future<void> cancelPendingChallenge({
    required DatabaseReference db,
    required String challengeId,
    required String fallbackChallengerUid,
    required String fallbackOpponentUid,
  }) async {
    final challenge = await _resolveChallengeParticipants(
      db: db,
      challengeId: challengeId,
      fallbackChallengerUid: fallbackChallengerUid,
      fallbackOpponentUid: fallbackOpponentUid,
    );
    await _removeMatchAndIndexes(
      db: db,
      challengeId: challengeId,
      matchId: challenge.matchId,
      challengerUid: challenge.challengerUid,
      opponentUid: challenge.opponentUid,
    );
  }

  static Future<void> removeTerminalChallenge({
    required DatabaseReference db,
    required String challengeId,
    required String fallbackChallengerUid,
    required String fallbackOpponentUid,
  }) async {
    final challenge = await _resolveChallengeParticipants(
      db: db,
      challengeId: challengeId,
      fallbackChallengerUid: fallbackChallengerUid,
      fallbackOpponentUid: fallbackOpponentUid,
    );
    await _removeMatchAndIndexes(
      db: db,
      challengeId: challengeId,
      matchId: challenge.matchId,
      challengerUid: challenge.challengerUid,
      opponentUid: challenge.opponentUid,
    );
  }

  /// Returns the matchId on success, null on failure.
  static Future<String?> acceptChallenge({required String challengeId}) async {
    final Map<String, dynamic>? result = await _callChallengeTransition(
      action: 'accept',
      challengeId: challengeId,
    );
    if (result?['ok'] != true) return null;
    final String matchId = (result?['matchId'] ?? '').toString();
    return matchId.isNotEmpty ? matchId : null;
  }
}
