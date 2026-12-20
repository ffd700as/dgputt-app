import 'dart:convert';

import 'package:dgputt/utils/cornhole_starter.dart';
import 'package:firebase_database/firebase_database.dart';

class BracketWinnerPropagationService {
  BracketWinnerPropagationService({required this.eventRef, this.logger});

  final DatabaseReference eventRef;
  final void Function(String message)? logger;

  void _log(String msg) {
    if (logger != null) logger!(msg);
  }

  Map<String, dynamic> _normalizeMemberForNextMatch(dynamic raw) {
    if (raw is! Map) return <String, dynamic>{};
    final Map<String, dynamic> m = Map<String, dynamic>.from(raw);
    return <String, dynamic>{
      'uid': m['uid']?.toString() ?? '',
      'displayName': m['displayName']?.toString() ?? '',
      'sequences': <int>[],
      'tieBreakSequences': <int>[],
      'score': 0,
      'winner': false,
    };
  }

  Map<String, dynamic> _toMap(dynamic node) {
    if (node is Map) return Map<String, dynamic>.from(node);
    if (node is List) {
      final Map<String, dynamic> out = <String, dynamic>{};
      for (int i = 0; i < node.length; i++) {
        if (node[i] != null) out['$i'] = node[i];
      }
      return out;
    }
    return <String, dynamic>{};
  }

  bool _hasScores(dynamic side) {
    final Map<String, dynamic> s = _toMap(side);
    bool entered(dynamic raw) => raw is List && raw.isNotEmpty;
    return entered(s['sequences']) ||
        entered(s['puttsPerSequence']) ||
        entered(s['tieBreakPuttsPerSequence']);
  }

  dynamic _getByKey(dynamic node, String key) {
    if (node is Map) return node[key];
    if (node is List) {
      final int? idx = int.tryParse(key);
      if (idx != null && idx >= 0 && idx < node.length) return node[idx];
    }
    return null;
  }

  Future<String?> resolveRoundMatchKey({
    required int roundIndex,
    required String matchId,
    String? shortId,
  }) async {
    if (matchId.isEmpty && (shortId == null || shortId.isEmpty)) return null;
    final DataSnapshot roundSnap = await eventRef
        .child('matches')
        .child('$roundIndex')
        .get();
    if (!roundSnap.exists) return matchId.isNotEmpty ? matchId : null;
    final Map<String, dynamic> roundMap = _toMap(roundSnap.value);
    if (roundMap.isEmpty) return matchId.isNotEmpty ? matchId : null;

    final List<String> candidates = [];
    for (final entry in roundMap.entries) {
      if (entry.value is! Map) continue;
      final Map<String, dynamic> mm = Map<String, dynamic>.from(entry.value);
      final String id = mm['id']?.toString() ?? '';
      final String sid = mm['shortId']?.toString() ?? '';
      if (matchId.isNotEmpty && (id == matchId || entry.key == matchId)) {
        candidates.add(entry.key);
      } else if ((shortId ?? '').isNotEmpty && sid == shortId) {
        candidates.add(entry.key);
      }
    }
    if (candidates.isNotEmpty) {
      for (final key in candidates) {
        final dynamic raw = roundMap[key];
        if (raw is! Map) continue;
        final Map<String, dynamic> mm = Map<String, dynamic>.from(raw);
        final String nx = mm['nextMatchId']?.toString() ?? '';
        final String nxc = mm['nextMatchCode']?.toString() ?? '';
        if (nx.isNotEmpty || nxc.isNotEmpty) return key;
      }
      return candidates.first;
    }
    return matchId.isNotEmpty ? matchId : null;
  }

  /// [keepStarted] leaves a next match alone when the winner is already in it
  /// and play has begun, so confirming a match again can't wipe its scores.
  Future<void> propagateWinnerToNextMatch({
    required int roundIndex,
    required String currentMatchKey,
    required String currentMatchId,
    required String? currentShortId,
    required String winnerUid,
    required String winnerName,
    required List<Map<String, dynamic>> winnerMembers,
    bool keepStarted = false,
  }) async {
    if (winnerUid.isEmpty || winnerUid == 'BYE') return;
    if (currentMatchKey.isEmpty) return;

    final DataSnapshot currentSnap = await eventRef
        .child('matches')
        .child('$roundIndex')
        .child(currentMatchKey)
        .get();

    Map<String, dynamic>? current;
    if (currentSnap.value is Map) {
      final Map<String, dynamic> snapMap = Map<String, dynamic>.from(
        currentSnap.value as Map,
      );
      if (snapMap.containsKey('matches') && !snapMap.containsKey('player1')) {
        final dynamic matchesNode = snapMap['matches'];
        final dynamic roundNode = _getByKey(matchesNode, '$roundIndex');
        final dynamic rowNode = _getByKey(roundNode, currentMatchKey);
        if (rowNode is Map) {
          current = Map<String, dynamic>.from(rowNode);
        }
      } else {
        current = snapMap;
      }
    } else {
      _log('current snapshot raw=${jsonEncode(currentSnap.value)}');
    }
    if (!currentSnap.exists || current == null) {
      _log('current match snapshot missing/non-map');
      return;
    }

    String resolvedNextId = current['nextMatchId']?.toString() ?? '';
    String resolvedNextCode = current['nextMatchCode']?.toString() ?? '';
    String resolvedNextSlot = (current['nextSlot']?.toString() ?? '')
        .trim()
        .toUpperCase();

    if (resolvedNextId.isEmpty && resolvedNextCode.isEmpty) {
      final DataSnapshot allSnap = await eventRef.child('matches').get();
      if (allSnap.exists) {
        final Map<String, dynamic> rounds = _toMap(allSnap.value);

        for (final round in rounds.entries) {
          final Map<String, dynamic> roundMap = _toMap(round.value);
          if (roundMap.isEmpty) continue;
          for (final entry in roundMap.entries) {
            if (entry.value is! Map) continue;
            final Map<String, dynamic> mm = Map<String, dynamic>.from(
              entry.value as Map,
            );
            final String id = mm['id']?.toString() ?? '';
            final String sid = mm['shortId']?.toString() ?? '';
            final bool same =
                entry.key == currentMatchKey ||
                (currentMatchId.isNotEmpty &&
                    (entry.key == currentMatchId || id == currentMatchId)) ||
                ((currentShortId ?? '').isNotEmpty && sid == currentShortId);
            if (!same) continue;
            final String nx = mm['nextMatchId']?.toString() ?? '';
            final String nxc = mm['nextMatchCode']?.toString() ?? '';
            if (nx.isEmpty && nxc.isEmpty) continue;
            resolvedNextId = nx;
            resolvedNextCode = nxc;
            resolvedNextSlot = (mm['nextSlot']?.toString() ?? 'A')
                .trim()
                .toUpperCase();
            break;
          }
          if (resolvedNextId.isNotEmpty || resolvedNextCode.isNotEmpty) break;
        }

        if (resolvedNextId.isEmpty && resolvedNextCode.isEmpty) {
          for (final round in rounds.entries) {
            final Map<String, dynamic> roundMap = _toMap(round.value);
            if (roundMap.isEmpty) continue;
            for (final entry in roundMap.entries) {
              if (entry.value is! Map) continue;
              final Map<String, dynamic> mm = Map<String, dynamic>.from(
                entry.value as Map,
              );
              final String id = mm['id']?.toString() ?? entry.key;
              final String sid = mm['shortId']?.toString() ?? '';
              final String winnerOfA = mm['winnerOfA']?.toString() ?? '';
              final String winnerOfB = mm['winnerOfB']?.toString() ?? '';
              final String sourceA = mm['sourceA']?.toString() ?? '';
              final String sourceB = mm['sourceB']?.toString() ?? '';
              final bool hitsA =
                  (currentMatchId.isNotEmpty && winnerOfA == currentMatchId) ||
                  ((currentShortId ?? '').isNotEmpty &&
                      sourceA == currentShortId);
              final bool hitsB =
                  (currentMatchId.isNotEmpty && winnerOfB == currentMatchId) ||
                  ((currentShortId ?? '').isNotEmpty &&
                      sourceB == currentShortId);
              if (!hitsA && !hitsB) continue;
              resolvedNextId = id;
              resolvedNextCode = sid;
              resolvedNextSlot = hitsA ? 'A' : 'B';
              break;
            }
            if (resolvedNextId.isNotEmpty || resolvedNextCode.isNotEmpty) break;
          }
        }
      }
    }

    if (resolvedNextId.isEmpty && resolvedNextCode.isEmpty) {
      String? effectiveShort = currentShortId?.trim();
      if (effectiveShort == null || effectiveShort.isEmpty) {
        final RegExpMatch? m = RegExp(
          r'^m-([A-Z])0*([0-9]+)$',
          caseSensitive: false,
        ).firstMatch(currentMatchId.trim());
        if (m != null) {
          final String letter = (m.group(1) ?? '').toUpperCase();
          final int? number = int.tryParse(m.group(2) ?? '');
          if (letter.isNotEmpty && number != null && number > 0) {
            effectiveShort = '$letter$number';
          }
        }
      }
      if (effectiveShort != null && effectiveShort.isNotEmpty) {
        final RegExpMatch? m = RegExp(
          r'^([A-Z])0*([0-9]+)$',
          caseSensitive: false,
        ).firstMatch(effectiveShort.toUpperCase());
        if (m != null) {
          final String letter = (m.group(1) ?? '').toUpperCase();
          final int? number = int.tryParse(m.group(2) ?? '');
          if (number != null && number > 0) {
            final String nextLetter = String.fromCharCode(
              letter.codeUnitAt(0) + 1,
            );
            final int nextNumber = ((number - 1) ~/ 2) + 1;
            resolvedNextCode = '$nextLetter$nextNumber';
            resolvedNextId =
                'm-$nextLetter${nextNumber.toString().padLeft(2, '0')}';
            resolvedNextSlot = number.isOdd ? 'A' : 'B';
          }
        }
      }
    }

    if (resolvedNextId.isEmpty && resolvedNextCode.isEmpty) return;

    final DataSnapshot matchesSnap = await eventRef.child('matches').get();
    if (!matchesSnap.exists) return;
    dynamic raw = matchesSnap.value;
    if (raw is Map && raw.containsKey('matches')) {
      raw = raw['matches'];
    }

    int? targetRoundIndex;
    String? targetKey;
    if (raw is List) {
      for (int r = 0; r < raw.length; r++) {
        final Map<String, dynamic> roundMap = _toMap(raw[r]);
        if (roundMap.isEmpty) continue;
        if (resolvedNextId.isNotEmpty && roundMap.containsKey(resolvedNextId)) {
          targetRoundIndex = r;
          targetKey = resolvedNextId;
          break;
        }
        for (final entry in roundMap.entries) {
          final Map<String, dynamic> mm = _toMap(entry.value);
          final String id = mm['id']?.toString() ?? '';
          final String sid = mm['shortId']?.toString() ?? '';
          if (resolvedNextId.isNotEmpty && id == resolvedNextId) {
            targetRoundIndex = r;
            targetKey = entry.key;
            break;
          }
          if (resolvedNextCode.isNotEmpty && sid == resolvedNextCode) {
            targetRoundIndex = r;
            targetKey = entry.key;
            break;
          }
        }
        if (targetRoundIndex != null) break;
      }
    } else if (raw is Map) {
      final Map<String, dynamic> roundsMap = _toMap(raw);
      for (final entry in roundsMap.entries) {
        final int? r = int.tryParse(entry.key);
        if (r == null) continue;
        final Map<String, dynamic> roundMap = _toMap(entry.value);
        if (resolvedNextId.isNotEmpty && roundMap.containsKey(resolvedNextId)) {
          targetRoundIndex = r;
          targetKey = resolvedNextId;
          break;
        }
        for (final row in roundMap.entries) {
          final Map<String, dynamic> mm = _toMap(row.value);
          final String id = mm['id']?.toString() ?? '';
          final String sid = mm['shortId']?.toString() ?? '';
          if (resolvedNextId.isNotEmpty && id == resolvedNextId) {
            targetRoundIndex = r;
            targetKey = row.key;
            break;
          }
          if (resolvedNextCode.isNotEmpty && sid == resolvedNextCode) {
            targetRoundIndex = r;
            targetKey = row.key;
            break;
          }
        }
        if (targetRoundIndex != null) break;
      }
    }
    if (targetRoundIndex == null || targetKey == null) return;

    final List<Map<String, dynamic>> normalizedMembers = winnerMembers
        .map(_normalizeMemberForNextMatch)
        .where((m) => (m['uid']?.toString() ?? '').isNotEmpty)
        .toList();

    final Map<String, dynamic> sidePayload = <String, dynamic>{
      'uid': winnerUid,
      'displayName': winnerName,
      'sequences': <int>[],
      'tieBreakSequences': <int>[],
      'score': 0,
      'winner': false,
      'members': normalizedMembers.isNotEmpty
          ? normalizedMembers
          : <Map<String, dynamic>>[
              <String, dynamic>{
                'uid': winnerUid,
                'displayName': winnerName,
                'sequences': <int>[],
                'tieBreakSequences': <int>[],
                'score': 0,
                'winner': false,
              },
            ],
    };

    final String sidePath = resolvedNextSlot == 'A' ? 'player1' : 'player2';
    final String otherSidePath = sidePath == 'player1' ? 'player2' : 'player1';
    final DatabaseReference targetRef = eventRef
        .child('matches')
        .child('$targetRoundIndex')
        .child(targetKey);
    if (keepStarted) {
      final Map<String, dynamic> target = _toMap((await targetRef.get()).value);
      final bool alreadyIn =
          _toMap(target[sidePath])['uid']?.toString() == winnerUid;
      if (alreadyIn &&
          (target['finished'] == true ||
              _hasScores(target['player1']) ||
              _hasScores(target['player2']))) {
        return;
      }
    }
    await targetRef.child(sidePath).set(sidePayload);
    // The opponent may have started already: a corrected result swaps only
    // the player who goes through.
    await targetRef.child(otherSidePath).update({'winner': false});
    await targetRef.update({'finished': false, 'started': true});

    // Both sides known and no starter yet: flip the coin.
    final DataSnapshot matchSnap = await targetRef.get();
    final Object? matchValue = matchSnap.value;
    if (matchValue is Map &&
        (matchValue['starterUid']?.toString() ?? '').isEmpty) {
      final String? starter = flipCornholeStarter(
        (matchValue['player1'] as Map?)?['uid']?.toString(),
        (matchValue['player2'] as Map?)?['uid']?.toString(),
      );
      if (starter != null) await targetRef.update({'starterUid': starter});
    }
  }
}
