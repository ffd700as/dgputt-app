import 'package:dgputt/models/cornhole_models.dart';
import 'package:dgputt/models/league_models.dart';
import 'package:dgputt/services/league/swiss_rematch_planner.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:dgputt/utils/cornhole_starter.dart';

import 'dart:math';

// SwissPairingService generates pairings for Swiss-style leagues.
// - It can check if a new round is feasible (`canSwissRoundNow`).
// - It computes player scores, groups, floaters.
// - It creates matches for round 0 (random shuffle) and later rounds (Swiss bracket with floaters).

class SwissPairingService {
  final DatabaseReference eventRef;
  final List<LeaguePlayer> players;
  final List<LeaguePlayer> checkedInPlayers;
  final Map<int, List<CornholeMatch>> matchesPerRound;
  final Map<String, List<LeaguePlayer>>? teamMembers;

  SwissPairingService({
    required this.eventRef,
    required this.players,
    required this.checkedInPlayers,
    required this.matchesPerRound,
    this.teamMembers,
  });

  LeaguePlayer? _playerByUid(String uid) {
    for (final p in players) {
      if (p.uid == uid) return p;
    }
    return null;
  }

  bool _isEligibleCompetitor(String uid) {
    if (uid.isEmpty || uid == 'BYE') return false;
    if (teamMembers == null) {
      return _playerByUid(uid) != null;
    }
    final List<LeaguePlayer>? members = teamMembers![uid];
    if (members == null || members.isEmpty || members.length > 2) {
      return false;
    }
    return members.every((m) {
      final String? id = m.uid;
      return id != null && id.trim().isNotEmpty;
    });
  }

  String? _nameFor(String uid) => _playerByUid(uid)?.displayName ?? uid;

  Map<String, dynamic> _teamPayload(String uid, {required bool winner}) {
    final members = teamMembers?[uid];
    if (members == null) {
      return {
        'displayName': _nameFor(uid),
        'uid': uid,
        'sequences': [],
        'score': 0,
        'winner': winner,
      };
    }
    return {
      'displayName': _nameFor(uid),
      'uid': uid,
      'sequences': [],
      'score': 0,
      'winner': winner,
      'members': members
          .where((m) => m.uid != null)
          .map(
            (m) => {
              'uid': m.uid,
              'displayName': m.displayName ?? m.uid,
              'sequences': <dynamic>[],
            },
          )
          .toList(),
    };
  }

  void _markMatchForMembers(
    Map<String, dynamic> updates,
    String uid,
    int roundNumber,
    String matchId,
  ) {
    final members = teamMembers?[uid];
    if (members == null) {
      updates['_players/$uid/matches/$roundNumber/$matchId'] = true;
      return;
    }
    for (final m in members) {
      final String? memberUid = m.uid;
      if (memberUid == null) continue;
      updates['_players/$memberUid/matches/$roundNumber/$matchId'] = true;
    }
  }

  void _awardWin(Map<String, dynamic> updates, String uid) {
    final members = teamMembers?[uid];
    if (members == null) {
      final int prevWins = (_playerByUid(uid)?.totalScore ?? 0);
      updates['_players/$uid/wins'] = prevWins + 1;
      return;
    }
    for (final m in members) {
      final String? memberUid = m.uid;
      if (memberUid == null) continue;
      final int prevWins = m.totalScore ?? 0;
      updates['_players/$memberUid/wins'] = prevWins + 1;
    }
  }

  int _startingMemberOffsetForMatch(String teamAUid, String teamBUid) {
    final List<LeaguePlayer>? aMembers = teamMembers?[teamAUid];
    final List<LeaguePlayer>? bMembers = teamMembers?[teamBUid];
    if (aMembers == null || bMembers == null) return 0;
    final int count = max(1, max(aMembers.length, bMembers.length));
    if (count <= 1) return 0;
    return Random().nextInt(count);
  }

  /// Build a history of opponents each player has faced up to a given round.
  /// Used to avoid rematches.
  /// Special case: record BYE if a player got one.
  Map<String, Set<String>> _playedOpponentsUpTo(int upToRound) {
    final Map<String, Set<String>> seen = {};
    for (int r = 0; r < upToRound; r++) {
      final list = matchesPerRound[r];
      if (list == null) continue;
      for (final m in list) {
        final String? p1 = m.player1['uid'];
        final String? p2 = m.player2['uid'];
        if (p1 == null || p2 == null) continue;
        if (p2 == 'BYE') {
          (seen[p1] ??= <String>{}).add('BYE');
        } else if (p1 != 'BYE' && p2 != 'BYE') {
          (seen[p1] ??= <String>{}).add(p2);
          (seen[p2] ??= <String>{}).add(p1);
        }
      }
    }
    return seen;
  }

  /// Check if a Swiss round is feasible with the current state.
  /// Builds adjacency of available opponents (excluding rematches).
  /// - If even number of players: check for a perfect matching.
  /// - If odd: test each possible BYE candidate, then try to find a matching
  ///   among the remaining even set.
  /// Returns true if at least one feasible setup exists.
  bool canSwissRoundNow(int upToRound) {
    final active = <String>{
      for (final p in checkedInPlayers)
        if (p.uid != null && _isEligibleCompetitor(p.uid!)) p.uid!,
    };
    if (active.length < 2) return false;
    final played = _playedOpponentsUpTo(upToRound);
    final Map<String, Set<String>> adj = {
      for (final u in active) u: <String>{},
    };
    for (final u in active) {
      for (final v in active) {
        if (u == v) continue;
        if (!(played[u]?.contains(v) ?? false)) {
          adj[u]!.add(v);
        }
      }
    }
    final n = active.length;
    if (n.isEven) {
      final pairs = _findPerfectMatching(active.toList(), adj);
      final feasible = pairs.isNotEmpty;
      // Debug print
      // ignore: avoid_print
      print(
        '[SwissPairing] Round $upToRound (even, $n players) → feasible=$feasible, pairs=$pairs',
      );
      return feasible;
    } else {
      final byeEligible = active
          .where((u) => !(played[u]?.contains('BYE') ?? false))
          .toList();
      if (byeEligible.isEmpty) return false;
      for (final bye in byeEligible) {
        final rest = active.where((u) => u != bye).toList();
        final Set<String> restSet = rest.toSet();
        final Map<String, Set<String>> adjRest = {
          for (final u in restSet)
            u: adj[u]!.where((w) => restSet.contains(w)).toSet(),
        };
        final pairs = _findPerfectMatching(rest, adjRest);
        if (pairs.isNotEmpty) {
          // Debug print
          // ignore: avoid_print
          print(
            '[SwissPairing] Round $upToRound (odd, $n players) → feasible=true, bye=$bye, pairs=$pairs',
          );
          return true;
        }
      }
      // Debug print
      // ignore: avoid_print
      print(
        '[SwissPairing] Round $upToRound (odd, $n players) → feasible=false, no valid bye assignment',
      );
      return false;
    }
  }

  /// Try to find a perfect matching (pairing) among given players using DFS.
  /// - `nodes` = list of players sorted by degree (fewest opponents first).
  /// - `neighSorted` = pre-sorted neighbor lists.
  /// DFS works recursively:
  ///   pick the first unused player,
  ///   try pairing them with each unused neighbor,
  ///   recurse until all players are used.
  /// Returns list of pairs if feasible, or empty if not.
  List<List<String>> _findPerfectMatching(
    List<String> uids,
    Map<String, Set<String>> adj,
  ) {
    final used = <String>{};
    final pairs = <List<String>>[];
    final nodes = List<String>.from(uids)
      ..sort((a, b) => (adj[a]?.length ?? 0).compareTo((adj[b]?.length ?? 0)));

    final Map<String, List<String>> neighSorted = {
      for (final u in nodes)
        u: (adj[u]!.toList()
          ..sort((x, y) => adj[x]!.length.compareTo(adj[y]!.length))),
    };

    bool remainingFeasible() {
      for (final x in nodes) {
        if (used.contains(x)) continue;
        final neighbors = neighSorted[x]!;
        bool hasMove = false;
        for (int i = 0; i < neighbors.length; i++) {
          if (!used.contains(neighbors[i])) {
            hasMove = true;
            break;
          }
        }
        if (!hasMove) {
          return false;
        }
      }
      return true;
    }

    bool dfs() {
      String? a;
      for (final x in nodes) {
        if (!used.contains(x)) {
          a = x;
          break;
        }
      }
      if (a == null) return true;
      final ns = neighSorted[a]!;
      // Early exit if this node has no available neighbor.
      bool anyAvailable = false;
      for (int i = 0; i < ns.length; i++) {
        if (!used.contains(ns[i])) {
          anyAvailable = true;
          break;
        }
      }
      if (!anyAvailable) return false;

      used.add(a);
      for (int i = 0; i < ns.length; i++) {
        final b = ns[i];
        if (used.contains(b)) continue;

        used.add(b);
        pairs.add([a, b]);
        if (remainingFeasible() && dfs()) return true;
        pairs.removeLast();
        used.remove(b);
      }
      used.remove(a);
      return false;
    }

    return dfs() ? List<List<String>>.from(pairs) : <List<String>>[];
  }

  /// Compute Swiss points up to a given round.
  /// - Win = 2 points, draw = 1, loss = 0, BYE = 2 points.
  /// - A level score that was not recorded as a draw (a cancelled 0-0) is 0.
  ///

  Map<String, int> _calcPoints(int upToRound) {
    final Map<String, int> points = {};
    for (int r = 0; r < upToRound; r++) {
      final list = matchesPerRound[r];
      if (list == null) continue;
      for (final m in list) {
        if (!(m.finished ?? false)) continue;
        final String? p1 = m.player1['uid'];
        final String? p2 = m.player2['uid'];
        if (p1 == null || p2 == null) continue;
        final int s1 = (m.player1['score'] as int?) ?? 0;
        final int s2 = (m.player2['score'] as int?) ?? 0;
        if (p2 == 'BYE' && p1 != 'BYE') {
          points[p1] = (points[p1] ?? 0) + 2;
        } else if (p1 != 'BYE' && p2 != 'BYE') {
          if (m.isDraw) {
            points[p1] = (points[p1] ?? 0) + 1;
            points[p2] = (points[p2] ?? 0) + 1;
          } else if (s1 > s2) {
            points[p1] = (points[p1] ?? 0) + 2;
          } else if (s2 > s1) {
            points[p2] = (points[p2] ?? 0) + 2;
          }
        }
      }
    }
    return points;
  }

  /// Compute cumulative score difference (sum of point spreads).
  /// Used as secondary sorting criterion in group ordering.
  Map<String, int> _calcCumScore(int upToRound) {
    final Map<String, int> cumScore = {};
    for (int r = 0; r < upToRound; r++) {
      final list = matchesPerRound[r];
      if (list == null) continue;
      for (final m in list) {
        if (!(m.finished ?? false)) continue;
        final String? p1 = m.player1['uid'];
        final String? p2 = m.player2['uid'];
        if (p1 == null || p2 == null) continue;
        final int s1 = (m.player1['score'] as int?) ?? 0;
        final int s2 = (m.player2['score'] as int?) ?? 0;
        if (p1 != 'BYE') cumScore[p1] = (cumScore[p1] ?? 0) + (s1 - s2);
        if (p2 != 'BYE') cumScore[p2] = (cumScore[p2] ?? 0) + (s2 - s1);
      }
    }
    return cumScore;
  }

  /// Collect distinct point totals among active players, sorted high → low.
  List<int> _distinctSortedPoints(Set<String> active, Map<String, int> points) {
    final Set<int> pts = {};
    for (final u in active) {
      pts.add(points[u] ?? 0);
    }
    final List<int> sorted = pts.toList()..sort((a, b) => b.compareTo(a));
    return sorted;
  }

  /// Group players by their current points.
  /// Each group is sorted by cumScore descending (strongest first).
  Map<int, List<String>> _groupsByPoints(
    Set<String> active,
    Map<String, int> points,
    Map<String, int> cum,
  ) {
    final Map<int, List<String>> groups = {};
    for (final u in active) {
      final p = points[u] ?? 0;
      groups.putIfAbsent(p, () => []);
      groups[p]!.add(u);
    }
    // Sort each group by cumScore descending
    for (final group in groups.values) {
      group.sort((a, b) => (cum[b] ?? 0).compareTo(cum[a] ?? 0));
    }
    return groups;
  }

  /// Filter adjacency to a subset of players (used for group-level matching).
  Map<String, Set<String>> _subAdjFor(
    Set<String> set,
    Map<String, Set<String>> adj,
  ) {
    final Map<String, Set<String>> sub = {};
    for (final u in set) {
      sub[u] = adj[u]!.where((v) => set.contains(v)).toSet();
    }
    return sub;
  }

  /// Attempt perfect matching inside a group (must be even sized).
  List<List<String>> _matchGroupEven(
    List<String> group,
    Map<String, Set<String>> adj,
  ) {
    if (group.length.isOdd) return [];
    return _findPerfectMatching(group, _subAdjFor(group.toSet(), adj));
  }

  /// Choose a floater by trying candidates (ordered by fewest points, then fewest degree)
  /// and testing whether the remaining group can actually be paired. Falls back to
  /// picking the first candidate if none yield a pairing.
  String? _chooseFloaterSmart(
    List<String> group,
    Map<String, Set<String>> adj,
    Map<String, int> points,
    Map<String, int> cumScore, {
    // cumScore unused in selection
    List<String>? forbid,
  }) {
    if (group.isEmpty) return null;
    final Set<String> forbidSet = forbid == null ? {} : forbid.toSet();

    // Order candidates: fewest points first, tie-break by fewest legal opps within the group
    final List<String> candidates = List<String>.from(group)
      ..removeWhere(forbidSet.contains)
      ..sort((a, b) {
        final pa = points[a] ?? 0, pb = points[b] ?? 0;
        if (pa != pb) return pa.compareTo(pb);
        final da = adj[a]!.where(group.contains).length;
        final db = adj[b]!.where(group.contains).length;
        return da.compareTo(db);
      });

    for (final c in candidates) {
      // Try removing c and see if the remainder can be matched
      final List<String> rest = [
        for (final u in group)
          if (u != c) u,
      ];
      final Map<String, Set<String>> sub = _subAdjFor(rest.toSet(), adj);
      if (rest.length.isEven) {
        // Try greedy first (fast), then exact matching
        var pairs = _greedyPairs(rest, sub);
        if (pairs.isEmpty) pairs = _matchGroupEven(rest, sub);
        if (pairs.isNotEmpty) {
          return c; // picking c as floater yields a valid pairing for the rest
        }
      }
    }

    // Fallback: pick the first candidate (ordered fewest points → fewest degree), or null if none
    return candidates.isNotEmpty ? candidates.first : null;
  }

  /// Greedy pairing fallback: pair lowest-degree players first when DFS fails.
  List<List<String>> _greedyPairs(
    List<String> nodes,
    Map<String, Set<String>> adj,
  ) {
    // Greedy pairing restricted to the provided `nodes` subset only.
    // This ensures we never pick neighbors that are outside the current group
    // (e.g., a BYE candidate removed earlier or a different point group).
    final Set<String> allowed = nodes.toSet();
    final Set<String> used = {};
    final List<List<String>> pairs = [];

    // Sort by current degree within the allowed set for a reasonable heuristic.
    final List<String> sortedNodes = List<String>.from(nodes)
      ..sort((a, b) {
        final da = adj[a]?.where(allowed.contains).length ?? 0;
        final db = adj[b]?.where(allowed.contains).length ?? 0;
        return da.compareTo(db);
      });

    for (final u in sortedNodes) {
      if (used.contains(u)) continue;
      // Only consider neighbors that are inside `allowed` and unused.
      final List<String> neighbors = (adj[u] ?? const <String>{})
          .where((v) => allowed.contains(v) && !used.contains(v))
          .toList();
      if (neighbors.isNotEmpty) {
        final String v = neighbors.first;
        pairs.add([u, v]);
        used.add(u);
        used.add(v);
      }
    }

    // Return empty if we failed to cover the whole subset; otherwise, the pairs.
    return (used.length == allowed.length) ? pairs : <List<String>>[];
  }

  /// Generate and write matches for a new round.
  /// - Round 0: special case → shuffle players randomly, assign BYE if odd, pair rest.
  /// - Later rounds:
  ///   1. Build adjacency of legal matches (exclude rematches).
  ///   2. Compute points + cumScore.
  ///   3. Assign BYE (lowest points, lowest cumScore, no prior BYE).
  ///   4. Group players by points.
  ///   5. Pair within each group:
  ///        * If odd → float one player down.
  ///        * Try perfect matching; fallback to greedy.
  ///   6. Write matches (and BYE if any) to the database.
  ///

  Future<bool> generateSwissMatchesForRound(int roundNumber) async {
    // Generate pairings for a Swiss round and persist them to RTDB under `matches/<roundNumber>`.
    // Strategy overview:
    //  - Round 0: no history → randomize roster, assign BYE if odd, pair the rest (complete graph).
    //  - Round ≥1: Swiss bracket with floaters.
    //      1) Build history + adjacency (no rematches allowed).
    //      2) Compute standings (points and cumScore) up to previous rounds.
    //      3) If odd: assign BYE (fewest points, then lowest cumScore; no prior BYE if possible).
    //      4) Group remaining players by points (desc), possibly float 1 player down from an odd group.
    //      5) Within each group (even): try perfect matching; fallback to greedy pairing if needed.
    //      6) If a second floater is required, move it down once and retry.
    //      7) Write all matches (and BYE if any).

    int matchNumber = 0;

    // ---------- Round 0: fast path (no history exists) ----------
    if (roundNumber == 0) {
      // Build the active roster (checked-in and not null UID).
      final Set<String> activeUids = {
        for (final p in checkedInPlayers)
          if (p.uid != null && _isEligibleCompetitor(p.uid!)) p.uid!,
      };
      if (activeUids.length < 2) {
        return false; // need at least 2 to create a match
      }

      // Shuffle to get a random initial pairing without bias.
      final List<String> pool = activeUids.toList();
      pool.shuffle(Random());

      final DatabaseReference matchesRef = eventRef
          .child('matches')
          .child('$roundNumber');
      final Map<String, dynamic> updates = {};

      // If odd number of players, assign a BYE to the last after shuffle.
      // We record the BYE as a finished match for the recipient.
      String? byeUid;
      if (pool.length.isOdd) {
        byeUid = pool.removeLast();
        final String? matchId = matchesRef.push().key;
        final CornholeMatch byeMatch = CornholeMatch(
          id: matchId,
          number: ++matchNumber,
          player1: _teamPayload(byeUid, winner: true),
          player2: {
            'displayName': 'BYE',
            'uid': 'BYE',
            'sequences': [],
            'score': 0,
            'winner': false,
          },
          finished: true,
          started: true,
          startingMemberOffset: 0,
        );
        updates['matches/$roundNumber/$matchId'] = byeMatch.toJson();
        _markMatchForMembers(updates, byeUid, roundNumber, matchId!);
        _awardWin(updates, byeUid);
      }
      // ignore: avoid_print
      print(
        '[Swiss r0] pool=${pool.length}${byeUid != null ? ', bye=$byeUid' : ''}',
      );

      // With an even pool remaining, build complete adjacency and run perfect matching.
      final Map<String, Set<String>> adj = {
        for (final u in pool) u: pool.where((v) => v != u).toSet(),
      };
      var pm = _greedyPairs(pool, adj);
      String r0Method = 'greedy';
      if (pm.isEmpty) {
        pm = _findPerfectMatching(pool, adj);
        r0Method = pm.isEmpty ? 'none' : 'dfs';
      }
      // ignore: avoid_print
      print('[Swiss r0] method=$r0Method pairs=${pm.length}');
      if (pm.isEmpty && pool.isNotEmpty) {
        return false; // defensive: should not happen on complete graph
      }

      // Persist generated matches (unfinished).
      for (final pr in pm) {
        final String? matchId = matchesRef.push().key;
        final CornholeMatch match = CornholeMatch(
          id: matchId,
          number: ++matchNumber,
          player1: _teamPayload(pr[0], winner: false),
          player2: _teamPayload(pr[1], winner: false),
          finished: false,
          started: false,
          startingMemberOffset: _startingMemberOffsetForMatch(pr[0], pr[1]),
          starterUid: flipCornholeStarter(pr[0], pr[1]),
        );
        updates['matches/$roundNumber/$matchId'] = match.toJson();
        _markMatchForMembers(updates, pr[0], roundNumber, matchId!);
        _markMatchForMembers(updates, pr[1], roundNumber, matchId);
      }

      if (updates.isNotEmpty) {
        await eventRef.update(updates);
      }
      return true;
    }

    // ---------- Round ≥1: Swiss with progressive merging ----------

    // Build the active roster again (checked-in + valid UID) and guard low counts.
    final Set<String> activeUids = {
      for (final p in checkedInPlayers)
        if (p.uid != null && _isEligibleCompetitor(p.uid!)) p.uid!,
    };
    if (activeUids.length < 2) return false;

    // (1) History + adjacency (no rematches). `played` tracks whom each player has faced.
    final played = _playedOpponentsUpTo(roundNumber);
    final Map<String, Set<String>> adj = {
      for (final u in activeUids) u: <String>{},
    };
    for (final u in activeUids) {
      for (final v in activeUids) {
        if (u == v) continue;
        if (!(played[u]?.contains(v) ?? false)) adj[u]!.add(v);
      }
    }
    // ignore: avoid_print
    print(
      '[Swiss r$roundNumber] active=${activeUids.length}, edges=${adj.values.map((s) => s.length).reduce((a, b) => a + b)}',
    );

    // (2) Standings up to previous rounds. Used for grouping and BYE decisions.
    final points = _calcPoints(roundNumber);
    final cumScore = _calcCumScore(roundNumber);

    // (3) BYE selection if odd: prefer fewest points, then lowest cumScore; avoid 2nd BYE if possible.
    String? byeUid;
    final activeUidsMutable = Set<String>.from(activeUids);
    if (activeUidsMutable.length.isOdd) {
      final byeEligible = [
        for (final u in activeUidsMutable)
          if (!(played[u]?.contains('BYE') ?? false)) u,
      ];
      byeEligible.sort((a, b) {
        final pa = points[a] ?? 0, pb = points[b] ?? 0;
        if (pa != pb) return pa.compareTo(pb); // fewest points first
        return (cumScore[a] ?? 0).compareTo(
          cumScore[b] ?? 0,
        ); // then lowest cumScore
      });
      byeUid = byeEligible.isNotEmpty
          ? byeEligible.first
          : activeUidsMutable.first;
      activeUidsMutable.remove(byeUid);
    }
    // ignore: avoid_print
    print(
      '[Swiss r$roundNumber] bye=${byeUid ?? 'none'}, remaining=${activeUidsMutable.length}',
    );

    // (4) Initial brackets (high → low points)
    final levels = _distinctSortedPoints(activeUidsMutable, points);
    final groups = _groupsByPoints(activeUidsMutable, points, cumScore);
    final List<List<String>> brackets = [
      for (final p in levels) List<String>.from(groups[p] ?? const []),
    ];

    // Helper: pair a bracket via greedy→DFS with restricted adjacency
    List<List<String>> pairBracket(List<String> roster) {
      final sub = _subAdjFor(roster.toSet(), adj);
      var got = _greedyPairs(roster, sub);
      if (got.isEmpty) got = _findPerfectMatching(roster, sub);
      return got;
    }

    // Helper: try floater that makes THIS bracket pairable (local test only)
    String? pickFloater(List<String> roster) {
      return _chooseFloaterSmart(roster, adj, points, cumScore);
    }

    // Locked pairs per bracket (for possible upward-merge rollback) - must be growable
    final List<List<List<String>>?> locked = List<List<List<String>>?>.generate(
      brackets.length,
      (_) => null,
      growable: true,
    );
    final List<List<String>> allPairs = [];

    // Keep brackets[] and locked[] in sync when merging i with i+1
    void mergeWithNext(int idx) {
      // Merge rosters
      brackets[idx] = [...brackets[idx], ...brackets[idx + 1]];
      brackets.removeAt(idx + 1);
      // Reset lock at idx (merged bracket is not locked) and remove the now-missing slot
      if (idx < locked.length) locked[idx] = null;
      if (idx + 1 < locked.length) locked.removeAt(idx + 1);
      // ignore: avoid_print
      print(
        '[Swiss r$roundNumber] merge i=$idx with i+1 → size=${brackets[idx].length}',
      );
    }

    int i = 0; // current bracket index
    int safety = 0; // safety guard against infinite loops
    while (i < brackets.length && safety++ < 1000) {
      var G = brackets[i];
      // ignore: avoid_print
      print('[Swiss r$roundNumber] bracket i=$i size=${G.length}');

      if (G.isEmpty) {
        i++; // nothing to do
        continue;
      }

      // If odd, try a single floater that makes G pairable; else merge with next
      if (G.length.isOdd) {
        if (i < brackets.length - 1) {
          final f = pickFloater(G);
          if (f != null) {
            G.remove(f);
            brackets[i] = G;
            brackets[i + 1].insert(0, f);
            // ignore: avoid_print
            print('[Swiss r$roundNumber] float i=$i uid=$f → to i+1');
            continue; // re-attempt current bracket
          } else {
            // merge G with next bracket (clean, synced)
            mergeWithNext(i);
            continue; // try again with merged bracket
          }
        } else {
          // bottom bracket odd should be impossible (BYE removed), but guard
          // ignore: avoid_print
          print('[Swiss r$roundNumber] bottom odd bracket after BYE → fail');
          return false;
        }
      }

      // Even: try to pair this bracket
      final pairs = pairBracket(G);
      if (pairs.isNotEmpty) {
        locked[i] = pairs;
        allPairs.addAll(pairs);
        // ignore: avoid_print
        print('[Swiss r$roundNumber] lock i=$i pairs=${pairs.length}');
        i++; // advance to next bracket
        continue;
      }

      // Even but cannot pair → merge with next if exists; else merge upward (rollback previous lock)
      if (i < brackets.length - 1) {
        // even but stuck → merge with next (clean, synced)
        mergeWithNext(i);
        continue;
      } else {
        // Merge upward: find the nearest locked bracket above and collapse into it.
        int j = i - 1;
        while (j >= 0 && (j >= locked.length || locked[j] == null)) {
          j--;
        }
        if (j < 0) {
          // No locked bracket above; collapse ALL brackets 0..i into one and retry.
          final merged = <String>[];
          for (int k = 0; k <= i; k++) {
            // Remove any pairs from allPairs that came from locked[k]
            final lp = (k < locked.length) ? locked[k] : null;
            if (lp != null) {
              final prevKeys = lp
                  .map((e) => {'${e[0]}|${e[1]}', '${e[1]}|${e[0]}'})
                  .expand((s) => s)
                  .toSet();
              allPairs.removeWhere((pr) {
                final k1 = '${pr[0]}|${pr[1]}';
                final k2 = '${pr[1]}|${pr[0]}';
                return prevKeys.contains(k1) || prevKeys.contains(k2);
              });
            }
            merged.addAll(brackets[k]);
          }
          // Replace bracket 0 with merged; delete brackets 1..i and corresponding locked slots
          brackets[0] = merged;
          for (int k = i; k >= 1; k--) {
            brackets.removeAt(k);
            if (k < locked.length) locked.removeAt(k);
          }
          // Clear lock at 0 to re-pair
          if (locked.isEmpty) {
            locked.add(null);
          } else {
            locked[0] = null;
          }
          i = 0;
          // ignore: avoid_print
          print(
            '[Swiss r$roundNumber] full collapse into bracket 0 → size=${brackets[0].length}',
          );
          continue;
        }
        final prevPairs = locked[j]!;
        // remove those pairs from allPairs (handle both a|b and b|a orientations)
        final prevKeys = prevPairs
            .map((e) => {'${e[0]}|${e[1]}', '${e[1]}|${e[0]}'})
            .expand((s) => s)
            .toSet();
        allPairs.removeWhere((pr) {
          final k1 = '${pr[0]}|${pr[1]}';
          final k2 = '${pr[1]}|${pr[0]}';
          return prevKeys.contains(k1) || prevKeys.contains(k2);
        });
        // reconstruct previous roster from its pairs
        final prevRoster = <String>[];
        for (final pr in prevPairs) {
          prevRoster
            ..add(pr[0])
            ..add(pr[1]);
        }
        // new merged bracket replaces previous and current; keep locked[] aligned
        brackets[j] = [...prevRoster];
        for (int k = j + 1; k <= i; k++) {
          brackets[j].addAll(brackets[j + 1]);
          brackets.removeAt(j + 1);
          if (j + 1 < locked.length) locked.removeAt(j + 1);
        }
        locked[j] = null; // clear lock to re-pair
        i = j; // re-attempt merged bracket
        // ignore: avoid_print
        print(
          '[Swiss r$roundNumber] rollback j=$j upward merge to size=${brackets[j].length}',
        );
        continue;
      }
    }

    // After loop, ensure coverage
    if (allPairs.length * 2 != activeUidsMutable.length) {
      // ignore: avoid_print
      print(
        '[Swiss r$roundNumber] coverage check failed: pairs=${allPairs.length} players=${activeUidsMutable.length}',
      );
      return false;
    }

    await _writeRound(roundNumber, allPairs, byeUid);
    return true;
  }

  /// Plans the round after every fresh matchup is used up: still by record,
  /// repeating the oldest, least-played matchups. See [planSwissRematchRound].
  SwissRematchPlan planRematchRound(int roundNumber) {
    final List<String> active = [
      for (final p in checkedInPlayers)
        if (p.uid != null && _isEligibleCompetitor(p.uid!)) p.uid!,
    ];
    final List<List<List<String>>> history = [
      for (int r = 0; r < roundNumber; r++)
        [
          for (final m in matchesPerRound[r] ?? const <CornholeMatch>[])
            if (m.player1['uid'] != null && m.player2['uid'] != null)
              [m.player1['uid'] as String, m.player2['uid'] as String],
        ],
    ];
    return planSwissRematchRound(
      active: active,
      points: _calcPoints(roundNumber),
      cumScore: _calcCumScore(roundNumber),
      history: history,
    );
  }

  /// Writes a round the TD chose to play with rematches.
  Future<bool> generateRematchRound(int roundNumber) async {
    final SwissRematchPlan plan = planRematchRound(roundNumber);
    if (plan.pairs.isEmpty) return false;
    await _writeRound(roundNumber, [
      for (final p in plan.pairs) [p.a, p.b],
    ], plan.byeUid);
    return true;
  }

  /// Persists a round's matches, top of the standings first, and the bye last
  /// as a walkover.
  Future<void> _writeRound(
    int roundNumber,
    List<List<String>> allPairs,
    String? byeUid,
  ) async {
    int matchNumber = 0;
    final matchesRef = eventRef.child('matches').child('$roundNumber');
    final updates = <String, dynamic>{};

    // Write all generated pairs as unfinished matches (top bracket first).
    for (final pr in allPairs) {
      final String? matchId = matchesRef.push().key;
      final CornholeMatch match = CornholeMatch(
        id: matchId,
        number: ++matchNumber,
        player1: _teamPayload(pr[0], winner: false),
        player2: _teamPayload(pr[1], winner: false),
        finished: false,
        started: false,
        startingMemberOffset: _startingMemberOffsetForMatch(pr[0], pr[1]),
        starterUid: flipCornholeStarter(pr[0], pr[1]),
      );
      updates['matches/$roundNumber/$matchId'] = match.toJson();
      _markMatchForMembers(updates, pr[0], roundNumber, matchId!);
      _markMatchForMembers(updates, pr[1], roundNumber, matchId);
    }

    // BYE is written last as a walkover match at the bottom.
    if (byeUid != null) {
      final String? matchId = matchesRef.push().key;
      final CornholeMatch byeMatch = CornholeMatch(
        id: matchId,
        number: ++matchNumber,
        player1: _teamPayload(byeUid, winner: true),
        player2: {
          'displayName': 'BYE',
          'uid': 'BYE',
          'sequences': [],
          'score': 0,
          'winner': false,
        },
        finished: true,
        started: true,
        startingMemberOffset: 0,
      );
      updates['matches/$roundNumber/$matchId'] = byeMatch.toJson();
      _markMatchForMembers(updates, byeUid, roundNumber, matchId!);
      _awardWin(updates, byeUid);
    }

    // ignore: avoid_print
    print(
      '[Swiss r$roundNumber] WRITE totalPairs=${allPairs.length}${byeUid != null ? ', bye=$byeUid' : ''}',
    );

    if (updates.isNotEmpty) {
      await eventRef.update(updates);
    }
  }
}
