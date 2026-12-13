import 'package:firebase_database/firebase_database.dart';
import 'package:dgputt/models/cornhole_models.dart';
import 'package:dgputt/models/league_models.dart';
import 'package:dgputt/utils/map_utils.dart';

class CornholeMatchService {
  final DatabaseReference eventRef;

  CornholeMatchService({required this.eventRef});

  /// Parse DB structure into zero-based rounds → matches
  Map<int, List<CornholeMatch>> parseMatches(dynamic matchesData) {
    final Map<int, List<CornholeMatch>> result = {};
    if (matchesData == null) return result;

    if (matchesData is List) {
      for (int roundIndex = 0; roundIndex < matchesData.length; roundIndex++) {
        final roundMatchesData = matchesData[roundIndex];
        if (roundMatchesData is Map) {
          final matchesMap = convertKeysToStrings(
            Map<dynamic, dynamic>.from(roundMatchesData),
          );
          final matches = matchesMap.entries.where((e) => e.value is Map).map((
            e,
          ) {
            final Map<String, dynamic> json = convertKeysToStrings(
              Map<String, dynamic>.from(
                Map<dynamic, dynamic>.from(e.value as Map),
              ),
            );
            json['id'] ??= e.key;
            return CornholeMatch.fromJson(json);
          }).toList();
          _assignMatchNumbersByHitPct(
            matches: matches,
            roundsSoFar: result,
            currentRoundIndex: roundIndex,
          );
          result[roundIndex] = matches;
        }
      }
    } else if (matchesData is Map) {
      final roundsMap = convertKeysToStrings(
        Map<dynamic, dynamic>.from(matchesData),
      );
      final sortedRoundKeys =
          roundsMap.keys.map((k) => int.tryParse(k) ?? 0).toList()..sort();
      for (final roundNumber in sortedRoundKeys) {
        final roundMatchesData = roundsMap['$roundNumber'];
        if (roundMatchesData is Map) {
          final matchesMap = convertKeysToStrings(
            Map<dynamic, dynamic>.from(roundMatchesData),
          );
          final matches = matchesMap.entries.where((e) => e.value is Map).map((
            e,
          ) {
            final Map<String, dynamic> json = convertKeysToStrings(
              Map<String, dynamic>.from(
                Map<dynamic, dynamic>.from(e.value as Map),
              ),
            );
            json['id'] ??= e.key;
            return CornholeMatch.fromJson(json);
          }).toList();
          _assignMatchNumbersByHitPct(
            matches: matches,
            roundsSoFar: result,
            currentRoundIndex: roundNumber,
          );
          result[roundNumber] = matches;
        }
      }
    }
    return result;
  }

  // Assign match numbers based on lowest combined hit percentage for each match,
  // using averages up to the previous round. Walkovers always get the highest numbers.
  void _assignMatchNumbersByHitPct({
    required List<CornholeMatch> matches,
    required Map<int, List<CornholeMatch>> roundsSoFar,
    required int currentRoundIndex,
  }) {
    // Aggregate hits/putts for all players from rounds before currentRoundIndex
    final Map<String, int> hitsByPlayer = {};
    final Map<String, int> puttsByPlayer = {};

    void addSeqStats(Map<String, dynamic> player) {
      final String? uid = player['uid']?.toString();
      if (uid == null || uid.isEmpty || uid == 'BYE') return;
      final List<dynamic>? seq = player['sequences'] as List<dynamic>?;
      final int hits = (seq ?? const []).fold<int>(
        0,
        (sum, e) => sum + (int.tryParse('$e') ?? 0),
      );
      final int putts = (seq?.length ?? 0) * 2;
      hitsByPlayer[uid] = (hitsByPlayer[uid] ?? 0) + hits;
      puttsByPlayer[uid] = (puttsByPlayer[uid] ?? 0) + putts;
    }

    roundsSoFar.forEach((roundIdx, list) {
      if (roundIdx < currentRoundIndex) {
        for (final m in list) {
          addSeqStats(m.player1);
          addSeqStats(m.player2);
        }
      }
    });

    double pctFor(String? uid) {
      if (uid == null || uid.isEmpty || uid == 'BYE') return 1.0;
      final int hits = hitsByPlayer[uid] ?? 0;
      final int putts = puttsByPlayer[uid] ?? 0;
      if (putts <= 0) {
        return 1.0; // no history → treat as perfect to place later
      }
      return hits / putts;
    }

    double scoreForMatch(CornholeMatch m) {
      final String? uid1 = m.player1['uid']?.toString();
      final String? uid2 = m.player2['uid']?.toString();
      if (uid1 == 'BYE') return pctFor(uid2);
      if (uid2 == 'BYE') return pctFor(uid1);
      return (pctFor(uid1) + pctFor(uid2)) / 2;
    }

    final List<CornholeMatch> sorted = List<CornholeMatch>.from(matches)
      ..sort((a, b) {
        final double sA = scoreForMatch(a);
        final double sB = scoreForMatch(b);
        if (sA != sB) return sA.compareTo(sB); // lowest avg pct first
        return CornholeMatch.compareByNumberThenId(a, b);
      });

    // Assign numbers: non-walkovers first, walkovers last.
    final List<CornholeMatch> nonWalk = [];
    final List<CornholeMatch> walks = [];
    for (final m in sorted) {
      final String? p1 = m.player1['uid']?.toString();
      final String? p2 = m.player2['uid']?.toString();
      if (p1 == 'BYE' || p2 == 'BYE') {
        walks.add(m);
      } else {
        nonWalk.add(m);
      }
    }

    int num = 1;
    for (final m in nonWalk) {
      m.number = num++;
    }
    for (final m in walks) {
      m.number = num++;

      // Backward compatibility: mark the real player as winner for BYE matches.
      final String? p1 = m.player1['uid']?.toString();
      final String? p2 = m.player2['uid']?.toString();
      if (p1 == 'BYE' && p2 != null && p2.isNotEmpty) {
        m.player2['winner'] = true;
        m.player1['winner'] = false;
        m.player2['score'] = m.player2['score'] ?? 0;
        m.player1['score'] = m.player1['score'] ?? 0;
      } else if (p2 == 'BYE' && p1 != null && p1.isNotEmpty) {
        m.player1['winner'] = true;
        m.player2['winner'] = false;
        m.player1['score'] = m.player1['score'] ?? 0;
        m.player2['score'] = m.player2['score'] ?? 0;
      }
    }

    matches
      ..clear()
      ..addAll(sorted..sort(CornholeMatch.compareByNumberThenId));
  }

  CornholeMatch? activeMatchForPlayer({
    required Map<int, List<CornholeMatch>> matchesPerRound,
    required String uid,
    required int roundNumber,
  }) {
    final roundIndex = roundNumber - 1;
    final matches = matchesPerRound[roundIndex];
    if (matches == null) return null;
    for (final m in matches) {
      if (m.finished ?? false) continue;
      final p1 = m.player1['uid'];
      final p2 = m.player2['uid'];
      if (p1 == uid || p2 == uid) return m;
      final members1 = m.player1['members'];
      final members2 = m.player2['members'];
      if (_hasMemberUid(members1, uid) || _hasMemberUid(members2, uid)) {
        return m;
      }
    }
    return null;
  }

  bool hasWalkover({
    required Map<int, List<CornholeMatch>> matchesPerRound,
    required int roundIndex,
    required String playerUid,
  }) {
    final list = matchesPerRound[roundIndex];
    if (list == null) return false;
    for (final m in list) {
      final String p1 = m.player1['uid']?.toString() ?? '';
      final String p2 = m.player2['uid']?.toString() ?? '';
      if ((p1 == playerUid && p2 == 'BYE') ||
          (p2 == playerUid && p1 == 'BYE')) {
        return true;
      }
      final members1 = m.player1['members'];
      final members2 = m.player2['members'];
      if ((_hasMemberUid(members1, playerUid) && p2 == 'BYE') ||
          (_hasMemberUid(members2, playerUid) && p1 == 'BYE')) {
        return true;
      }
    }
    return false;
  }

  bool _hasMemberUid(dynamic members, String uid) {
    if (members is! List) return false;
    for (final m in members) {
      if (m is Map && m['uid']?.toString() == uid) return true;
    }
    return false;
  }

  bool roundFinished({
    required Map<int, List<CornholeMatch>> matchesPerRound,
    required int roundIndex,
  }) {
    final matches = matchesPerRound[roundIndex];
    if (matches == null || matches.isEmpty) return false;
    return matches.every((m) => m.finished ?? false);
  }

  Future<void> clearRoundOnServer({
    required int roundNumber,
    required List<LeaguePlayer> checkedInPlayers,
  }) async {
    final updates = <String, Object?>{'matches/$roundNumber': null};
    for (final p in checkedInPlayers) {
      final id = p.uid;
      if (id == null) continue;
      updates['_players/$id/matches/$roundNumber'] = null;
    }
    await eventRef.update(updates);
  }
}
