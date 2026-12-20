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

  /// Clears the participants' own copy of round [roundIndex] once their match
  /// is confirmed: the match holds the result from then on.
  Map<String, Object?> buildRoundCleanupUpdates({
    required int roundIndex,
    required Map<String, dynamic> side1,
    required Map<String, dynamic> side2,
  }) {
    final Map<String, Object?> updates = <String, Object?>{};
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
}
