import 'package:dgputt/providers/league/active_league/active_league_provider.dart';
import 'package:dgputt/services/data/convert_services.dart';
import 'package:dgputt/models/league_event_enums.dart';
import 'package:dgputt/models/league_models.dart';
import 'package:dgputt/providers/league/active_league/your_rounds_provider.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/foundation.dart';

class OpponentRow {
  final String uid;
  final String name;
  final int games;
  final int wins;
  final int losses;
  final int scoreDiff;
  final double hitPct;

  OpponentRow({
    required this.uid,
    required this.name,
    required this.games,
    required this.wins,
    required this.losses,
    required this.scoreDiff,
    required this.hitPct,
  });
}

class OpponentStatsProvider with ChangeNotifier {
  OpponentStatsProvider({required this.activeLeagueProvider});

  final ActiveLeagueProvider activeLeagueProvider;
  final ConvertServices _convert = ConvertServices();
  bool _disposed = false;
  bool _suspended = false;
  int _runId = 0;

  bool isLoading = false;
  final List<OpponentRow> _rows = [];
  List<OpponentRow> get rows => List.unmodifiable(_rows);
  List<int> cornholeHitsPerDst = List<int>.filled(12, 0);
  List<int> cornholePuttsPerDst = List<int>.filled(12, 0);
  List<int> cornholeHitsPerSeq = <int>[];
  List<int> cornholePuttsPerSeq = <int>[];
  List<int> compareHitsPerDst = List<int>.filled(12, 0);
  List<int> comparePuttsPerDst = List<int>.filled(12, 0);
  List<int> compareHitsPerSeq = <int>[];
  List<int> comparePuttsPerSeq = <int>[];
  String? compareUid;
  String? compareName;
  List<CompareCandidate> compareCandidates = const [];
  StatsFormatFilter? formatFilter;

  Future<void> loadCornholeOpponentStatsAllEvents({
    required String meUid,
    String? seasonFilter,
    StatsFormatFilter? formatFilter,
  }) async {
    final int run = ++_runId;
    if (_shouldAbort(run)) return;
    this.formatFilter = formatFilter;
    final String? prevCompare = compareUid;
    isLoading = true;
    _rows.clear();
    cornholeHitsPerDst = List<int>.filled(12, 0);
    cornholePuttsPerDst = List<int>.filled(12, 0);
    cornholeHitsPerSeq = <int>[];
    cornholePuttsPerSeq = <int>[];
    compareHitsPerDst = List<int>.filled(12, 0);
    comparePuttsPerDst = List<int>.filled(12, 0);
    compareHitsPerSeq = <int>[];
    comparePuttsPerSeq = <int>[];
    compareCandidates = const [];
    _safeNotify();

    try {
      // Compares rounds across every event, so it needs them in full.
      await activeLeagueProvider.ensureFullEventsLoaded();

      final league = activeLeagueProvider.activeLeague;
      if (_shouldAbort(run)) return;
      if (league == null || league.events == null || league.events!.isEmpty) {
        isLoading = false;
        _safeNotify();
        return;
      }

      bool shouldIncludeEvent(LeagueEvent ev) {
        if (seasonFilter != null && seasonFilter.isNotEmpty) {
          if (ev.seasonId != seasonFilter) return false;
        }
        if (ev.format != EventFormat.cornhole) return false;
        if (formatFilter == StatsFormatFilter.cornholeDoubles) {
          if (!ev.isDoubles) return false;
        } else if (formatFilter == StatsFormatFilter.cornhole) {
          if (ev.isDoubles) return false;
        }
        if (ev.started != true && ev.finished != true) return false;
        return true;
      }

      // Collect dummy display names from relevant events to avoid lookups.
      final Map<String, String> dummyNames = {};
      for (final ev in league.events!) {
        if (!shouldIncludeEvent(ev)) continue;
        final players = ev.players;
        if (players == null) continue;
        players.forEach((uid, pdata) {
          final bool isDummy = (pdata['isDummy'] ?? false) as bool;
          if (isDummy) {
            final String dn =
                (pdata['displayName'] as String?) ??
                (pdata['name'] as String?) ??
                uid;
            dummyNames.putIfAbsent(uid, () => dn);
          }
        });
      }

      // uid -> aggregated stats
      final Map<String, _Agg> aggByOpp = {};
      final Map<String, PlayerAgg> playerAgg = {};

      void addSeqStats(List<dynamic>? seq, _Agg agg) {
        if (seq == null) return;
        for (final e in seq) {
          final int v = (e as num?)?.toInt() ?? 0; // hits per set (0..2)
          if (v < 0 || v > 2) continue;
          agg.hits += v;
          agg.attempts += 2; // two attempts per set
        }
      }

      void addPlayerAgg(String uid, List<dynamic>? seqMine, int? dstIndex) {
        final PlayerAgg agg = playerAgg.putIfAbsent(uid, () => PlayerAgg());
        agg.matches += 1;
        if (seqMine != null) {
          if (agg.hitsPerSeq.length < seqMine.length) {
            final int diff = seqMine.length - agg.hitsPerSeq.length;
            agg.hitsPerSeq.addAll(List<int>.filled(diff, 0));
            agg.puttsPerSeq.addAll(List<int>.filled(diff, 0));
          }
          for (int i = 0; i < seqMine.length; i++) {
            final int hitsSeq = (seqMine[i] as num?)?.toInt() ?? 0;
            agg.hitsPerSeq[i] += hitsSeq;
            agg.puttsPerSeq[i] += 2;
          }
        }
        if (seqMine != null) {
          // Legacy events store dstIndex as 1-based; normalize to 0-based.
          final int idx = ((dstIndex ?? 1) - 1).clamp(
            0,
            agg.hitsPerDst.length - 1,
          );
          final int totalHits = seqMine.fold<int>(
            0,
            (a, b) => a + ((b as num?)?.toInt() ?? 0),
          );
          final int totalAttempts = seqMine.length * 2;
          agg.hitsPerDst[idx] += totalHits;
          agg.puttsPerDst[idx] += totalAttempts;
        }
      }

      List<Map<String, dynamic>> memberListFor(Map player) {
        final raw = player['members'];
        if (raw is! List) return const [];
        return raw
            .whereType<Map>()
            .map((m) => Map<String, dynamic>.from(m))
            .toList();
      }

      List<String> memberUidsFor(Map player) {
        final members = memberListFor(player);
        if (members.isEmpty) {
          final String? uid = player['uid'] as String?;
          return uid == null ? const [] : <String>[uid];
        }
        return members
            .map((m) => m['uid']?.toString() ?? '')
            .where((u) => u.isNotEmpty)
            .toList();
      }

      List<dynamic>? memberSeqForUid(
        List<Map<String, dynamic>> members,
        String uid,
      ) {
        for (final m in members) {
          if ((m['uid']?.toString() ?? '') == uid) {
            return m['sequences'] as List<dynamic>?;
          }
        }
        return null;
      }

      void handleMatch(
        Map<dynamic, dynamic> m,
        int? dstIndex,
        bool isDoublesEvent,
      ) {
        final Map p1 = (m['player1'] as Map?) ?? const {};
        final Map p2 = (m['player2'] as Map?) ?? const {};
        final String? u1 = p1['uid'] as String?;
        final String? u2 = p2['uid'] as String?;
        if (u1 == null || u2 == null) return;
        if (u1 == 'BYE' || u2 == 'BYE') return; // skip BYE pseudo matches

        final int s1 = int.tryParse('${p1['score'] ?? 0}') ?? 0;
        final int s2 = int.tryParse('${p2['score'] ?? 0}') ?? 0;
        // Skip all 0–0 matches (awarded/forfeited)
        if (s1 == 0 && s2 == 0) return;

        final List<Map<String, dynamic>> m1 = memberListFor(p1);
        final List<Map<String, dynamic>> m2 = memberListFor(p2);
        final List<String> team1Uids = memberUidsFor(p1);
        final List<String> team2Uids = memberUidsFor(p2);

        if (isDoublesEvent) {
          for (final m in m1) {
            final String mu = m['uid']?.toString() ?? '';
            if (mu.isEmpty || mu == 'BYE') continue;
            addPlayerAgg(mu, m['sequences'] as List<dynamic>?, dstIndex);
          }
          for (final m in m2) {
            final String mu = m['uid']?.toString() ?? '';
            if (mu.isEmpty || mu == 'BYE') continue;
            addPlayerAgg(mu, m['sequences'] as List<dynamic>?, dstIndex);
          }
        } else {
          // Always aggregate per-player stats for comparison (all matches)
          addPlayerAgg(u1, (p1['sequences'] as List<dynamic>?), dstIndex);
          addPlayerAgg(u2, (p2['sequences'] as List<dynamic>?), dstIndex);
        }

        // Only accumulate opponent rows where current user participated.
        final bool meInTeam1 = team1Uids.contains(meUid);
        final bool meInTeam2 = team2Uids.contains(meUid);
        if (!meInTeam1 && !meInTeam2) return;

        final bool iAmP1 = meInTeam1;
        final List<String> opponents = iAmP1 ? team2Uids : team1Uids;

        final int myScore = iAmP1 ? s1 : s2;
        final int oppScore = iAmP1 ? s2 : s1;

        final List<dynamic>? seqMine = iAmP1
            ? (isDoublesEvent ? memberSeqForUid(m1, meUid) : p1['sequences'])
                  as List<dynamic>?
            : (isDoublesEvent ? memberSeqForUid(m2, meUid) : p2['sequences'])
                  as List<dynamic>?;

        for (final opp in opponents) {
          final _Agg agg = aggByOpp.putIfAbsent(opp, () => _Agg());
          agg.games += 1;
          if (myScore > oppScore) {
            agg.wins += 1;
          } else if (myScore < oppScore) {
            agg.losses += 1;
          }
          agg.scoreDiff += (myScore - oppScore);
          addSeqStats(seqMine, agg);
        }
        if (seqMine != null) {
          // dstIndex is stored zero-based on events; clamp to array.
          final int idx = (dstIndex ?? 0).clamp(
            0,
            cornholeHitsPerDst.length - 1,
          );
          final int totalHits = seqMine.fold<int>(
            0,
            (a, b) => a + ((b as num?)?.toInt() ?? 0),
          );
          final int totalAttempts = seqMine.length * 2;
          cornholeHitsPerDst[idx] += totalHits;
          cornholePuttsPerDst[idx] += totalAttempts;
        }
        if (seqMine != null) {
          if (cornholeHitsPerSeq.length < seqMine.length) {
            final int diff = seqMine.length - cornholeHitsPerSeq.length;
            cornholeHitsPerSeq.addAll(List<int>.filled(diff, 0));
            cornholePuttsPerSeq.addAll(List<int>.filled(diff, 0));
          }
          for (int i = 0; i < seqMine.length; i++) {
            final int hitsSeq = (seqMine[i] as num?)?.toInt() ?? 0;
            cornholeHitsPerSeq[i] += hitsSeq;
            cornholePuttsPerSeq[i] += 2; // two attempts per sequence
          }
        }
      }

      void walkRound(dynamic roundVal, int? dstIndex, bool isDoublesEvent) {
        if (roundVal is Map) {
          roundVal.forEach((_, v) {
            if (v is Map) handleMatch(v, dstIndex, isDoublesEvent);
          });
        } else if (roundVal is List) {
          for (final v in roundVal) {
            if (v is Map) handleMatch(v, dstIndex, isDoublesEvent);
          }
        }
      }

      // Walk all events in the active league
      for (final ev in league.events!) {
        if (!shouldIncludeEvent(ev)) continue;
        final String? eventId = ev.id;
        final String? leagueId = league.id;
        if (eventId == null || leagueId == null) continue;
        // Event summaries don't hold the distance of each round.
        Map<int, int> roundDistances = ev.roundValues;
        int? dstAt(Object? round) =>
            roundDistances[int.tryParse('$round')] ?? ev.dstIndex;
        try {
          final DatabaseReference eventRef = FirebaseDatabase.instance
              .ref()
              .child('_leagues')
              .child(leagueId)
              .child('events')
              .child(eventId);
          final (DataSnapshot snap, DataSnapshot distances) = await (
            eventRef.child('matches').get(),
            eventRef.child('roundFormats').get(),
          ).wait;
          roundDistances = LeagueEvent.parseRoundValues(
            distances.value,
            ev.format,
          );
          if (_disposed || !hasListeners) return;
          final dynamic matchesRoot = snap.value;
          if (matchesRoot is Map) {
            matchesRoot.forEach(
              (round, roundVal) =>
                  walkRound(roundVal, dstAt(round), ev.isDoubles),
            );
          } else if (matchesRoot is List) {
            for (int i = 0; i < matchesRoot.length; i++) {
              walkRound(matchesRoot[i], dstAt(i), ev.isDoubles);
            }
          }
        } catch (e) {
          if (kDebugMode) {
            // ignore: avoid_print
            print('[OpponentStats] Failed to load matches for $eventId: $e');
          }
        }
      }

      // Resolve display names (reuse dummy names where known)
      final Map<String, Future<String>> displayNameFutures = {};
      final Set<String> allIds = {...aggByOpp.keys, ...playerAgg.keys};
      for (final opp in allIds) {
        if (!dummyNames.containsKey(opp)) {
          displayNameFutures[opp] = _convert.getDisplayNameFromUid(opp);
        }
      }
      final Map<String, String> displayNames = {};
      await Future.wait(
        displayNameFutures.entries.map((entry) async {
          final name = await entry.value;
          if (_disposed || !hasListeners) return;
          displayNames[entry.key] = name;
        }),
      );
      if (_disposed || !hasListeners) return;
      dummyNames.forEach((uid, dn) {
        displayNames[uid] = dn;
      });
      for (final uid in allIds) {
        displayNames.putIfAbsent(uid, () => uid);
      }

      // Build rows
      _rows.clear();
      aggByOpp.forEach((uid, agg) {
        final double pct = agg.attempts > 0
            ? (100.0 * agg.hits / agg.attempts)
            : 0.0;
        _rows.add(
          OpponentRow(
            uid: uid,
            name: displayNames[uid] ?? uid,
            games: agg.games,
            wins: agg.wins,
            losses: agg.losses,
            scoreDiff: agg.scoreDiff,
            hitPct: pct,
          ),
        );
      });

      // Sort by games desc, then name asc
      _rows.sort((a, b) {
        final int byGames = b.games.compareTo(a.games);
        if (byGames != 0) return byGames;
        return a.name.toLowerCase().compareTo(b.name.toLowerCase());
      });

      // Build compare candidates (other players with >=4 matches)
      compareCandidates =
          playerAgg.entries
              .where((e) => e.key != meUid && e.value.matches >= 4)
              .map(
                (e) => CompareCandidate(
                  uid: e.key,
                  name: displayNames[e.key] ?? e.key,
                  agg: e.value,
                ),
              )
              .toList()
            ..sort(
              (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
            );
      if (compareCandidates.isNotEmpty &&
          prevCompare != null &&
          compareCandidates.any((c) => c.uid == prevCompare)) {
        setCompareUid(prevCompare, notify: false);
      } else {
        // Leave compareUid null until user opts in.
        setCompareUid(null, notify: false);
      }
    } finally {
      isLoading = false;
      _safeNotify();
    }
  }

  void setCompareUid(String? uid, {bool notify = true}) {
    if (_disposed) return;
    compareUid = uid;
    if (uid == null) {
      compareName = null;
      compareHitsPerDst = List<int>.filled(12, 0);
      comparePuttsPerDst = List<int>.filled(12, 0);
      compareHitsPerSeq = <int>[];
      comparePuttsPerSeq = <int>[];
    } else {
      final CompareCandidate cand = compareCandidates.firstWhere(
        (c) => c.uid == uid,
        orElse: () => CompareCandidate.empty(),
      );
      compareName = cand.name;
      compareHitsPerDst = List<int>.from(cand.agg.hitsPerDst);
      comparePuttsPerDst = List<int>.from(cand.agg.puttsPerDst);
      compareHitsPerSeq = List<int>.from(cand.agg.hitsPerSeq);
      comparePuttsPerSeq = List<int>.from(cand.agg.puttsPerSeq);
    }
    if (notify) _safeNotify();
  }

  void _safeNotify() {
    if (_disposed || _suspended || !hasListeners) return;
    notifyListeners();
  }

  void suspend() {
    _suspended = true;
    _runId++; // cancel in-flight work
  }

  void resume({
    String? meUid,
    String? seasonFilter,
    StatsFormatFilter? formatFilter,
  }) {
    if (_disposed) return;
    if (_suspended) {
      _suspended = false;
      if (meUid != null) {
        loadCornholeOpponentStatsAllEvents(
          meUid: meUid,
          seasonFilter: seasonFilter,
          formatFilter: formatFilter ?? this.formatFilter,
        );
      }
    }
  }

  bool _shouldAbort(int run) {
    return _disposed || _suspended || run != _runId;
  }

  @override
  void dispose() {
    _suspended = true;
    _disposed = true;
    super.dispose();
  }
}

class _Agg {
  int games = 0;
  int wins = 0;
  int losses = 0;
  int scoreDiff = 0;
  int hits = 0;
  int attempts = 0;
}

class PlayerAgg {
  final List<int> hitsPerDst = List<int>.filled(12, 0);
  final List<int> puttsPerDst = List<int>.filled(12, 0);
  final List<int> hitsPerSeq = <int>[];
  final List<int> puttsPerSeq = <int>[];
  int matches = 0;
}

class CompareCandidate {
  final String uid;
  final String name;
  final PlayerAgg agg;
  CompareCandidate({required this.uid, required this.name, required this.agg});
  factory CompareCandidate.empty() =>
      CompareCandidate(uid: '', name: '', agg: PlayerAgg());
}
