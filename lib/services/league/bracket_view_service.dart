import 'package:dgputt/utils/map_utils.dart';

enum BracketSummarySort { position, hitPct }

class BracketViewService {
  static String stageLabelFull(int roundIndex, int totalRounds) {
    final int roundsFromEnd = totalRounds - roundIndex;
    switch (roundsFromEnd) {
      case 1:
        return 'Final';
      case 2:
        return 'Semifinals';
      case 3:
        return 'Quarterfinals';
      case 4:
        return 'Round of 16';
      case 5:
        return 'Round of 32';
      default:
        return 'Round ${roundIndex + 1}';
    }
  }

  static String stageLabelShort(int roundIndex, int totalRounds) {
    final int roundsFromEnd = totalRounds - roundIndex;
    switch (roundsFromEnd) {
      case 1:
        return 'Final';
      case 2:
        return 'Semi';
      case 3:
        return 'Quarter';
      case 4:
        return 'R16';
      case 5:
        return 'R32';
      default:
        return 'R${roundIndex + 1}';
    }
  }

  static String stageCode(int roundIndex, int totalRounds) {
    final int roundsFromEnd = totalRounds - roundIndex;
    switch (roundsFromEnd) {
      case 1:
        return 'F';
      case 2:
        return 'SF';
      case 3:
        return 'QF';
      case 4:
        return 'R16';
      case 5:
        return 'R32';
      default:
        return 'R${roundIndex + 1}';
    }
  }

  static Map<String, dynamic> _readMap(dynamic node) {
    if (node is! Map) return <String, dynamic>{};
    return convertKeysToStrings(Map<dynamic, dynamic>.from(node));
  }

  static List<int> _roundIndexes(dynamic root) {
    if (root is List) {
      return List<int>.generate(
        root.length,
        (i) => i,
      ).where((i) => root[i] != null).toList();
    }
    if (root is Map) {
      final Map<String, dynamic> m = _readMap(root);
      final List<int> idx =
          m.keys
              .map((k) => int.tryParse(k.toString()))
              .whereType<int>()
              .toList()
            ..sort();
      return idx;
    }
    return const <int>[];
  }

  static dynamic _roundRawAt(dynamic root, int roundIndex) {
    if (root is List) {
      if (roundIndex < 0 || roundIndex >= root.length) return null;
      return root[roundIndex];
    }
    if (root is Map) {
      final Map<String, dynamic> m = _readMap(root);
      return m['$roundIndex'];
    }
    return null;
  }

  static List<Map<String, dynamic>> parseRounds(dynamic rawMatches) {
    final List<Map<String, dynamic>> rounds = [];
    final List<int> roundIndexes = _roundIndexes(rawMatches);
    final int totalRounds = roundIndexes.length;
    for (final int roundIndex in roundIndexes) {
      final dynamic rawRound = _roundRawAt(rawMatches, roundIndex);
      final Map<String, dynamic> matchMap = _readMap(rawRound);
      if (matchMap.isEmpty) continue;
      final List<Map<String, dynamic>> matches = [];
      for (final entry in matchMap.entries) {
        final Map<String, dynamic> mm = _readMap(entry.value);
        if (mm.isEmpty) continue;
        final Map<String, dynamic> p1 = _readMap(mm['player1']);
        final Map<String, dynamic> p2 = _readMap(mm['player2']);
        int sumInts(List<dynamic> values) =>
            values.fold<int>(0, (sum, v) => sum + (int.tryParse('$v') ?? 0));
        int attemptsFromMemberRows(List<dynamic> members) {
          int total = 0;
          for (final dynamic raw in members) {
            if (raw is! Map) continue;
            final List<dynamic> putts =
                (raw['puttsPerSequence'] as List?) ?? const [];
            if (putts.isNotEmpty) {
              total += sumInts(putts);
            } else {
              final List<dynamic> seq = (raw['sequences'] as List?) ?? const [];
              total += seq.length * 2;
            }
          }
          return total;
        }

        // A floating team keeps each member's own sequences under `members`
        // rather than on the side itself, since the team is gone after this
        // round. Cornhole's standings tally reads the same fallback; this one
        // used to only cover attempts, leaving hits at 0 for every floating
        // team and the summary's hit% reading as 0% for them.
        int hitsFromMemberRows(List<dynamic> members) {
          int total = 0;
          for (final dynamic raw in members) {
            if (raw is! Map) continue;
            final List<dynamic> seq = (raw['sequences'] as List?) ?? const [];
            total += seq.whereType<num>().fold<int>(
              0,
              (sum, v) => sum + v.toInt(),
            );
          }
          return total;
        }

        final List<dynamic> seqA = (p1['sequences'] as List?) ?? const [];
        final List<dynamic> seqB = (p2['sequences'] as List?) ?? const [];
        final List<dynamic> puttsA =
            (p1['puttsPerSequence'] as List?) ?? const [];
        final List<dynamic> puttsB =
            (p2['puttsPerSequence'] as List?) ?? const [];
        final List<dynamic> tieBreakSeqA =
            (p1['tieBreakSequences'] as List?) ?? const [];
        final List<dynamic> tieBreakSeqB =
            (p2['tieBreakSequences'] as List?) ?? const [];
        final List<dynamic> membersA = (p1['members'] as List?) ?? const [];
        final List<dynamic> membersB = (p2['members'] as List?) ?? const [];
        final String uid1 = p1['uid']?.toString() ?? '';
        final String uid2 = p2['uid']?.toString() ?? '';
        final bool p1Winner = p1['winner'] == true;
        final bool p2Winner = p2['winner'] == true;
        final int score1 = (p1['score'] as num?)?.toInt() ?? 0;
        final int score2 = (p2['score'] as num?)?.toInt() ?? 0;
        String? winnerId;
        if (p1Winner && uid1.isNotEmpty) {
          winnerId = uid1;
        } else if (p2Winner && uid2.isNotEmpty) {
          winnerId = uid2;
        } else if ((mm['finished'] == true) && score1 != score2) {
          winnerId = score1 > score2 ? uid1 : uid2;
        } else if (uid1 == 'BYE' && uid2.isNotEmpty && uid2 != 'BYE') {
          winnerId = uid2;
        } else if (uid2 == 'BYE' && uid1.isNotEmpty && uid1 != 'BYE') {
          winnerId = uid1;
        }
        final bool isBye = uid1 == 'BYE' || uid2 == 'BYE';
        final String status = (mm['finished'] == true)
            ? (isBye ? 'bye' : 'done')
            : 'pending';
        matches.add(<String, dynamic>{
          'matchId': mm['id']?.toString() ?? entry.key,
          'humanShortId':
              mm['shortId']?.toString() ?? mm['code']?.toString() ?? '',
          'code': mm['shortId']?.toString() ?? '',
          'index': (mm['number'] as num?)?.toInt() != null
              ? ((mm['number'] as num).toInt() - 1)
              : null,
          'playerAId': uid1,
          'playerBId': uid2,
          'playerASlot': p1['displayName']?.toString() ?? '',
          'playerBSlot': p2['displayName']?.toString() ?? '',
          'sourceA': mm['sourceA']?.toString(),
          'sourceB': mm['sourceB']?.toString(),
          'scoreA': score1,
          'scoreB': score2,
          if (mm['ratingSummary'] is Map)
            'ratingSummary': _readMap(mm['ratingSummary']),
          'sequencesA': List<dynamic>.from(seqA),
          'sequencesB': List<dynamic>.from(seqB),
          'tieBreakSequencesA': List<dynamic>.from(tieBreakSeqA),
          'tieBreakSequencesB': List<dynamic>.from(tieBreakSeqB),
          // Putts and made-putt masks too: match rules (HORSE, Survival,
          // target score, Time) need them to show each side's result.
          'puttsPerSequenceA': List<dynamic>.from(puttsA),
          'puttsPerSequenceB': List<dynamic>.from(puttsB),
          'madePerSequenceA': (p1['madePerSequence'] as List?) ?? const [],
          'madePerSequenceB': (p2['madePerSequence'] as List?) ?? const [],
          'membersA': List<dynamic>.from(membersA),
          'membersB': List<dynamic>.from(membersB),
          // More than one member means a real doubles/floating-team side,
          // whose per-member rows carry the only individual breakdown. A
          // bracket side that is really a single player still carries a
          // `members` list of exactly one (the bracket is generated with a
          // placeholder entry for every side, singles included), but that
          // entry's `sequences` is never written to again once the match
          // starts - the real scores go to the side's own top-level
          // `sequences` instead. Treating "any members" as "use the member
          // rows" read that permanently-empty placeholder for singles and
          // reported 0 hits and 0 attempts for every one of them.
          'hitsA': membersA.length > 1
              ? hitsFromMemberRows(membersA)
              : seqA.whereType<num>().fold<int>(0, (sum, v) => sum + v.toInt()),
          'attemptsA': puttsA.isNotEmpty
              ? sumInts(puttsA)
              : (membersA.length > 1
                    ? attemptsFromMemberRows(membersA)
                    : seqA.length * 2),
          'hitsB': membersB.length > 1
              ? hitsFromMemberRows(membersB)
              : seqB.whereType<num>().fold<int>(0, (sum, v) => sum + v.toInt()),
          'attemptsB': puttsB.isNotEmpty
              ? sumInts(puttsB)
              : (membersB.length > 1
                    ? attemptsFromMemberRows(membersB)
                    : seqB.length * 2),
          'winnerId': winnerId,
          'status': status,
          'nextMatchId': mm['nextMatchId']?.toString(),
          'nextSlot': mm['nextSlot']?.toString(),
        });
      }
      rounds.add(<String, dynamic>{
        'index': roundIndex,
        'name': stageLabelFull(roundIndex, totalRounds),
        'shortName': stageLabelShort(roundIndex, totalRounds),
        'stageCode': stageCode(roundIndex, totalRounds),
        'matches': matches,
      });
    }
    return rounds;
  }

  static List<Map<String, dynamic>> computeSummaryRows(
    List<Map<String, dynamic>> rounds, {
    required BracketSummarySort sort,
  }) {
    final Map<String, Map<String, dynamic>> stats =
        <String, Map<String, dynamic>>{};

    void ensure(String uid, String name) {
      if (uid.isEmpty || uid == 'BYE') return;
      stats.putIfAbsent(
        uid,
        () => <String, dynamic>{
          'uid': uid,
          'name': name.isNotEmpty ? name : uid,
          'wins': 0,
          'hits': 0,
          'attempts': 0,
          'outStage': '',
          'outDepth': -1,
        },
      );
    }

    for (final round in rounds) {
      final int roundIndex = (round['index'] as num?)?.toInt() ?? 0;
      final String stage =
          round['stageCode']?.toString() ?? 'R${roundIndex + 1}';
      final List<dynamic> matches =
          round['matches'] as List<dynamic>? ?? const [];
      for (final dynamic raw in matches) {
        if (raw is! Map) continue;
        final Map<String, dynamic> m = Map<String, dynamic>.from(raw);
        final String uidA = m['playerAId']?.toString() ?? '';
        final String uidB = m['playerBId']?.toString() ?? '';
        ensure(uidA, m['playerASlot']?.toString() ?? uidA);
        ensure(uidB, m['playerBSlot']?.toString() ?? uidB);
        final bool realA = uidA.isNotEmpty && uidA != 'BYE';
        final bool realB = uidB.isNotEmpty && uidB != 'BYE';
        if (realA) {
          stats[uidA]!['hits'] =
              (stats[uidA]!['hits'] as int) +
              ((m['hitsA'] as num?)?.toInt() ?? 0);
          stats[uidA]!['attempts'] =
              (stats[uidA]!['attempts'] as int) +
              ((m['attemptsA'] as num?)?.toInt() ?? 0);
        }
        if (realB) {
          stats[uidB]!['hits'] =
              (stats[uidB]!['hits'] as int) +
              ((m['hitsB'] as num?)?.toInt() ?? 0);
          stats[uidB]!['attempts'] =
              (stats[uidB]!['attempts'] as int) +
              ((m['attemptsB'] as num?)?.toInt() ?? 0);
        }
        final String status = m['status']?.toString().toLowerCase() ?? '';
        final bool isFinished =
            status == 'done' || status == 'walkover' || status == 'bye';
        if (!isFinished) continue;
        final String winner = m['winnerId']?.toString() ?? '';
        if (winner.isNotEmpty && winner != 'BYE' && stats.containsKey(winner)) {
          stats[winner]!['wins'] = (stats[winner]!['wins'] as int) + 1;
        }
        if (realA && winner != uidA) {
          final int depth = roundIndex;
          if ((stats[uidA]!['outDepth'] as int) < depth) {
            stats[uidA]!['outDepth'] = depth;
            stats[uidA]!['outStage'] = stage;
          }
        }
        if (realB && winner != uidB) {
          final int depth = roundIndex;
          if ((stats[uidB]!['outDepth'] as int) < depth) {
            stats[uidB]!['outDepth'] = depth;
            stats[uidB]!['outStage'] = stage;
          }
        }
      }
    }

    if (rounds.isNotEmpty) {
      final Map<String, dynamic> finalRound = rounds.last;
      final List<dynamic> finalMatches =
          finalRound['matches'] as List<dynamic>? ?? const [];
      for (final dynamic raw in finalMatches) {
        if (raw is! Map) continue;
        final Map<String, dynamic> m = Map<String, dynamic>.from(raw);
        final String status = m['status']?.toString().toLowerCase() ?? '';
        final bool isFinished =
            status == 'done' || status == 'walkover' || status == 'bye';
        if (!isFinished) continue;
        final String winner = m['winnerId']?.toString() ?? '';
        if (winner.isNotEmpty && winner != 'BYE' && stats.containsKey(winner)) {
          stats[winner]!['outStage'] = 'F';
        }
      }
    }

    final List<Map<String, dynamic>> rows = stats.values.toList();
    double ratio(Map<String, dynamic> row) {
      final int hits = (row['hits'] as int?) ?? 0;
      final int attempts = (row['attempts'] as int?) ?? 0;
      return attempts > 0 ? (hits / attempts) : 0.0;
    }

    int positionCompare(Map<String, dynamic> a, Map<String, dynamic> b) {
      final int wA = (a['wins'] as int?) ?? 0;
      final int wB = (b['wins'] as int?) ?? 0;
      final double pA = ratio(a);
      final double pB = ratio(b);
      if (wA != wB) return wB.compareTo(wA);
      if (pA != pB) return pB.compareTo(pA);
      return (a['name']?.toString() ?? '').compareTo(
        b['name']?.toString() ?? '',
      );
    }

    rows.sort(positionCompare);

    final Map<String, int> basePositions = <String, int>{
      for (int i = 0; i < rows.length; i++) rows[i]['uid'].toString(): i + 1,
    };
    for (final row in rows) {
      row['position'] = basePositions[row['uid'].toString()] ?? 0;
    }

    if (sort == BracketSummarySort.hitPct) {
      rows.sort((a, b) {
        final int hitCmp = ratio(b).compareTo(ratio(a));
        if (hitCmp != 0) return hitCmp;
        final int posA = basePositions[a['uid'].toString()] ?? 0;
        final int posB = basePositions[b['uid'].toString()] ?? 0;
        return posA.compareTo(posB);
      });
    }

    return rows;
  }
}
