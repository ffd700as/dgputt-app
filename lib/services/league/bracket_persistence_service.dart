class BracketPersistenceService {
  Set<String> collectParticipantUidsFromSides(
    Map<String, dynamic> side1,
    Map<String, dynamic> side2,
  ) {
    final Set<String> out = <String>{};
    collectParticipantUidsFromSide(side1, out);
    collectParticipantUidsFromSide(side2, out);
    return out;
  }

  void collectParticipantUidsFromSide(
    Map<String, dynamic> side,
    Set<String> out,
  ) {
    final String uid = side['uid']?.toString() ?? '';
    if (uid.isNotEmpty && uid != 'BYE') out.add(uid);
    final dynamic members = side['members'];
    if (members is List) {
      for (final dynamic m in members) {
        if (m is! Map) continue;
        final String muid = m['uid']?.toString() ?? '';
        if (muid.isNotEmpty && muid != 'BYE') out.add(muid);
      }
    }
  }

  Map<String, Object?> buildFinishedMatchUpdates({
    required int roundIndex,
    required String matchId,
    required Map<String, dynamic> side1,
    required Map<String, dynamic> side2,
    required int scoreA,
    required int scoreB,
    required String winnerId,
    required String status,
    required bool clearPlayerRoundSnapshots,
  }) {
    final Map<String, Object?> updates = <String, Object?>{
      'matches/$roundIndex/$matchId/player1': side1,
      'matches/$roundIndex/$matchId/player2': side2,
      'matches/$roundIndex/$matchId/finished': winnerId.isNotEmpty,
      'matches/$roundIndex/$matchId/started': true,
      'matches/$roundIndex/$matchId/scoreA': scoreA,
      'matches/$roundIndex/$matchId/scoreB': scoreB,
      'matches/$roundIndex/$matchId/winnerId': winnerId,
      'matches/$roundIndex/$matchId/status': status,
    };
    if (!clearPlayerRoundSnapshots) return updates;

    final Set<String> cleanupUids = collectParticipantUidsFromSides(
      side1,
      side2,
    );
    for (final String uid in cleanupUids) {
      final String base = '_players/$uid/rounds/$roundIndex';
      updates['$base/hits'] = null;
      updates['$base/putts'] = null;
      updates['$base/score'] = null;
      updates['$base/opponentScore'] = null;
      updates['$base/percentHits'] = null;
      updates['$base/hitsPerDst'] = null;
      updates['$base/puttsPerDst'] = null;
      updates['$base/hitsPerSequence'] = null;
      updates['$base/puttsPerSequence'] = null;
      updates['$base/madePerSequence'] = null;
      updates['$base/finished'] = null;
      updates['$base/win'] = null;
      updates['$base/dns'] = null;
      updates['$base/dnf'] = null;
      updates['$base/totalScore'] = null;
      updates['$base/misses'] = null;
    }
    return updates;
  }

  Map<String, Object?> buildDraftMatchUpdates({
    required int roundIndex,
    required String matchId,
    required Map<String, dynamic> side1,
    required Map<String, dynamic> side2,
    required int scoreA,
    required int scoreB,
    required bool started,
    required bool finished,
    required String winnerId,
    required String status,
  }) {
    return <String, Object?>{
      'matches/$roundIndex/$matchId/player1': side1,
      'matches/$roundIndex/$matchId/player2': side2,
      'matches/$roundIndex/$matchId/scoreA': scoreA,
      'matches/$roundIndex/$matchId/scoreB': scoreB,
      'matches/$roundIndex/$matchId/started': started,
      'matches/$roundIndex/$matchId/finished': finished,
      'matches/$roundIndex/$matchId/winnerId': winnerId.isEmpty
          ? null
          : winnerId,
      'matches/$roundIndex/$matchId/status': status,
    };
  }

  Map<String, Object?> buildDraftFromPlayersUpdates({
    required int roundIndex,
    required String matchId,
    required Map<String, dynamic> side1,
    required Map<String, dynamic> side2,
    required int scoreA,
    required int scoreB,
  }) {
    return <String, Object?>{
      'matches/$roundIndex/$matchId/player1': side1,
      'matches/$roundIndex/$matchId/player2': side2,
      'matches/$roundIndex/$matchId/scoreA': scoreA,
      'matches/$roundIndex/$matchId/scoreB': scoreB,
      'matches/$roundIndex/$matchId/started': true,
    };
  }
}
