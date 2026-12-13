import 'dart:convert';

import 'package:dgputt/models/league_event_enums.dart';
import 'package:dgputt/utils/map_utils.dart';
import 'package:firebase_database/firebase_database.dart';

class BracketSyncService {
  Future<void> syncProgressionFromMatches({
    required DatabaseReference eventRef,
    required EventFormat eventFormat,
    required String Function(Map<String, dynamic> playersMap, String? uid)
    displayNameForUid,
  }) async {
    final DataSnapshot matchesSnap = await eventRef.child('matches').get();
    if (!matchesSnap.exists) return;
    final dynamic rawMatches = matchesSnap.value;
    final Map<String, dynamic> originalTree = <String, dynamic>{};
    if (rawMatches is List) {
      for (int i = 0; i < rawMatches.length; i++) {
        final dynamic round = rawMatches[i];
        if (round == null) continue;
        if (round is Map) {
          originalTree['$i'] = convertKeysToStrings(
            Map<dynamic, dynamic>.from(round),
          );
        }
      }
    } else if (rawMatches is Map) {
      originalTree.addAll(
        convertKeysToStrings(Map<dynamic, dynamic>.from(rawMatches)),
      );
    } else {
      return;
    }
    if (originalTree.isEmpty) return;

    final DataSnapshot playersSnap = await eventRef.child('_players').get();
    final Map<String, dynamic> playersMap =
        (playersSnap.exists && playersSnap.value is Map)
        ? convertKeysToStrings(
            Map<dynamic, dynamic>.from(playersSnap.value as Map),
          )
        : <String, dynamic>{};

    final Map<int, List<Map<String, dynamic>>> rounds =
        <int, List<Map<String, dynamic>>>{};
    final Map<String, Map<String, dynamic>> byId =
        <String, Map<String, dynamic>>{};
    final List<int> roundIndexes =
        originalTree.keys.map((k) => int.tryParse(k)).whereType<int>().toList()
          ..sort();

    for (final int r in roundIndexes) {
      final dynamic rawRound = originalTree['$r'];
      if (rawRound is! Map) continue;
      final Map<String, dynamic> roundMap = convertKeysToStrings(
        Map<dynamic, dynamic>.from(rawRound),
      );
      final List<Map<String, dynamic>> list = <Map<String, dynamic>>[];
      for (final entry in roundMap.entries) {
        if (entry.value is! Map) continue;
        final Map<String, dynamic> match = convertKeysToStrings(
          Map<dynamic, dynamic>.from(entry.value as Map),
        );
        final String id = (match['id']?.toString().trim().isNotEmpty ?? false)
            ? match['id'].toString().trim()
            : entry.key;
        match['id'] = id;
        match['roundIndex'] ??= r;
        list.add(match);
        byId[id] = match;
      }
      rounds[r] = list;
    }
    if (rounds.isEmpty) return;

    Map<String, dynamic> blankSide(String label) => <String, dynamic>{
      'uid': '',
      'displayName': label,
      'sequences': <int>[],
      'score': 0,
      'winner': false,
      'members': <Map<String, dynamic>>[],
    };

    Map<String, dynamic> sideMap(dynamic raw) {
      if (raw is! Map) return <String, dynamic>{};
      return convertKeysToStrings(Map<dynamic, dynamic>.from(raw));
    }

    bool hasAnySequence(dynamic raw) {
      if (raw is! List) return false;
      for (final dynamic v in raw) {
        if (v != null) return true;
      }
      return false;
    }

    bool sideHasProgress(dynamic rawSide) {
      final Map<String, dynamic> side = sideMap(rawSide);
      if (side.isEmpty) return false;
      if (side['winner'] == true) return true;
      if ((side['score'] as num?)?.toInt() != 0) return true;
      if (hasAnySequence(side['sequences'])) return true;
      final dynamic membersRaw = side['members'];
      if (membersRaw is List) {
        for (final dynamic member in membersRaw) {
          if (member is! Map) continue;
          if (hasAnySequence(member['sequences'])) return true;
        }
      }
      return false;
    }

    bool matchHasProgress(Map<String, dynamic> m) {
      if (m['finished'] == true) return true;
      return sideHasProgress(m['player1']) || sideHasProgress(m['player2']);
    }

    void resetMatchForReplay(Map<String, dynamic> m) {
      final String srcA = m['sourceA']?.toString().trim() ?? '';
      final String srcB = m['sourceB']?.toString().trim() ?? '';
      m['player1'] = blankSide(srcA.isNotEmpty ? 'Winner $srcA' : 'TBD');
      m['player2'] = blankSide(srcB.isNotEmpty ? 'Winner $srcB' : 'TBD');
      m['finished'] = false;
      m['started'] = true;
    }

    for (final int r in roundIndexes) {
      if (r <= 0) continue;
      final List<Map<String, dynamic>> list =
          rounds[r] ?? const <Map<String, dynamic>>[];
      for (final Map<String, dynamic> m in list) {
        if (matchHasProgress(m)) continue;
        resetMatchForReplay(m);
      }
    }

    String? winnerUidOf(Map<String, dynamic> m) {
      final Map<String, dynamic> p1 = (m['player1'] is Map)
          ? convertKeysToStrings(Map<dynamic, dynamic>.from(m['player1']))
          : <String, dynamic>{};
      final Map<String, dynamic> p2 = (m['player2'] is Map)
          ? convertKeysToStrings(Map<dynamic, dynamic>.from(m['player2']))
          : <String, dynamic>{};
      final String uid1 = p1['uid']?.toString() ?? '';
      final String uid2 = p2['uid']?.toString() ?? '';
      final int score1 = (p1['score'] as num?)?.toInt() ?? 0;
      final int score2 = (p2['score'] as num?)?.toInt() ?? 0;
      final bool w1 = p1['winner'] == true;
      final bool w2 = p2['winner'] == true;
      final bool finished = m['finished'] == true;

      if (uid1.isEmpty && uid2.isEmpty) return null;
      if (uid1 == 'BYE' && uid2.isNotEmpty && uid2 != 'BYE') return uid2;
      if (uid2 == 'BYE' && uid1.isNotEmpty && uid1 != 'BYE') return uid1;
      if (!finished) return null;
      if (w1 && uid1.isNotEmpty) return uid1;
      if (w2 && uid2.isNotEmpty) return uid2;
      if (score1 > score2 && uid1.isNotEmpty) return uid1;
      if (score2 > score1 && uid2.isNotEmpty) return uid2;
      return null;
    }

    String winnerNameOf(Map<String, dynamic> m, String uid) {
      final Map<String, dynamic> p1 = (m['player1'] is Map)
          ? convertKeysToStrings(Map<dynamic, dynamic>.from(m['player1']))
          : <String, dynamic>{};
      final Map<String, dynamic> p2 = (m['player2'] is Map)
          ? convertKeysToStrings(Map<dynamic, dynamic>.from(m['player2']))
          : <String, dynamic>{};
      if ((p1['uid']?.toString() ?? '') == uid) {
        final String name = p1['displayName']?.toString() ?? '';
        if (name.trim().isNotEmpty) return name.trim();
      }
      if ((p2['uid']?.toString() ?? '') == uid) {
        final String name = p2['displayName']?.toString() ?? '';
        if (name.trim().isNotEmpty) return name.trim();
      }
      return displayNameForUid(playersMap, uid);
    }

    for (final int r in roundIndexes) {
      final List<Map<String, dynamic>> list =
          rounds[r] ?? const <Map<String, dynamic>>[];
      for (final Map<String, dynamic> m in list) {
        final String? winnerUid = winnerUidOf(m);
        final String? nextId = m['nextMatchId']?.toString();
        final String slot = (m['nextSlot']?.toString() ?? 'A')
            .trim()
            .toUpperCase();
        if (winnerUid == null || winnerUid.isEmpty) continue;
        if (nextId == null || nextId.isEmpty) continue;
        final Map<String, dynamic>? next = byId[nextId];
        if (next == null) continue;
        if (next['finished'] == true) continue;

        final String winnerName = winnerNameOf(m, winnerUid);
        final Map<String, dynamic> side = <String, dynamic>{
          'uid': winnerUid,
          'displayName': winnerName,
          'sequences': <int>[],
          'score': 0,
          'winner': false,
          'members': <Map<String, dynamic>>[
            <String, dynamic>{
              'uid': winnerUid,
              'displayName': winnerName,
              'sequences': <int>[],
            },
          ],
        };
        if (slot == 'A') {
          final bool sideStarted = sideHasProgress(next['player1']);
          if (sideStarted) continue;
          next['player1'] = side;
        } else {
          final bool sideStarted = sideHasProgress(next['player2']);
          if (sideStarted) continue;
          next['player2'] = side;
        }
        if (!matchHasProgress(next)) {
          next['finished'] = false;
        }
        next['started'] = true;
      }
    }

    final Map<String, dynamic> updatedTree = <String, dynamic>{};
    for (final int r in roundIndexes) {
      final List<Map<String, dynamic>> list =
          rounds[r] ?? const <Map<String, dynamic>>[];
      final Map<String, dynamic> roundOut = <String, dynamic>{};
      for (final Map<String, dynamic> m in list) {
        final String id = m['id']?.toString() ?? '';
        if (id.isEmpty) continue;
        roundOut[id] = m;
      }
      updatedTree['$r'] = roundOut;
    }

    Map<String, dynamic> readPlayerMap(String uid) {
      final dynamic raw = playersMap[uid];
      if (raw is! Map) return <String, dynamic>{};
      return convertKeysToStrings(Map<dynamic, dynamic>.from(raw));
    }

    int existingGroup(String uid, int roundIndex) {
      final Map<String, dynamic> p = readPlayerMap(uid);
      final dynamic roundsRaw = p['rounds'];
      if (roundsRaw is List) {
        if (roundIndex < 0 || roundIndex >= roundsRaw.length) return 0;
        final dynamic row = roundsRaw[roundIndex];
        if (row is! Map) return 0;
        return (row['group'] as num?)?.toInt() ?? 0;
      }
      if (roundsRaw is Map) {
        final Map<String, dynamic> map = convertKeysToStrings(
          Map<dynamic, dynamic>.from(roundsRaw),
        );
        final dynamic row = map['$roundIndex'];
        if (row is! Map) return 0;
        return (row['group'] as num?)?.toInt() ?? 0;
      }
      return 0;
    }

    void collectUidSet(dynamic side, Set<String> out) {
      if (side is! Map) return;
      final Map<String, dynamic> s = convertKeysToStrings(
        Map<dynamic, dynamic>.from(side),
      );
      final String uid = s['uid']?.toString() ?? '';
      if (uid.isNotEmpty && uid != 'BYE') {
        out.add(uid);
      }
      final dynamic membersRaw = s['members'];
      if (membersRaw is List) {
        for (final dynamic member in membersRaw) {
          if (member is! Map) continue;
          final String muid = member['uid']?.toString() ?? '';
          if (muid.isNotEmpty && muid != 'BYE') {
            out.add(muid);
          }
        }
      }
    }

    final Map<String, Object?> groupUpdates = <String, Object?>{};
    if (eventFormat != EventFormat.cornhole) {
      final List<String> allPlayerUids = playersMap.keys.toList(
        growable: false,
      );
      for (final int r in roundIndexes) {
        for (final String uid in allPlayerUids) {
          final int existing = existingGroup(uid, r);
          if (existing != 0) {
            groupUpdates['_players/$uid/rounds/$r/group'] = 0;
          }
        }
        final List<Map<String, dynamic>> list =
            rounds[r] ?? const <Map<String, dynamic>>[];
        for (int m = 0; m < list.length; m++) {
          final Set<String> participants = <String>{};
          collectUidSet(list[m]['player1'], participants);
          collectUidSet(list[m]['player2'], participants);
          final int groupNo = m + 1;
          for (final String uid in participants) {
            if (existingGroup(uid, r) != groupNo) {
              groupUpdates['_players/$uid/rounds/$r/group'] = groupNo;
            }
          }
        }
      }
    }

    final String before = jsonEncode(originalTree);
    final String after = jsonEncode(updatedTree);
    if (before != after || groupUpdates.isNotEmpty) {
      final Map<String, Object?> updates = <String, Object?>{
        if (before != after) 'matches': updatedTree,
        ...groupUpdates,
      };
      await eventRef.update(updates);
    }
  }
}
