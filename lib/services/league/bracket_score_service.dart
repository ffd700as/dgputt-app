import 'dart:math';

class BracketScoreService {
  List<int> parseIntList(dynamic raw) {
    return ((raw as List?) ?? const <dynamic>[])
        .map((e) => int.tryParse('$e') ?? 0)
        .toList();
  }

  List<int> sumMemberLists(List<Map<String, dynamic>> members, String key) {
    int maxLen = 0;
    final List<List<int>> lists = <List<int>>[];
    for (final Map<String, dynamic> m in members) {
      final List<int> list = parseIntList(m[key]);
      lists.add(list);
      if (list.length > maxLen) maxLen = list.length;
    }
    if (maxLen <= 0) return <int>[];
    final List<int> sum = List<int>.filled(maxLen, 0);
    for (final list in lists) {
      for (int i = 0; i < list.length; i++) {
        sum[i] += list[i];
      }
    }
    return sum;
  }

  List<Map<String, dynamic>> dedupeMembersByUid(
    List<Map<String, dynamic>> members,
  ) {
    final Map<String, Map<String, dynamic>> byUid =
        <String, Map<String, dynamic>>{};
    for (final Map<String, dynamic> m in members) {
      final String muid = m['uid']?.toString() ?? '';
      if (muid.isEmpty || muid == 'BYE') continue;
      byUid[muid] = m;
    }
    return byUid.values.toList();
  }

  bool sideHasUid({
    required Map<String, dynamic> side,
    required String uid,
    String? pairId,
  }) {
    final String sideUid = side['uid']?.toString() ?? '';
    if (sideUid == uid || (pairId != null && sideUid == pairId)) {
      return true;
    }
    final dynamic members = side['members'];
    if (members is List) {
      for (final dynamic m in members) {
        if (m is Map && m['uid']?.toString() == uid) return true;
      }
    }
    return false;
  }

  ({List<int> seq, List<int> putts}) normalizeScoreLists(
    List<int> seq,
    List<int> putts,
  ) {
    final List<int> outSeq = List<int>.from(seq);
    final List<int> outPutts = List<int>.from(putts);
    while (outSeq.length > outPutts.length) {
      outPutts.add(0);
    }
    while (outPutts.length > outSeq.length) {
      outSeq.add(0);
    }
    int trimLen = outSeq.length;
    while (trimLen > 0 &&
        outSeq[trimLen - 1] == 0 &&
        outPutts[trimLen - 1] == 0) {
      trimLen--;
    }
    return (
      seq: outSeq.sublist(0, trimLen),
      putts: outPutts.sublist(0, trimLen),
    );
  }

  List<Map<String, dynamic>> upsertMemberScore({
    required List<Map<String, dynamic>> members,
    required bool doublesSide,
    required String sideUid,
    required String uid,
    required String displayName,
    required List<int> seq,
    required List<int> puttsSeq,
    required List<int> tieBreakSeq,
    required List<int> tieBreakPutts,
    required int score,
    List<int>? madeMasks,
  }) {
    if (!doublesSide) {
      return <Map<String, dynamic>>[
        <String, dynamic>{
          'uid': sideUid,
          'displayName': displayName,
          'sequences': seq,
          'puttsPerSequence': puttsSeq,
          'tieBreakSequences': tieBreakSeq,
          'tieBreakPuttsPerSequence': tieBreakPutts,
          'madePerSequence': ?madeMasks,
          'score': score,
          'winner': false,
        },
      ];
    }

    bool updated = false;
    final List<Map<String, dynamic>> out = List<Map<String, dynamic>>.from(
      members,
    );
    for (int i = 0; i < out.length; i++) {
      final String muid = out[i]['uid']?.toString() ?? '';
      if (muid != uid) continue;
      out[i] = <String, dynamic>{
        ...out[i],
        'uid': uid,
        'displayName': displayName,
        'sequences': seq,
        'puttsPerSequence': puttsSeq,
        'tieBreakSequences': tieBreakSeq,
        'tieBreakPuttsPerSequence': tieBreakPutts,
        'madePerSequence': ?madeMasks,
        'score': score,
        'winner': false,
      };
      updated = true;
      break;
    }
    if (!updated) {
      out.add(<String, dynamic>{
        'uid': uid,
        'displayName': displayName,
        'sequences': seq,
        'puttsPerSequence': puttsSeq,
        'tieBreakSequences': tieBreakSeq,
        'tieBreakPuttsPerSequence': tieBreakPutts,
        'madePerSequence': ?madeMasks,
        'score': score,
        'winner': false,
      });
    }
    return dedupeMembersByUid(out);
  }

  bool sideHasAnyProgress(Map<String, dynamic> side) {
    final List<int> seq = parseIntList(side['sequences']);
    final List<int> putts = parseIntList(side['puttsPerSequence']);
    final List<int> tieBreakSeq = parseIntList(side['tieBreakSequences']);
    final List<int> tieBreakPutts = parseIntList(
      side['tieBreakPuttsPerSequence'],
    );
    final int scoreVal = int.tryParse('${side['score'] ?? 0}') ?? 0;
    return seq.any((v) => v > 0) ||
        putts.any((v) => v > 0) ||
        tieBreakSeq.any((v) => v > 0) ||
        tieBreakPutts.any((v) => v > 0) ||
        scoreVal > 0;
  }

  bool regulationComplete({
    required Map<String, dynamic> side,
    required List<int> requiredPuttsPerStation,
  }) {
    final String sideUid = side['uid']?.toString() ?? '';
    if (sideUid.isEmpty) return false;
    if (sideUid == 'BYE') return true;
    final List<int> putts = parseIntList(side['puttsPerSequence']);
    for (int i = 0; i < requiredPuttsPerStation.length; i++) {
      final int actual = i < putts.length ? putts[i] : 0;
      if (actual < requiredPuttsPerStation[i]) return false;
    }
    return true;
  }

  /// Regulation points for a match side.
  ///
  /// A doubles side adds each member's own points: escalating points and
  /// made-putt bonuses depend on one player's putts, so they can't be worked
  /// out from the team's summed hits. With fixed points both give the same.
  int regulationScoreOf({
    required Map<String, dynamic> side,
    required int Function(List<int>, [List<int>?]) weightedStationsScore,
  }) {
    final dynamic members = side['members'];
    if (members is List && members.whereType<Map>().length > 1) {
      int total = 0;
      for (final Map m in members.whereType<Map>()) {
        total += weightedStationsScore(
          parseIntList(m['sequences']),
          _masksOrNull(m['madePerSequence']),
        );
      }
      return total;
    }
    return weightedStationsScore(
      parseIntList(side['sequences']),
      _masksOrNull(side['madePerSequence']),
    );
  }

  List<int>? _masksOrNull(dynamic raw) {
    final List<int> masks = parseIntList(raw);
    return masks.isEmpty ? null : masks;
  }

  bool tieBreakDecided({
    required Map<String, dynamic> side1,
    required Map<String, dynamic> side2,
    required List<int> requiredPuttsPerStation,
    required List<int> stationWeights,
    required int Function(List<int>, [List<int>?]) weightedStationsScore,
    required int Function(List<int>) tieBreakStationsScore,
  }) {
    final String uidA = side1['uid']?.toString() ?? '';
    final String uidB = side2['uid']?.toString() ?? '';
    if (uidA.isEmpty || uidB.isEmpty || uidA == 'BYE' || uidB == 'BYE') {
      return false;
    }

    final int regA = regulationScoreOf(
      side: side1,
      weightedStationsScore: weightedStationsScore,
    );
    final int regB = regulationScoreOf(
      side: side2,
      weightedStationsScore: weightedStationsScore,
    );
    if (regA != regB) return true;

    final List<int> tieBreakPuttsA = parseIntList(
      side1['tieBreakPuttsPerSequence'],
    );
    final List<int> tieBreakPuttsB = parseIntList(
      side2['tieBreakPuttsPerSequence'],
    );
    final List<int> tieBreakSeqA = parseIntList(side1['tieBreakSequences']);
    final List<int> tieBreakSeqB = parseIntList(side2['tieBreakSequences']);
    final int tieBreakLen = max(
      max(tieBreakPuttsA.length, tieBreakPuttsB.length),
      max(tieBreakSeqA.length, tieBreakSeqB.length),
    );
    if (tieBreakLen <= 0) return false;

    final int totalA = regA + tieBreakStationsScore(tieBreakSeqA);
    final int totalB = regB + tieBreakStationsScore(tieBreakSeqB);
    if (totalA == totalB) return false;

    final int tieBreakRequired = requiredPuttsPerStation.isEmpty
        ? 0
        : requiredPuttsPerStation.last;
    if (tieBreakRequired <= 0) return true;

    final int lastIdx = tieBreakLen - 1;
    final int puttsALast = lastIdx < tieBreakPuttsA.length
        ? tieBreakPuttsA[lastIdx]
        : 0;
    final int puttsBLast = lastIdx < tieBreakPuttsB.length
        ? tieBreakPuttsB[lastIdx]
        : 0;
    if (puttsALast >= tieBreakRequired && puttsBLast >= tieBreakRequired) {
      return true;
    }

    final int tieBreakWeight = stationWeights.isEmpty
        ? 1
        : max(1, stationWeights.last);
    final int remainingA = max(0, tieBreakRequired - puttsALast);
    final int remainingB = max(0, tieBreakRequired - puttsBLast);
    final int maxReachableA = totalA + remainingA * tieBreakWeight;
    final int maxReachableB = totalB + remainingB * tieBreakWeight;
    return totalA > maxReachableB || totalB > maxReachableA;
  }
}
