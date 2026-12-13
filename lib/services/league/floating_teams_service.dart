// lib/services/league/floating_teams_service.dart

import 'dart:math';

import 'package:dgputt/models/cornhole_models.dart';
import 'package:dgputt/models/league_models.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:dgputt/utils/cornhole_starter.dart';

/// One team as drawn for a single round of a floating-teams event.
///
/// Holds one or two players. A one-player team happens when an odd number is
/// checked in, and it plays a full pair that round. It also happens when a
/// pair would otherwise have been left without an opponent: the two players
/// then play each other as one-player teams instead of sitting out.
class FloatingTeam {
  const FloatingTeam(this.members);

  final List<LeaguePlayer> members;

  bool get isSolo => members.length == 1;

  List<String> get memberUids => <String>[
    for (final LeaguePlayer m in members)
      if (m.uid != null) m.uid!,
  ];

  /// "Erlend & Jonathan", or just the name where the team is a lone player.
  ///
  /// Floating teams are never named, so this is all a match or a result card
  /// ever shows for them.
  String get label => members
      .map((m) => (m.displayName ?? m.uid ?? 'Player').trim())
      .where((n) => n.isNotEmpty)
      .join(' & ');
}

/// A round's draw: the teams, and whether it had to start a fresh cycle.
class FloatingTeamsDraw {
  const FloatingTeamsDraw({
    required this.teams,
    required this.cycleReset,
    this.fixedMatchups = const <List<int>>[],
  });

  final List<FloatingTeam> teams;

  /// Pairs of indexes into [teams] that must meet, being two players split off
  /// a pair so that nobody gets a walkover. Empty when the teams came out even.
  final List<List<int>> fixedMatchups;

  /// True where every available player had already partnered every other one,
  /// so the partner history was spent and the draw began a new cycle.
  final bool cycleReset;
}

/// Draws fresh teams every round for a floating-teams cornhole event, then
/// pairs those teams into matches.
///
/// Two histories drive it, both read back off the matches already generated so
/// they survive a reload or a change of admin device: who has partnered whom,
/// and who has faced whom. The draw minimises repeats of the first, the match
/// pairing minimises repeats of the second. Neither is ever a hard block: when
/// no unrepeated option is left the cheapest repeat is taken, which is what
/// starts the next cycle.
class FloatingTeamsService {
  /// Everything but [generateRound] is pure, so a draw can be worked out
  /// without a database behind it.
  FloatingTeamsService({
    this.eventRef,
    this.players = const <LeaguePlayer>[],
    Random? rng,
  }) : _rng = rng ?? Random();

  /// Required by [generateRound], which is the only method that writes.
  final DatabaseReference? eventRef;

  /// The event's full roster, used to clear teams off players who are not in
  /// this round's draw.
  final List<LeaguePlayer> players;

  final Random _rng;

  /// Exact matching is a bitmask DP over the entrants, so it is only run while
  /// the state space stays small. Above this a randomised greedy takes over.
  static const int _exactMatchingLimit = 18;

  static const int _greedyRestarts = 400;

  static String pairKey(String a, String b) {
    return (a.compareTo(b) <= 0) ? '$a|$b' : '$b|$a';
  }

  /// Member uids on one side of a match, falling back to the side's own uid
  /// where no member list was written (a singles-shaped side).
  static List<String> _sideMemberUids(Map<String, dynamic> side) {
    final Object? raw = side['members'];
    if (raw is List) {
      final List<String> uids = <String>[
        for (final Object? m in raw)
          if (m is Map && m['uid'] != null) m['uid'].toString(),
      ];
      if (uids.isNotEmpty) return uids;
    }
    final String uid = side['uid']?.toString() ?? '';
    if (uid.isEmpty || uid == 'BYE') return const <String>[];
    return <String>[uid];
  }

  /// How many times each pair of players has been drawn as partners.
  static Map<String, int> partnerHistory(
    Map<int, List<CornholeMatch>> matchesPerRound, {
    int? excludeRound,
  }) {
    final Map<String, int> counts = <String, int>{};
    _forEachMatch(matchesPerRound, excludeRound, (match) {
      for (final Map<String, dynamic> side in <Map<String, dynamic>>[
        match.player1,
        match.player2,
      ]) {
        final List<String> uids = _sideMemberUids(side);
        for (int i = 0; i < uids.length; i++) {
          for (int j = i + 1; j < uids.length; j++) {
            final String key = pairKey(uids[i], uids[j]);
            counts[key] = (counts[key] ?? 0) + 1;
          }
        }
      }
    });
    return counts;
  }

  /// How many times each pair of players has met on opposing sides.
  static Map<String, int> opponentHistory(
    Map<int, List<CornholeMatch>> matchesPerRound, {
    int? excludeRound,
  }) {
    final Map<String, int> counts = <String, int>{};
    _forEachMatch(matchesPerRound, excludeRound, (match) {
      final List<String> a = _sideMemberUids(match.player1);
      final List<String> b = _sideMemberUids(match.player2);
      for (final String x in a) {
        for (final String y in b) {
          final String key = pairKey(x, y);
          counts[key] = (counts[key] ?? 0) + 1;
        }
      }
    });
    return counts;
  }

  /// How many times each player has played a round as a lone entrant.
  ///
  /// A bye is not one. The side facing a BYE is a side of one whenever the
  /// roster is odd and the lone player drew the rest, and counting that as
  /// soloing recorded a player as having played 1-v-2 for a round they did
  /// not play at all. [_leastSoloed] then passed them over for the next real
  /// solo slot, so a bye quietly bought exemption from the thing byes are not
  /// meant to affect. Resting is counted by [byeHistory] alone.
  static Map<String, int> soloHistory(
    Map<int, List<CornholeMatch>> matchesPerRound, {
    int? excludeRound,
  }) {
    final Map<String, int> counts = <String, int>{};
    _forEachMatch(matchesPerRound, excludeRound, (match) {
      if (_isBye(match)) return;
      for (final Map<String, dynamic> side in <Map<String, dynamic>>[
        match.player1,
        match.player2,
      ]) {
        final List<String> uids = _sideMemberUids(side);
        if (uids.length != 1) continue;
        counts[uids.first] = (counts[uids.first] ?? 0) + 1;
      }
    });
    return counts;
  }

  /// Whether [match] is a bye rather than a game anyone played.
  static bool _isBye(CornholeMatch match) {
    return match.player1['uid']?.toString() == 'BYE' ||
        match.player2['uid']?.toString() == 'BYE';
  }

  /// How many times each player has sat out a round on a bye.
  static Map<String, int> byeHistory(
    Map<int, List<CornholeMatch>> matchesPerRound, {
    int? excludeRound,
  }) {
    final Map<String, int> counts = <String, int>{};
    _forEachMatch(matchesPerRound, excludeRound, (match) {
      final bool p1Bye = match.player1['uid']?.toString() == 'BYE';
      if (!p1Bye && match.player2['uid']?.toString() != 'BYE') return;
      final List<String> resting = _sideMemberUids(
        p1Bye ? match.player2 : match.player1,
      );
      for (final String uid in resting) {
        counts[uid] = (counts[uid] ?? 0) + 1;
      }
    });
    return counts;
  }

  static void _forEachMatch(
    Map<int, List<CornholeMatch>> matchesPerRound,
    int? excludeRound,
    void Function(CornholeMatch match) visit,
  ) {
    for (final MapEntry<int, List<CornholeMatch>> entry
        in matchesPerRound.entries) {
      if (excludeRound != null && entry.key == excludeRound) continue;
      for (final CornholeMatch match in entry.value) {
        visit(match);
      }
    }
  }

  /// Draws this round's teams from [available].
  ///
  /// Pairs come first, and there is one lone player only where an odd number
  /// is available, taken from whoever has been alone least often. If that
  /// leaves an odd number of teams, one pair is split into two lone players who
  /// face each other, so no one is given a walkover. The draw
  /// minimises repeated partnerships, so nobody partners the same player twice
  /// until every combination among the available players has been used.
  FloatingTeamsDraw drawTeams({
    required List<LeaguePlayer> available,
    required Map<String, int> partnerCounts,
    required Map<String, int> soloCounts,
  }) {
    final List<LeaguePlayer> roster = <LeaguePlayer>[
      for (final LeaguePlayer p in available)
        if (p.uid != null && p.uid!.trim().isNotEmpty) p,
    ]..shuffle(_rng);

    if (roster.isEmpty) {
      return const FloatingTeamsDraw(
        teams: <FloatingTeam>[],
        cycleReset: false,
      );
    }
    if (roster.length == 1) {
      return FloatingTeamsDraw(
        teams: <FloatingTeam>[
          FloatingTeam(<LeaguePlayer>[roster.first]),
        ],
        cycleReset: false,
      );
    }

    final List<FloatingTeam> teams = <FloatingTeam>[];
    List<LeaguePlayer> pairable = roster;

    if (roster.length.isOdd) {
      final LeaguePlayer solo = _leastSoloed(roster, soloCounts);
      teams.add(FloatingTeam(<LeaguePlayer>[solo]));
      pairable = <LeaguePlayer>[
        for (final LeaguePlayer p in roster)
          if (p.uid != solo.uid) p,
      ];
    }

    // Every available player having partnered every other one is what spends a
    // cycle, and is read before the draw so the reset is reported on the round
    // that actually had to repeat.
    final bool cycleReset = _allCombinationsUsed(pairable, partnerCounts);

    final List<List<int>> cost = _costMatrix(
      pairable.length,
      (i, j) => partnerCounts[pairKey(pairable[i].uid!, pairable[j].uid!)] ?? 0,
    );

    for (final List<int> pair in _minCostMatching(pairable.length, cost)) {
      teams.add(
        FloatingTeam(<LeaguePlayer>[pairable[pair[0]], pairable[pair[1]]]),
      );
    }

    // An odd number of teams leaves one without an opponent, a walkover. Where
    // there is a pair to spare, split it into two one-player teams who play
    // each other instead, so the whole field plays.
    List<String>? splitUids;
    if (teams.length.isOdd && teams.length > 1) {
      splitUids = _splitOnePair(teams, partnerCounts, soloCounts);
    }

    teams.shuffle(_rng);

    final List<List<int>> fixed = <List<int>>[];
    if (splitUids != null) {
      final int a = teams.indexWhere(
        (t) => t.memberUids.first == splitUids![0],
      );
      final int b = teams.indexWhere(
        (t) => t.memberUids.first == splitUids![1],
      );
      if (a >= 0 && b >= 0) fixed.add(<int>[a, b]);
    }
    return FloatingTeamsDraw(
      teams: teams,
      cycleReset: cycleReset,
      fixedMatchups: fixed,
    );
  }

  /// Replaces one pair in [teams] with its two players as one-player teams, and
  /// returns their uids, or null when every team is already a lone player.
  ///
  /// The pair chosen is the one whose players have been alone least, so being
  /// split off is shared round to round, and among those the one that has
  /// partnered most, since a split spends no partnership.
  List<String>? _splitOnePair(
    List<FloatingTeam> teams,
    Map<String, int> partnerCounts,
    Map<String, int> soloCounts,
  ) {
    int pick = -1;
    int pickSolo = 0;
    int pickPartner = 0;
    for (int i = 0; i < teams.length; i++) {
      final List<String> uids = teams[i].memberUids;
      if (uids.length != 2) continue;
      final int solo = (soloCounts[uids[0]] ?? 0) + (soloCounts[uids[1]] ?? 0);
      final int partner = partnerCounts[pairKey(uids[0], uids[1])] ?? 0;
      final bool better =
          pick < 0 ||
          solo < pickSolo ||
          (solo == pickSolo && partner > pickPartner);
      if (better) {
        pick = i;
        pickSolo = solo;
        pickPartner = partner;
      }
    }
    if (pick < 0) return null;

    final FloatingTeam pair = teams.removeAt(pick);
    for (final LeaguePlayer m in pair.members) {
      teams.add(FloatingTeam(<LeaguePlayer>[m]));
    }
    return pair.memberUids;
  }

  /// Pairs this round's teams into matches, preferring opponents whose players
  /// have met least often. Where the team count is odd the bye falls to the
  /// team whose players have rested least.
  ///
  /// Each entry is a pair of indexes into [teams]; a `-1` means a bye.
  List<List<int>> pairTeamsIntoMatches({
    required List<FloatingTeam> teams,
    required Map<String, int> opponentCounts,
    required Map<String, int> byeCounts,
    List<List<int>> fixed = const <List<int>>[],
  }) {
    if (teams.length < 2) return const <List<int>>[];

    // Fixed matchups are settled first and the rest are paired around them.
    if (fixed.isNotEmpty) {
      final Set<int> settled = <int>{for (final List<int> f in fixed) ...f};
      final List<int> pool = <int>[
        for (int i = 0; i < teams.length; i++)
          if (!settled.contains(i)) i,
      ];
      final List<List<int>> rest = pairTeamsIntoMatches(
        teams: <FloatingTeam>[for (final int i in pool) teams[i]],
        opponentCounts: opponentCounts,
        byeCounts: byeCounts,
      );
      return <List<int>>[
        ...fixed,
        for (final List<int> m in rest)
          <int>[m[0] < 0 ? -1 : pool[m[0]], m[1] < 0 ? -1 : pool[m[1]]],
      ];
    }

    final int t = teams.length;
    final bool needsBye = t.isOdd;
    final int n = needsBye ? t + 1 : t;
    final int byeIndex = needsBye ? t : -1;

    int encounters(int a, int b) {
      int total = 0;
      for (final String x in teams[a].memberUids) {
        for (final String y in teams[b].memberUids) {
          total += opponentCounts[pairKey(x, y)] ?? 0;
        }
      }
      return total;
    }

    int restCost(int team) {
      int total = 0;
      for (final String uid in teams[team].memberUids) {
        total += byeCounts[uid] ?? 0;
      }
      return total;
    }

    final List<List<int>> cost = _costMatrix(n, (i, j) {
      if (i == byeIndex) return restCost(j);
      if (j == byeIndex) return restCost(i);
      return encounters(i, j);
    });

    return <List<int>>[
      for (final List<int> pair in _minCostMatching(n, cost))
        <int>[
          pair[0] == byeIndex ? -1 : pair[0],
          pair[1] == byeIndex ? -1 : pair[1],
        ],
    ];
  }

  LeaguePlayer _leastSoloed(
    List<LeaguePlayer> roster,
    Map<String, int> soloCounts,
  ) {
    int best = -1;
    final List<LeaguePlayer> candidates = <LeaguePlayer>[];
    for (final LeaguePlayer p in roster) {
      final int count = soloCounts[p.uid!] ?? 0;
      if (best < 0 || count < best) {
        best = count;
        candidates
          ..clear()
          ..add(p);
      } else if (count == best) {
        candidates.add(p);
      }
    }
    return candidates[_rng.nextInt(candidates.length)];
  }

  bool _allCombinationsUsed(
    List<LeaguePlayer> pairable,
    Map<String, int> partnerCounts,
  ) {
    if (pairable.length < 2) return false;
    for (int i = 0; i < pairable.length; i++) {
      for (int j = i + 1; j < pairable.length; j++) {
        final String key = pairKey(pairable[i].uid!, pairable[j].uid!);
        if ((partnerCounts[key] ?? 0) == 0) return false;
      }
    }
    return true;
  }

  List<List<int>> _costMatrix(int n, int Function(int i, int j) valueFor) {
    return <List<int>>[
      for (int i = 0; i < n; i++)
        <int>[for (int j = 0; j < n; j++) i == j ? 0 : valueFor(i, j)],
    ];
  }

  /// A perfect matching of `0..n-1` with the lowest total cost.
  ///
  /// [n] is always even here. The entrants are already in random order by the
  /// time this runs, so ties break randomly rather than by seed position.
  List<List<int>> _minCostMatching(int n, List<List<int>> cost) {
    if (n < 2) return const <List<int>>[];
    if (n <= _exactMatchingLimit) return _exactMatching(n, cost);
    return _greedyMatching(n, cost);
  }

  List<List<int>> _exactMatching(int n, List<List<int>> cost) {
    final int full = 1 << n;
    final List<int> best = List<int>.filled(full, -1);
    final List<int> choice = List<int>.filled(full, -1);
    best[0] = 0;

    for (int mask = 1; mask < full; mask++) {
      // Odd populations are unreachable in a perfect matching.
      int first = -1;
      for (int i = 0; i < n; i++) {
        if ((mask & (1 << i)) != 0) {
          first = i;
          break;
        }
      }
      if (first < 0) continue;

      int bestCost = -1;
      int bestPartner = -1;
      for (int j = first + 1; j < n; j++) {
        if ((mask & (1 << j)) == 0) continue;
        final int rest = mask & ~(1 << first) & ~(1 << j);
        final int restCost = best[rest];
        if (restCost < 0) continue;
        final int total = restCost + cost[first][j];
        if (bestCost < 0 || total < bestCost) {
          bestCost = total;
          bestPartner = j;
        }
      }
      best[mask] = bestCost;
      choice[mask] = bestPartner;
    }

    final List<List<int>> pairs = <List<int>>[];
    int mask = full - 1;
    while (mask != 0) {
      int first = -1;
      for (int i = 0; i < n; i++) {
        if ((mask & (1 << i)) != 0) {
          first = i;
          break;
        }
      }
      final int partner = choice[mask];
      if (first < 0 || partner < 0) break;
      pairs.add(<int>[first, partner]);
      mask = mask & ~(1 << first) & ~(1 << partner);
    }
    return pairs;
  }

  /// Randomised greedy with restarts, for fields too large to solve exactly.
  List<List<int>> _greedyMatching(int n, List<List<int>> cost) {
    List<List<int>>? bestPairs;
    int bestTotal = -1;

    for (int attempt = 0; attempt < _greedyRestarts; attempt++) {
      final List<int> order = List<int>.generate(n, (i) => i)..shuffle(_rng);
      final List<bool> taken = List<bool>.filled(n, false);
      final List<List<int>> pairs = <List<int>>[];
      int total = 0;

      for (final int i in order) {
        if (taken[i]) continue;
        taken[i] = true;
        int pick = -1;
        int pickCost = -1;
        for (final int j in order) {
          if (taken[j]) continue;
          final int c = cost[i][j];
          if (pick < 0 || c < pickCost) {
            pick = j;
            pickCost = c;
          }
        }
        if (pick < 0) break;
        taken[pick] = true;
        pairs.add(<int>[i, pick]);
        total += pickCost;
      }

      if (bestTotal < 0 || total < bestTotal) {
        bestTotal = total;
        bestPairs = pairs;
        if (total == 0) break;
      }
    }

    return bestPairs ?? const <List<int>>[];
  }

  /// Draws the round's teams, writes them, and writes the round's matches.
  ///
  /// This is one step on purpose: a floating-teams event has no separate team
  /// setup for an admin to run, so creating the round is what forms the teams.
  Future<FloatingTeamsDraw> generateRound({
    required int roundNumber,
    required List<LeaguePlayer> availablePlayers,
    required Map<int, List<CornholeMatch>> matchesPerRound,
  }) async {
    final DatabaseReference? ref = eventRef;
    if (ref == null) {
      throw StateError('generateRound needs an event reference to write to.');
    }

    final FloatingTeamsDraw draw = drawTeams(
      available: availablePlayers,
      partnerCounts: partnerHistory(matchesPerRound, excludeRound: roundNumber),
      soloCounts: soloHistory(matchesPerRound, excludeRound: roundNumber),
    );

    final Map<String, dynamic> updates = <String, dynamic>{};
    final List<String> pairIds = <String>[];

    // Teams are never named and never reused, so each round writes fresh pair
    // nodes and repoints the players at them.
    final Set<String> drawnUids = <String>{};
    for (final FloatingTeam team in draw.teams) {
      final String? pairId = ref.child('_pairs').push().key;
      if (pairId == null) continue;
      pairIds.add(pairId);
      updates['_pairs/$pairId/round'] = roundNumber;
      updates['_pairs/$pairId/floating'] = true;
      updates['_pairs/$pairId/createdAt'] = DateTime.now().toIso8601String();
      for (final String uid in team.memberUids) {
        updates['_pairs/$pairId/members/$uid'] = true;
        updates['_players/$uid/pairId'] = pairId;
        drawnUids.add(uid);
      }
    }

    // Anyone not in this round's draw carries no team.
    for (final LeaguePlayer p in players) {
      final String? uid = p.uid;
      if (uid == null || uid.isEmpty || drawnUids.contains(uid)) continue;
      if (p.pairId == null || p.pairId!.isEmpty) continue;
      updates['_players/$uid/pairId'] = null;
    }

    _writeMatchUpdates(
      eventRef: ref,
      updates: updates,
      roundNumber: roundNumber,
      teams: draw.teams,
      pairIds: pairIds,
      fixedMatchups: draw.fixedMatchups,
      matchesPerRound: matchesPerRound,
    );

    if (updates.isNotEmpty) {
      await ref.update(updates);
    }
    return draw;
  }

  void _writeMatchUpdates({
    required DatabaseReference eventRef,
    required Map<String, dynamic> updates,
    required int roundNumber,
    required List<FloatingTeam> teams,
    required List<String> pairIds,
    required List<List<int>> fixedMatchups,
    required Map<int, List<CornholeMatch>> matchesPerRound,
  }) {
    if (teams.length < 2 || pairIds.length != teams.length) return;

    final List<List<int>> matchups = pairTeamsIntoMatches(
      teams: teams,
      opponentCounts: opponentHistory(
        matchesPerRound,
        excludeRound: roundNumber,
      ),
      byeCounts: byeHistory(matchesPerRound, excludeRound: roundNumber),
      fixed: fixedMatchups,
    );

    final DatabaseReference matchesRef = eventRef
        .child('matches')
        .child('$roundNumber');

    Map<String, dynamic> sidePayload(int index, {required bool winner}) {
      final FloatingTeam team = teams[index];
      return <String, dynamic>{
        'displayName': team.label,
        'uid': pairIds[index],
        'sequences': <dynamic>[],
        'score': 0,
        'winner': winner,
        'members': <Map<String, dynamic>>[
          for (final LeaguePlayer m in team.members)
            if (m.uid != null)
              <String, dynamic>{
                'uid': m.uid,
                'displayName': m.displayName ?? m.uid,
                'sequences': <dynamic>[],
              },
        ],
      };
    }

    void markMatch(int index, String matchId) {
      for (final String uid in teams[index].memberUids) {
        updates['_players/$uid/matches/$roundNumber/$matchId'] = true;
      }
    }

    void awardWin(int index) {
      for (final LeaguePlayer m in teams[index].members) {
        final String? uid = m.uid;
        if (uid == null) continue;
        updates['_players/$uid/wins'] = (m.totalScore ?? 0) + 1;
      }
    }

    int matchNumber = 0;
    for (final List<int> matchup in matchups) {
      final int a = matchup[0];
      final int b = matchup[1];
      final String? matchId = matchesRef.push().key;
      if (matchId == null) continue;
      matchNumber++;

      if (a < 0 || b < 0) {
        final int real = a < 0 ? b : a;
        if (real < 0) continue;
        final CornholeMatch byeMatch = CornholeMatch(
          id: matchId,
          number: matchNumber,
          player1: sidePayload(real, winner: true),
          player2: <String, dynamic>{
            'displayName': 'BYE',
            'uid': 'BYE',
            'sequences': <dynamic>[],
            'score': 0,
            'winner': false,
          },
          finished: true,
          started: true,
          startingMemberOffset: 0,
        );
        updates['matches/$roundNumber/$matchId'] = byeMatch.toJson();
        markMatch(real, matchId);
        awardWin(real);
        continue;
      }

      final int cycle = max(
        1,
        max(teams[a].members.length, teams[b].members.length),
      );
      final CornholeMatch match = CornholeMatch(
        id: matchId,
        number: matchNumber,
        player1: sidePayload(a, winner: false),
        player2: sidePayload(b, winner: false),
        finished: false,
        started: false,
        startingMemberOffset: cycle <= 1 ? 0 : _rng.nextInt(cycle),
        starterUid: flipCornholeStarter(pairIds[a], pairIds[b], _rng),
      );
      updates['matches/$roundNumber/$matchId'] = match.toJson();
      markMatch(a, matchId);
      markMatch(b, matchId);
    }
  }
}
