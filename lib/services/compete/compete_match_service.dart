import 'package:firebase_database/firebase_database.dart';

class CompeteMatchService {
  static DatabaseReference matchesRef(DatabaseReference db) =>
      db.child('_competeMatches/matches');

  static DatabaseReference matchRef(DatabaseReference db, String matchId) =>
      matchesRef(db).child(matchId);

  static int? intFromRaw(dynamic value) {
    if (value is num) return value.toInt();
    if (value is String) return int.tryParse(value);
    return null;
  }

  static DatabaseReference matchesDataRef(DatabaseReference db) =>
      db.child('_competeMatches/matchesData');

  static DatabaseReference userMatchesDataRef(
    DatabaseReference db,
    String uid,
    String opponentUid,
  ) => matchesDataRef(db).child(uid).child(opponentUid);

  static DatabaseReference byUserRef(DatabaseReference db) =>
      db.child('_competeMatches/byUser');

  static DatabaseReference userByUserRef(DatabaseReference db, String uid) =>
      byUserRef(db).child(uid);

  static Map<String, dynamic> _indexPayload({
    required String matchId,
    required String challengeId,
    required String type,
    required String status,
    required String currentUid,
    required String challengerUid,
    required String challengerName,
    required String opponentUid,
    required String opponentName,
    bool started = false,
    bool finished = false,
    int? player1Score,
    int? player2Score,
    String? winnerName,
    int? distanceIndex,
    int? player1DistanceIndex,
    int? player2DistanceIndex,
    bool? rated,
    bool? handicap,
    int? ratingOld,
    int? ratingNew,
    int? ratingDelta,
    int? opponentRatingOld,
    int? opponentRatingNew,
    int? opponentRatingDelta,
    Object? updatedAt,
  }) {
    final bool isChallenger = currentUid == challengerUid;
    final int? effectivePlayer1DistanceIndex =
        player1DistanceIndex ?? distanceIndex;
    final int? effectivePlayer2DistanceIndex =
        player2DistanceIndex ?? distanceIndex;
    return <String, dynamic>{
      'id': matchId,
      'matchId': matchId,
      'challengeId': challengeId,
      'type': type,
      'status': status,
      'role': isChallenger ? 'challenger' : 'opponent',
      'challengerUid': challengerUid,
      'challengerName': challengerName,
      'opponentUid': opponentUid,
      'opponentName': opponentName,
      'otherPlayerUid': isChallenger ? opponentUid : challengerUid,
      'otherPlayerName': isChallenger ? opponentName : challengerName,
      'started': started,
      'finished': finished,
      'player1Score': player1Score,
      'player2Score': player2Score,
      'winnerName': winnerName,
      'distanceIndex': distanceIndex,
      'player1DistanceIndex': effectivePlayer1DistanceIndex,
      'player2DistanceIndex': effectivePlayer2DistanceIndex,
      'rated': rated,
      if (handicap == true) 'handicap': true,
      'ratingOld': ratingOld,
      'ratingNew': ratingNew,
      'ratingDelta': ratingDelta,
      'opponentRatingOld': opponentRatingOld,
      'opponentRatingNew': opponentRatingNew,
      'opponentRatingDelta': opponentRatingDelta,
      'updatedAt': updatedAt ?? ServerValue.timestamp,
    };
  }

  static Map<String, dynamic> buildIndexEntry({
    required String matchId,
    required String challengeId,
    required String type,
    required String status,
    required String currentUid,
    required String challengerUid,
    required String challengerName,
    required String opponentUid,
    required String opponentName,
    bool started = false,
    bool finished = false,
    int? player1Score,
    int? player2Score,
    String? winnerName,
    int? distanceIndex,
    int? player1DistanceIndex,
    int? player2DistanceIndex,
    bool? rated,
    bool? handicap,
    int? ratingOld,
    int? ratingNew,
    int? ratingDelta,
    int? opponentRatingOld,
    int? opponentRatingNew,
    int? opponentRatingDelta,
    Object? updatedAt,
  }) {
    return _indexPayload(
      matchId: matchId,
      challengeId: challengeId,
      type: type,
      status: status,
      currentUid: currentUid,
      challengerUid: challengerUid,
      challengerName: challengerName,
      opponentUid: opponentUid,
      opponentName: opponentName,
      started: started,
      finished: finished,
      player1Score: player1Score,
      player2Score: player2Score,
      winnerName: winnerName,
      distanceIndex: distanceIndex,
      player1DistanceIndex: player1DistanceIndex,
      player2DistanceIndex: player2DistanceIndex,
      rated: rated,
      handicap: handicap,
      ratingOld: ratingOld,
      ratingNew: ratingNew,
      ratingDelta: ratingDelta,
      opponentRatingOld: opponentRatingOld,
      opponentRatingNew: opponentRatingNew,
      opponentRatingDelta: opponentRatingDelta,
      updatedAt: updatedAt,
    );
  }

  static Map<String, dynamic> _indexUpdates({
    required String matchId,
    required String challengeId,
    required String type,
    required String status,
    required String challengerUid,
    required String challengerName,
    required String opponentUid,
    required String opponentName,
    bool started = false,
    bool finished = false,
    int? player1Score,
    int? player2Score,
    String? winnerName,
    int? distanceIndex,
    int? player1DistanceIndex,
    int? player2DistanceIndex,
    bool? rated,
    bool? handicap,
    int? challengerRatingOld,
    int? challengerRatingNew,
    int? challengerRatingDelta,
    int? opponentRatingOld,
    int? opponentRatingNew,
    int? opponentRatingDelta,
    bool includeMatchesData = true,
    bool includeByUser = true,
  }) {
    final Map<String, dynamic> updates = <String, dynamic>{};

    if (includeMatchesData) {
      updates['_competeMatches/matchesData/$challengerUid/$opponentUid/$matchId'] =
          _indexPayload(
            matchId: matchId,
            challengeId: challengeId,
            type: type,
            status: status,
            currentUid: challengerUid,
            challengerUid: challengerUid,
            challengerName: challengerName,
            opponentUid: opponentUid,
            opponentName: opponentName,
            started: started,
            finished: finished,
            player1Score: player1Score,
            player2Score: player2Score,
            winnerName: winnerName,
            distanceIndex: distanceIndex,
            player1DistanceIndex: player1DistanceIndex,
            player2DistanceIndex: player2DistanceIndex,
            rated: rated,
            handicap: handicap,
            ratingOld: challengerRatingOld,
            ratingNew: challengerRatingNew,
            ratingDelta: challengerRatingDelta,
            opponentRatingOld: opponentRatingOld,
            opponentRatingNew: opponentRatingNew,
            opponentRatingDelta: opponentRatingDelta,
          );
      updates['_competeMatches/matchesData/$opponentUid/$challengerUid/$matchId'] =
          _indexPayload(
            matchId: matchId,
            challengeId: challengeId,
            type: type,
            status: status,
            currentUid: opponentUid,
            challengerUid: challengerUid,
            challengerName: challengerName,
            opponentUid: opponentUid,
            opponentName: opponentName,
            started: started,
            finished: finished,
            player1Score: player1Score,
            player2Score: player2Score,
            winnerName: winnerName,
            distanceIndex: distanceIndex,
            player1DistanceIndex: player1DistanceIndex,
            player2DistanceIndex: player2DistanceIndex,
            rated: rated,
            handicap: handicap,
            ratingOld: opponentRatingOld,
            ratingNew: opponentRatingNew,
            ratingDelta: opponentRatingDelta,
            opponentRatingOld: challengerRatingOld,
            opponentRatingNew: challengerRatingNew,
            opponentRatingDelta: challengerRatingDelta,
          );
    }

    if (includeByUser) {
      updates['_competeMatches/byUser/$challengerUid/$matchId'] = _indexPayload(
        matchId: matchId,
        challengeId: challengeId,
        type: type,
        status: status,
        currentUid: challengerUid,
        challengerUid: challengerUid,
        challengerName: challengerName,
        opponentUid: opponentUid,
        opponentName: opponentName,
        started: started,
        finished: finished,
        player1Score: player1Score,
        player2Score: player2Score,
        winnerName: winnerName,
        distanceIndex: distanceIndex,
        player1DistanceIndex: player1DistanceIndex,
        player2DistanceIndex: player2DistanceIndex,
        rated: rated,
        handicap: handicap,
        ratingOld: challengerRatingOld,
        ratingNew: challengerRatingNew,
        ratingDelta: challengerRatingDelta,
        opponentRatingOld: opponentRatingOld,
        opponentRatingNew: opponentRatingNew,
        opponentRatingDelta: opponentRatingDelta,
      );
      updates['_competeMatches/byUser/$opponentUid/$matchId'] = _indexPayload(
        matchId: matchId,
        challengeId: challengeId,
        type: type,
        status: status,
        currentUid: opponentUid,
        challengerUid: challengerUid,
        challengerName: challengerName,
        opponentUid: opponentUid,
        opponentName: opponentName,
        started: started,
        finished: finished,
        player1Score: player1Score,
        player2Score: player2Score,
        winnerName: winnerName,
        distanceIndex: distanceIndex,
        player1DistanceIndex: player1DistanceIndex,
        player2DistanceIndex: player2DistanceIndex,
        rated: rated,
        handicap: handicap,
        ratingOld: opponentRatingOld,
        ratingNew: opponentRatingNew,
        ratingDelta: opponentRatingDelta,
        opponentRatingOld: challengerRatingOld,
        opponentRatingNew: challengerRatingNew,
        opponentRatingDelta: challengerRatingDelta,
      );
    }

    return updates;
  }

  static Map<String, dynamic> buildUpsertMatchesDataUpdates({
    required String matchId,
    required String challengeId,
    required String type,
    required String status,
    required String challengerUid,
    required String challengerName,
    required String opponentUid,
    required String opponentName,
    bool started = false,
    bool finished = false,
    int? player1Score,
    int? player2Score,
    String? winnerName,
    int? distanceIndex,
    int? player1DistanceIndex,
    int? player2DistanceIndex,
    bool? rated,
    bool? handicap,
    int? challengerRatingOld,
    int? challengerRatingNew,
    int? challengerRatingDelta,
    int? opponentRatingOld,
    int? opponentRatingNew,
    int? opponentRatingDelta,
  }) {
    return _indexUpdates(
      matchId: matchId,
      challengeId: challengeId,
      type: type,
      status: status,
      challengerUid: challengerUid,
      challengerName: challengerName,
      opponentUid: opponentUid,
      opponentName: opponentName,
      started: started,
      finished: finished,
      player1Score: player1Score,
      player2Score: player2Score,
      winnerName: winnerName,
      distanceIndex: distanceIndex,
      player1DistanceIndex: player1DistanceIndex,
      player2DistanceIndex: player2DistanceIndex,
      rated: rated,
      handicap: handicap,
      challengerRatingOld: challengerRatingOld,
      challengerRatingNew: challengerRatingNew,
      challengerRatingDelta: challengerRatingDelta,
      opponentRatingOld: opponentRatingOld,
      opponentRatingNew: opponentRatingNew,
      opponentRatingDelta: opponentRatingDelta,
    );
  }

  static Map<String, dynamic> buildUpsertByUserUpdates({
    required String matchId,
    required String challengeId,
    required String type,
    required String status,
    required String challengerUid,
    required String challengerName,
    required String opponentUid,
    required String opponentName,
    bool started = false,
    bool finished = false,
    int? player1Score,
    int? player2Score,
    String? winnerName,
    int? distanceIndex,
    int? player1DistanceIndex,
    int? player2DistanceIndex,
    bool? rated,
    bool? handicap,
    int? challengerRatingOld,
    int? challengerRatingNew,
    int? challengerRatingDelta,
    int? opponentRatingOld,
    int? opponentRatingNew,
    int? opponentRatingDelta,
  }) {
    return _indexUpdates(
      matchId: matchId,
      challengeId: challengeId,
      type: type,
      status: status,
      challengerUid: challengerUid,
      challengerName: challengerName,
      opponentUid: opponentUid,
      opponentName: opponentName,
      started: started,
      finished: finished,
      player1Score: player1Score,
      player2Score: player2Score,
      winnerName: winnerName,
      distanceIndex: distanceIndex,
      player1DistanceIndex: player1DistanceIndex,
      player2DistanceIndex: player2DistanceIndex,
      rated: rated,
      handicap: handicap,
      challengerRatingOld: challengerRatingOld,
      challengerRatingNew: challengerRatingNew,
      challengerRatingDelta: challengerRatingDelta,
      opponentRatingOld: opponentRatingOld,
      opponentRatingNew: opponentRatingNew,
      opponentRatingDelta: opponentRatingDelta,
      includeMatchesData: false,
    );
  }

  static Future<void> setPendingChallengeData({
    required DatabaseReference db,
    required String matchId,
    required String challengeId,
    required String type,
    required String challengerUid,
    required String challengerName,
    required String opponentUid,
    required String opponentName,
    int? distanceIndex,
    int? player1DistanceIndex,
    int? player2DistanceIndex,
    bool? rated,
    int? challengerRatingOld,
    int? challengerRatingNew,
    int? challengerRatingDelta,
    int? opponentRatingOld,
    int? opponentRatingNew,
    int? opponentRatingDelta,
  }) async {
    await db.update(
      _indexUpdates(
        matchId: matchId,
        challengeId: challengeId,
        type: type,
        status: 'pending',
        challengerUid: challengerUid,
        challengerName: challengerName,
        opponentUid: opponentUid,
        opponentName: opponentName,
        distanceIndex: distanceIndex,
        player1DistanceIndex: player1DistanceIndex,
        player2DistanceIndex: player2DistanceIndex,
        rated: rated,
        challengerRatingOld: challengerRatingOld,
        challengerRatingNew: challengerRatingNew,
        challengerRatingDelta: challengerRatingDelta,
        opponentRatingOld: opponentRatingOld,
        opponentRatingNew: opponentRatingNew,
        opponentRatingDelta: opponentRatingDelta,
      ),
    );
  }

  static Future<void> upsertMatchesDataForUsers({
    required DatabaseReference db,
    required String matchId,
    required String challengeId,
    required String type,
    required String status,
    required String challengerUid,
    required String challengerName,
    required String opponentUid,
    required String opponentName,
    bool started = false,
    bool finished = false,
    int? player1Score,
    int? player2Score,
    String? winnerName,
    int? distanceIndex,
    int? player1DistanceIndex,
    int? player2DistanceIndex,
    bool? rated,
    bool? handicap,
    int? challengerRatingOld,
    int? challengerRatingNew,
    int? challengerRatingDelta,
    int? opponentRatingOld,
    int? opponentRatingNew,
    int? opponentRatingDelta,
  }) async {
    await db.update(
      _indexUpdates(
        matchId: matchId,
        challengeId: challengeId,
        type: type,
        status: status,
        challengerUid: challengerUid,
        challengerName: challengerName,
        opponentUid: opponentUid,
        opponentName: opponentName,
        started: started,
        finished: finished,
        player1Score: player1Score,
        player2Score: player2Score,
        winnerName: winnerName,
        distanceIndex: distanceIndex,
        player1DistanceIndex: player1DistanceIndex,
        player2DistanceIndex: player2DistanceIndex,
        rated: rated,
        handicap: handicap,
        challengerRatingOld: challengerRatingOld,
        challengerRatingNew: challengerRatingNew,
        challengerRatingDelta: challengerRatingDelta,
        opponentRatingOld: opponentRatingOld,
        opponentRatingNew: opponentRatingNew,
        opponentRatingDelta: opponentRatingDelta,
      ),
    );
  }

  static Future<void> upsertByUserForUsers({
    required DatabaseReference db,
    required String matchId,
    required String challengeId,
    required String type,
    required String status,
    required String challengerUid,
    required String challengerName,
    required String opponentUid,
    required String opponentName,
    bool started = false,
    bool finished = false,
    int? player1Score,
    int? player2Score,
    String? winnerName,
    int? distanceIndex,
    int? player1DistanceIndex,
    int? player2DistanceIndex,
    bool? rated,
    bool? handicap,
    int? challengerRatingOld,
    int? challengerRatingNew,
    int? challengerRatingDelta,
    int? opponentRatingOld,
    int? opponentRatingNew,
    int? opponentRatingDelta,
  }) async {
    await db.update(
      buildUpsertByUserUpdates(
        matchId: matchId,
        challengeId: challengeId,
        type: type,
        status: status,
        challengerUid: challengerUid,
        challengerName: challengerName,
        opponentUid: opponentUid,
        opponentName: opponentName,
        started: started,
        finished: finished,
        player1Score: player1Score,
        player2Score: player2Score,
        winnerName: winnerName,
        distanceIndex: distanceIndex,
        player1DistanceIndex: player1DistanceIndex,
        player2DistanceIndex: player2DistanceIndex,
        rated: rated,
        handicap: handicap,
        challengerRatingOld: challengerRatingOld,
        challengerRatingNew: challengerRatingNew,
        challengerRatingDelta: challengerRatingDelta,
        opponentRatingOld: opponentRatingOld,
        opponentRatingNew: opponentRatingNew,
        opponentRatingDelta: opponentRatingDelta,
      ),
    );
  }

  static Future<void> removeMatchesDataForUsers({
    required DatabaseReference db,
    required String matchId,
    required String challengerUid,
    required String opponentUid,
  }) async {
    final Map<String, dynamic> updates = buildRemoveMatchesDataUpdates(
      matchId: matchId,
      challengerUid: challengerUid,
      opponentUid: opponentUid,
    );
    if (updates.isEmpty) return;
    await db.update(updates);
  }

  static Map<String, dynamic> buildRemoveMatchesDataUpdates({
    required String matchId,
    required String challengerUid,
    required String opponentUid,
  }) {
    final Map<String, dynamic> updates = <String, dynamic>{};
    if (matchId.trim().isEmpty) {
      return updates;
    }
    if (challengerUid.trim().isNotEmpty && opponentUid.trim().isNotEmpty) {
      updates['_competeMatches/matchesData/$challengerUid/$opponentUid/$matchId'] =
          null;
      updates['_competeMatches/matchesData/$opponentUid/$challengerUid/$matchId'] =
          null;
    }
    if (challengerUid.trim().isNotEmpty) {
      updates['_competeMatches/byUser/$challengerUid/$matchId'] = null;
    }
    if (opponentUid.trim().isNotEmpty) {
      updates['_competeMatches/byUser/$opponentUid/$matchId'] = null;
    }
    return updates;
  }
}
