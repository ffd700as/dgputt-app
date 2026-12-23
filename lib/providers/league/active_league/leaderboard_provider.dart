import 'package:dgputt/models/valid_rounds_share.dart';
import 'package:dgputt/models/points_system.dart';
import 'package:dgputt/models/league_models.dart';
import 'package:dgputt/providers/league/active_league/active_league_provider.dart';
import 'package:dgputt/models/league_event_enums.dart';
import 'package:dgputt/services/data/convert_services.dart';
import 'package:flutter/foundation.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:dgputt/models/format_config.dart';

enum LeaderboardFormatFilter {
  stormputt,
  stormputtDoubles,
  stations,
  stationsDoubles,
  cornhole,
  cornholeDoubles,
}

extension LeaderboardFormatFilterLabels on LeaderboardFormatFilter {
  String get label {
    switch (this) {
      case LeaderboardFormatFilter.stormputt:
        return 'StormPutt';
      case LeaderboardFormatFilter.stormputtDoubles:
        return 'StormPutt Doubles';
      case LeaderboardFormatFilter.stations:
        return 'Stations';
      case LeaderboardFormatFilter.stationsDoubles:
        return 'Stations Doubles';
      case LeaderboardFormatFilter.cornhole:
        return 'Cornhole';
      case LeaderboardFormatFilter.cornholeDoubles:
        return 'Cornhole Doubles';
    }
  }
}

class LeaderboardProvider with ChangeNotifier {
  final ConvertServices _convert = ConvertServices();
  final ActiveLeagueProvider activeLeagueProvider;

  /// Toggle to exclude dummy players from all leaderboard outputs.
  /// Set to `true` to hide dummies, `false` to include them.
  static const bool _excludeDummies = false;

  LeaderboardProvider({required this.activeLeagueProvider});

  /// Whether [event] belongs in the leaderboard under [filter].
  ///
  /// Static because it reads nothing but its arguments, which is also what
  /// lets it be tested without a league behind it.
  static bool matchesFormatFilter(
    LeagueEvent event,
    LeaderboardFormatFilter? filter,
  ) {
    // No filter is Overall, the table across every format, which an event can
    // be kept out of while still ranking on its own format's.
    if (filter == null) return event.countsInAllFormats;
    switch (filter) {
      case LeaderboardFormatFilter.stormputtDoubles:
        return event.format == EventFormat.stormputt &&
            event.playerMode == PlayerMode.doubles;
      case LeaderboardFormatFilter.stormputt:
        return event.format == EventFormat.stormputt &&
            event.playerMode != PlayerMode.doubles;
      case LeaderboardFormatFilter.stations:
        return event.format == EventFormat.stations &&
            event.playerMode != PlayerMode.doubles;
      case LeaderboardFormatFilter.stationsDoubles:
        return event.format == EventFormat.stations &&
            event.playerMode == PlayerMode.doubles;
      case LeaderboardFormatFilter.cornhole:
        return event.format == EventFormat.cornhole &&
            event.playerMode != PlayerMode.doubles;
      case LeaderboardFormatFilter.cornholeDoubles:
        return event.format == EventFormat.cornhole &&
            event.playerMode == PlayerMode.doubles;
    }
  }

  /// Whether [event] belongs to [season]. No season is all of them, and an
  /// event without one counts in every season.
  static bool matchesSeasonFilter(LeagueEvent event, String? season) =>
      (season ?? '').isEmpty ||
      event.seasonId == null ||
      event.seasonId == season;

  Future<List<Map<String, dynamic>>> getLeaderboardPlayers(
    ValidRoundsShare? validRoundsShare, {
    String? divisionFilter,
    String? seasonFilter,
    LeaderboardFormatFilter? formatFilter,
  }) async {
    // Adds up every score of every finished event, which no summary can
    // answer, so this is where the events themselves get loaded. Opening the
    // league no longer pays for it.
    final List<LeagueEvent> events = await activeLeagueProvider.fullEvents();
    if (events.isEmpty) return [];
    final league = activeLeagueProvider.activeLeague;
    if (league == null) return [];
    final List<Map<String, dynamic>> finishedEventsData = [];
    final Map<String, String> divisionIndex = _buildDivisionIndex(
      events,
      seasonFilter,
    );
    int totalLeagueRounds = 0;

    for (final leagueEvent in events) {
      if (leagueEvent.finished != true) continue;
      if (!matchesFormatFilter(leagueEvent, formatFilter)) {
        continue;
      }
      if (!matchesSeasonFilter(leagueEvent, seasonFilter)) continue;

      final playersMap = leagueEvent.players;
      if (playersMap == null) continue;

      // The rounds this event added to the league: what it was set up with,
      // or what its players actually have when that was never set.
      int eventRounds = leagueEvent.rounds ?? 0;
      if (eventRounds <= 0) {
        for (final dynamic p in playersMap.values) {
          final dynamic r = p is Map ? p['rounds'] : null;
          if (r is List && r.length > eventRounds) eventRounds = r.length;
        }
      }
      // Cornhole has matches, not rounds of hits to pick the best of.
      if (leagueEvent.format != EventFormat.cornhole) {
        totalLeagueRounds += eventRounds;
      }

      finishedEventsData.add({
        'event': leagueEvent.id,
        'finished': leagueEvent.finished,
        'divisionsEnabled': leagueEvent.divisionsEnabled,
        'players': playersMap,
        'ppr': leagueEvent.formatConfig != null
            ? FormatConfigUtils.totalPuttsOf(leagueEvent.formatConfig)
            : 0,
      });
    }

    final Map<String, Map<String, dynamic>> players = {};
    final Set<String> playerKeys = <String>{};
    final Map<String, String> dummyNames = <String, String>{};

    for (var e in finishedEventsData) {
      final Map<String, dynamic>? eventPlayers =
          e['players'] as Map<String, dynamic>?;
      if (eventPlayers == null) continue;

      eventPlayers.forEach((key, value) {
        final bool isDummy = (value['isDummy'] ?? false) as bool;
        final String? division = _divisionIn(
          e['divisionsEnabled'] as bool?,
          value,
          divisionIndex[key],
        );

        if (divisionFilter != null &&
            divisionFilter.isNotEmpty &&
            division != divisionFilter) {
          return;
        }

        // Collect dummy display names for later
        if (isDummy) {
          final String dn =
              (value['displayName'] as String?) ??
              (value['name'] as String?) ??
              key;
          dummyNames[key] = dn;
        }

        // Decide inclusion of this uid for display name lookups
        if (!_excludeDummies || !isDummy) {
          playerKeys.add(key);
        }

        // Aggregate rounds (skip DNS/DNF) - but only keep if we're including dummies or this isn't a dummy
        if (_excludeDummies && isDummy) return;

        final rounds = value['rounds'] as List<dynamic>? ?? const [];
        for (final r in rounds) {
          if (r is! Map) continue; // skip null or malformed entries
          final bool dns = (r['dns'] as bool?) ?? false;
          final bool dnf = (r['dnf'] as bool?) ?? false;
          if (dns || dnf) continue;

          final Map<String, int> entry = _roundHitsPutts(
            Map<String, dynamic>.from(r),
          );
          if (players.containsKey(key)) {
            (players[key]!['rounds'] as List<Map<String, int>>).add(entry);
          } else {
            players[key] = {
              'isDummy': isDummy,
              'rounds': <Map<String, int>>[entry],
              'division': division,
            };
          }
        }
      });
    }

    // Fetch display names in parallel, skip dummies (we already have their names)
    final Map<String, Future<String>> displayNameFutures = {};
    for (String key in playerKeys) {
      if (!(dummyNames.containsKey(key))) {
        displayNameFutures[key] = _convert.getDisplayNameFromUid(key);
      }
    }

    final Map<String, String> displayNames = {};
    await Future.wait(
      displayNameFutures.entries.map((entry) async {
        displayNames[entry.key] = await entry.value;
      }),
    );
    // Seed display names for dummies from event data (uid or provided displayName)
    dummyNames.forEach((uid, dn) {
      displayNames[uid] = dn;
    });

    // Compute the mode ppr (putts per round) across finished events as representative
    int representativePpr = 36;
    if (finishedEventsData.isNotEmpty) {
      final Map<int, int> freq = {};
      for (final e in finishedEventsData) {
        final int p = (e['ppr'] as int?) ?? 0;
        if (p <= 0) continue;
        freq[p] = (freq[p] ?? 0) + 1;
      }
      if (freq.isNotEmpty) {
        representativePpr = freq.entries
            .reduce((a, b) => a.value >= b.value ? a : b)
            .key;
      }
    }

    // Null counts every round: no share applies when a single format is picked.
    final int? validRounds = validRoundsShare?.countFor(totalLeagueRounds);

    // Transform the 'players' map into a List
    final List<Map<String, dynamic>> playersList = [];
    for (var key in players.keys) {
      final value = players[key];
      if (value == null) continue;

      final displayName = value['isDummy']
          ? (dummyNames[key] ?? key)
          : (displayNames[key] ?? 'Unknown');

      final List<Map<String, int>> roundsData = [];
      final List<dynamic>? rawRounds = value['rounds'] as List?;
      if (rawRounds != null) {
        for (final e in rawRounds) {
          if (e is! Map) continue;
          final bool dns = _isTrueFlag(e['dns']);
          final bool dnf = _isTrueFlag(e['dnf']);
          if (dns || dnf) continue; // skip DNS/DNF from all-rounds stats
          final Map<String, dynamic> raw = Map<String, dynamic>.from(e);
          roundsData.add({
            'hits': (raw['hits'] as int?) ?? 0,
            'putts': (raw['putts'] as int?) ?? 0,
          });
        }
      }
      roundsData.sort((a, b) => (b['hits'] ?? 0).compareTo(a['hits'] ?? 0));

      final List<Map<String, int>> validRoundsData =
          validRounds != null && roundsData.length >= validRounds
          ? roundsData.sublist(0, validRounds)
          : roundsData;

      final int totalHits = validRoundsData.fold(
        0,
        (sum, rd) => sum + (rd['hits'] ?? 0),
      );
      final int totalPutts = validRoundsData.fold(
        0,
        (sum, rd) => sum + (rd['putts'] ?? representativePpr),
      );
      final double avgHits = validRoundsData.isNotEmpty
          ? totalHits / validRoundsData.length
          : 0;
      final double avgPercent = totalPutts > 0
          ? (totalHits / totalPutts) * 100
          : 0;

      final Map<String, int>? bestRound = validRoundsData.isNotEmpty
          ? validRoundsData.first
          : null;
      final int bestRoundHits = bestRound?['hits'] ?? 0;
      final int bestRoundPutts = bestRound?['putts'] ?? representativePpr;
      final double bestRoundPercent = bestRoundPutts > 0
          ? (bestRoundHits / bestRoundPutts) * 100
          : 0;

      final Map<String, int>? worstRound = validRoundsData.isNotEmpty
          ? validRoundsData.last
          : null;
      final int worstRoundHits = worstRound?['hits'] ?? 0;
      final int worstRoundPutts = worstRound?['putts'] ?? representativePpr;
      final double worstRoundPercent = worstRoundPutts > 0
          ? (worstRoundHits / worstRoundPutts) * 100
          : 0;

      final int totalHitsAll = roundsData.fold(
        0,
        (sum, rd) => sum + (rd['hits'] ?? 0),
      );
      final int totalPuttsAll = roundsData.fold(
        0,
        (sum, rd) => sum + (rd['putts'] ?? 0),
      );
      final double overallHitPercent = totalPuttsAll > 0
          ? (totalHitsAll / totalPuttsAll) * 100
          : 0;

      final String? division = _normalizeDivisionCode(
        value['division'] ?? divisionIndex[key],
      );

      playersList.add({
        'player': displayName,
        'isDummy': value['isDummy'],
        'roundsData': roundsData,
        'avgHits': avgHits,
        'avgPercent': avgPercent,
        'bestRoundHits': bestRoundHits,
        'bestRoundPercent': bestRoundPercent,
        'worstRoundHits': worstRoundHits,
        'worstRoundPercent': worstRoundPercent,
        'overallHitPercent': overallHitPercent,
        'pos': 0,
        'bestRounds': totalHits,
        'rounds': roundsData.length,
        'validRounds': validRounds,
        'leagueRounds': totalLeagueRounds,
        'division': division,
      });
    }

    // Sort descending by 'bestRounds'
    playersList.sort((a, b) => b['bestRounds'].compareTo(a['bestRounds']));

    // Re-assign positions
    for (int i = 0; i < playersList.length; i++) {
      if (i == 0) {
        playersList[i]['pos'] = 1;
      } else {
        if (playersList[i - 1]['bestRounds'] == playersList[i]['bestRounds']) {
          playersList[i]['pos'] = playersList[i - 1]['pos'];
        } else {
          playersList[i]['pos'] = i + 1;
        }
      }
    }

    return playersList;
  }

  /// The sum of a player's [count] best event scores in [points].
  static int bestEventsTotal(List<int> points, int count) {
    final List<int> best = [...points]..sort((a, b) => b.compareTo(a));
    return best.take(count).fold(0, (sum, p) => sum + p);
  }

  /// Sorts [rows] in place and sets each row's `pos`.
  ///
  /// The standings view ranks on league points. The cornhole scores view shows
  /// matches, wins, losses and hit%, so it ranks on what it shows: match wins,
  /// then hit%. Rows level on every key share a position.
  static void rankStandings(
    List<Map<String, dynamic>> rows, {
    required bool byMatchWins,
  }) {
    int compare(Map<String, dynamic> a, Map<String, dynamic> b) {
      if (byMatchWins) {
        final int winCmp = ((b['matchWins'] as int?) ?? 0).compareTo(
          (a['matchWins'] as int?) ?? 0,
        );
        if (winCmp != 0) return winCmp;
      } else {
        final int pointCmp = ((b['points'] as int?) ?? 0).compareTo(
          (a['points'] as int?) ?? 0,
        );
        if (pointCmp != 0) return pointCmp;
      }
      final double aHit = (a['hitPct'] as double?) ?? -1;
      final double bHit = (b['hitPct'] as double?) ?? -1;
      return bHit.compareTo(aHit);
    }

    rows.sort(compare);
    for (int i = 0; i < rows.length; i++) {
      final bool tied = i > 0 && compare(rows[i - 1], rows[i]) == 0;
      rows[i]['pos'] = tied ? rows[i - 1]['pos'] : i + 1;
    }
  }

  /// Overall standings across all finished events in the active league.
  /// For each finished event, rank players by **total hits across valid rounds**
  /// (skipping DNS/DNF). Award points per placing from the league's points system.
  /// Then sum points per player and return a sorted leaderboard.
  /// Fetch the matches tree for a given event directly from the database.
  Future<dynamic> _fetchMatchesTree({
    required String leagueId,
    required String eventId,
  }) async {
    try {
      final DataSnapshot snap = await FirebaseDatabase.instance
          .ref()
          .child('_leagues')
          .child(leagueId)
          .child('events')
          .child(eventId)
          .child('matches')
          .get();
      return snap
          .value; // can be Map or List depending on how matches are stored
    } catch (e) {
      if (kDebugMode) {
        print(
          '[Leaderboard] _fetchMatchesTree error for $leagueId/$eventId: $e',
        );
      }
      return null;
    }
  }

  Future<List<Map<String, dynamic>>> getOverallStandings({
    String? divisionFilter,
    String? seasonFilter,
    LeaderboardFormatFilter? formatFilter,
    bool rankByMatchWins = false,
    ValidRoundsShare? validRoundsShare,
  }) async {
    // Standings add up every event in the league, so they need the events
    // themselves. This is the leaderboard's default view, and without this it
    // showed nothing until something else happened to load them.
    final List<LeagueEvent> events = await activeLeagueProvider.fullEvents();
    if (events.isEmpty) return [];
    final league = activeLeagueProvider.activeLeague;
    if (league == null) return [];
    final PointsSystem pointsSystem =
        league.pointsSystem ?? PointsSystem.standard;
    final Map<String, String> divisionIndex = _buildDivisionIndex(
      events,
      seasonFilter,
    );

    final bool cornhole = events.any((e) => e.format == EventFormat.cornhole);

    // Collect finished events and player maps
    final List<Map<String, dynamic>> finished = [];
    for (final e in events) {
      if (e.finished != true) continue;
      if (!matchesFormatFilter(e, formatFilter)) continue;
      if (!matchesSeasonFilter(e, seasonFilter)) continue;
      final players = e.players;
      if (players == null || players.isEmpty) continue;
      finished.add({'event': e.id, 'players': players, 'obj': e});
    }
    if (finished.isEmpty) return [];

    // Collect display names for all players we see across events, subject to dummy toggle
    final Map<String, String> dummyNames = <String, String>{};
    final Set<String> allUids = {};
    for (final ev in finished) {
      final map = ev['players'] as Map<String, dynamic>;
      map.forEach((uid, pdata) {
        final bool isDummy = (pdata['isDummy'] ?? false) as bool;
        final String? division = _divisionIn(
          (ev['obj'] as LeagueEvent).divisionsEnabled,
          pdata,
          divisionIndex[uid],
        );
        if (divisionFilter != null &&
            divisionFilter.isNotEmpty &&
            division != divisionFilter) {
          return;
        }
        if (!_excludeDummies || !isDummy) {
          allUids.add(uid);
        }
        if (isDummy) {
          final String dn =
              (pdata['displayName'] as String?) ??
              (pdata['name'] as String?) ??
              uid;
          // Only set if not set yet; first seen wins
          dummyNames.putIfAbsent(uid, () => dn);
        }
      });
    }
    final Map<String, String> displayNames = {};
    await Future.wait(
      allUids.map((uid) async {
        displayNames[uid] = await _convert.getDisplayNameFromUid(uid);
      }),
    );
    // Override/seed names for dummies from event data (uid or provided displayName)
    dummyNames.forEach((uid, dn) {
      displayNames[uid] = dn;
    });

    // Aggregate points across events
    final Map<String, int> pointsTotal = {};
    final Map<String, int> eventsPlayed = {};
    // Points per event, kept apart so the lowest can drop out of the total.
    final Map<String, List<int>> pointsPerEvent = {};
    final Map<String, int> eventWinsTotal = {};
    final Map<String, int> hitsTotal = {};
    final Map<String, int> attemptsTotal = {};
    final Map<String, int> matchesPlayedTotal = {};
    final Map<String, int> matchWinsTotal = {};
    final Map<String, int> matchLossesTotal = {};
    final Map<String, double> osiTotals = {};
    final Map<String, int> osiSamples = {};

    for (final ev in finished) {
      final LeagueEvent eventObj = ev['obj'] as LeagueEvent;

      final List<Map<String, dynamic>> perEvent = [];

      final bool isCornholeEvent =
          eventObj.format == EventFormat.cornhole; // per-event check
      final bool isDoublesEvent = eventObj.playerMode == PlayerMode.doubles;
      // A floating team lasts one round, so a player's place is their own and
      // never their last team's. The event is still doubles for every filter
      // and every label; only the placing is per player.
      final bool isTeamScored = isDoublesEvent && !eventObj.isFloatingTeams;
      final bool isStormputtOrStations =
          eventObj.format == EventFormat.stormputt ||
          eventObj.format == EventFormat.stations;
      final Map<String, String> memberToTeam = {};
      final Map<String, List<String>> teamMembersById = {};
      final Map<String, int> teamPlace = {};

      if (isTeamScored) {
        final Map<String, dynamic> eventPlayersMap =
            ev['players'] as Map<String, dynamic>;
        eventPlayersMap.forEach((uid, raw) {
          if (raw is! Map) return;
          final Map<String, dynamic> pdata = Map<String, dynamic>.from(raw);
          final String? pairId = (pdata['pairId'] as String?)?.trim();
          final String teamId = (pairId != null && pairId.isNotEmpty)
              ? pairId
              : uid;
          memberToTeam[uid] = teamId;
          teamMembersById.putIfAbsent(teamId, () => <String>[]).add(uid);
        });
      }

      if (isCornholeEvent) {
        // Cornhole: compute wins and score diff from matches tree
        final Map<String, int> winsRanking =
            {}; // winner flag (or score fallback)
        final Map<String, int> winsPointsOnly =
            {}; // only scored wins (no walkovers/forfeits)
        final Map<String, int> lossesPointsOnly = {}; // only scored losses
        final Map<String, int> matchesPointsOnly = {}; // W+L (points-only)
        final Map<String, int> diffs = {};
        final Map<String, int> eventHits = {};
        final Map<String, int> eventAttempts = {};
        final Map<String, List<String>> opponents = {};

        // Also accumulate overall hit% from per-match sequences (2 putts per set)
        void addSeqStats(String uid, List<dynamic>? seq) {
          if (uid == 'BYE' || uid.isEmpty) return;
          if (seq == null) return;
          int h = 0;
          int a = 0;
          for (final e in seq) {
            final int v =
                (e as num?)?.toInt() ?? 0; // each set stores hits 0..2
            if (v < 0 || v > 2) continue; // ignore invalid
            h += v;
            a += 2; // 2 attempts per set
          }
          if (h > 0 || a > 0) {
            hitsTotal[uid] = (hitsTotal[uid] ?? 0) + h;
            attemptsTotal[uid] = (attemptsTotal[uid] ?? 0) + a;
            eventHits[uid] = (eventHits[uid] ?? 0) + h;
            eventAttempts[uid] = (eventAttempts[uid] ?? 0) + a;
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

        // Fetch matches using direct DB fetch helper
        final String eventId = (ev['event'] as String);
        final dynamic matchesRoot = await _fetchMatchesTree(
          leagueId: league.id!,
          eventId: eventId,
        );
        if (kDebugMode && matchesRoot == null) {
          // ignore: avoid_print
          print(
            '[Leaderboard] Cornhole event ${eventObj.id} has no matches tree; skipping',
          );
        }

        void accumulateFromRound(dynamic roundVal) {
          if (roundVal is Map) {
            roundVal.forEach((_, matchVal) {
              if (matchVal is Map) {
                final Map p1 = (matchVal['player1'] as Map?) ?? const {};
                final Map p2 = (matchVal['player2'] as Map?) ?? const {};
                final String? u1 = p1['uid'] as String?;
                final String? u2 = p2['uid'] as String?;
                final int s1 = (p1['score'] as int?) ?? 0;
                final int s2 = (p2['score'] as int?) ?? 0;
                final bool? w1Raw = p1['winner'] == null
                    ? null
                    : (p1['winner'] == true);
                final bool? w2Raw = p2['winner'] == null
                    ? null
                    : (p2['winner'] == true);
                final List<dynamic>? seq1 = (p1['sequences'] as List?);
                final List<dynamic>? seq2 = (p2['sequences'] as List?);
                final List<Map<String, dynamic>> m1 = memberListFor(p1);
                final List<Map<String, dynamic>> m2 = memberListFor(p2);
                final List<String> team1Uids = memberUidsFor(p1);
                final List<String> team2Uids = memberUidsFor(p2);

                // Per-player Cornhole accuracy from sequences (skip BYE)
                if (m1.isNotEmpty) {
                  for (final m in m1) {
                    final String mu = m['uid']?.toString() ?? '';
                    if (mu.isEmpty || mu == 'BYE') continue;
                    addSeqStats(mu, m['sequences'] as List<dynamic>?);
                  }
                } else if (u1 != null && u1 != 'BYE') {
                  addSeqStats(u1, seq1);
                }
                if (m2.isNotEmpty) {
                  for (final m in m2) {
                    final String mu = m['uid']?.toString() ?? '';
                    if (mu.isEmpty || mu == 'BYE') continue;
                    addSeqStats(mu, m['sequences'] as List<dynamic>?);
                  }
                } else if (u2 != null && u2 != 'BYE') {
                  addSeqStats(u2, seq2);
                }

                // BYE: count as ranking win, but exclude from points-only W/L/MP
                if (u1 != null && u2 == 'BYE') {
                  for (final uid in team1Uids) {
                    winsRanking[uid] = (winsRanking[uid] ?? 0) + 1;
                  }
                  return; // nothing else to do for this match
                }
                if (u2 != null && u1 == 'BYE') {
                  for (final uid in team2Uids) {
                    winsRanking[uid] = (winsRanking[uid] ?? 0) + 1;
                  }
                  return; // nothing else to do for this match
                }

                // Non-BYE matches
                if (u1 != null && u2 != null && u1 != 'BYE' && u2 != 'BYE') {
                  if (s1 > s2) {
                    for (final uid in team1Uids) {
                      winsRanking[uid] = (winsRanking[uid] ?? 0) + 1;
                    }
                  } else if (s2 > s1) {
                    for (final uid in team2Uids) {
                      winsRanking[uid] = (winsRanking[uid] ?? 0) + 1;
                    }
                  } else if (s1 == 0 && s2 == 0) {
                    if (w1Raw == true) {
                      for (final uid in team1Uids) {
                        winsRanking[uid] = (winsRanking[uid] ?? 0) + 1;
                      }
                    } else if (w2Raw == true) {
                      for (final uid in team2Uids) {
                        winsRanking[uid] = (winsRanking[uid] ?? 0) + 1;
                      }
                    }
                  }

                  for (final uid in team1Uids) {
                    diffs[uid] = (diffs[uid] ?? 0) + (s1 - s2);
                  }
                  for (final uid in team2Uids) {
                    diffs[uid] = (diffs[uid] ?? 0) + (s2 - s1);
                  }
                }

                final bool validPlayers =
                    u1 != null && u2 != null && u1 != 'BYE' && u2 != 'BYE';

                if (validPlayers) {
                  bool counted = false;
                  if (s1 > s2) {
                    for (final uid in team1Uids) {
                      winsPointsOnly[uid] = (winsPointsOnly[uid] ?? 0) + 1;
                    }
                    for (final uid in team2Uids) {
                      lossesPointsOnly[uid] = (lossesPointsOnly[uid] ?? 0) + 1;
                    }
                    counted = true;
                  } else if (s2 > s1) {
                    for (final uid in team2Uids) {
                      winsPointsOnly[uid] = (winsPointsOnly[uid] ?? 0) + 1;
                    }
                    for (final uid in team1Uids) {
                      lossesPointsOnly[uid] = (lossesPointsOnly[uid] ?? 0) + 1;
                    }
                    counted = true;
                  }

                  if (counted) {
                    for (final uid in team1Uids) {
                      matchesPointsOnly[uid] =
                          (matchesPointsOnly[uid] ?? 0) + 1;
                    }
                    for (final uid in team2Uids) {
                      matchesPointsOnly[uid] =
                          (matchesPointsOnly[uid] ?? 0) + 1;
                    }
                  }
                }

                if (u1 != null &&
                    u2 != null &&
                    u1 != 'BYE' &&
                    u2 != 'BYE' &&
                    !(s1 == 0 && s2 == 0)) {
                  for (final uid in team1Uids) {
                    for (final opp in team2Uids) {
                      opponents.putIfAbsent(uid, () => <String>[]).add(opp);
                    }
                  }
                  for (final uid in team2Uids) {
                    for (final opp in team1Uids) {
                      opponents.putIfAbsent(uid, () => <String>[]).add(opp);
                    }
                  }
                }
              }
            });
          }
        }

        if (matchesRoot is List) {
          for (final roundVal in matchesRoot) {
            accumulateFromRound(roundVal);
          }
        } else if (matchesRoot is Map) {
          matchesRoot.forEach((_, roundVal) => accumulateFromRound(roundVal));
        } else {
          if (kDebugMode) {
            print(
              '[Leaderboard] Cornhole event ${eventObj.id} has no matches tree; skipping',
            );
          }
        }

        // Get players map for this event
        final Map<String, dynamic> eventPlayersMap =
            ev['players'] as Map<String, dynamic>;

        final Set<String> participantUids = {
          ...winsRanking.keys,
          ...winsPointsOnly.keys,
          ...lossesPointsOnly.keys,
          ...matchesPointsOnly.keys,
          ...diffs.keys,
        };

        final int roundsForEvent =
            eventObj.rounds ?? eventObj.currentRound ?? 0;
        final int osiDenominator = roundsForEvent > 0
            ? (roundsForEvent * roundsForEvent)
            : 0;

        double osiFor(String uid) {
          if (osiDenominator == 0) return 0;
          final List<String>? opps = opponents[uid];
          if (opps == null || opps.isEmpty) return 0;
          int sumOppWins = 0;
          for (final opp in opps) {
            sumOppWins += winsRanking[opp] ?? 0;
          }
          final double value = (sumOppWins / osiDenominator).clamp(0.0, 1.0);
          return value;
        }

        for (final uid in participantUids) {
          // Skip dummy players only if flag is set
          final bool isDummyFlag =
              (eventPlayersMap[uid]?['isDummy'] as bool?) ?? false;
          final String? division = _divisionIn(
            (ev['obj'] as LeagueEvent).divisionsEnabled,
            eventPlayersMap[uid],
            divisionIndex[uid],
          );
          if (divisionFilter != null &&
              divisionFilter.isNotEmpty &&
              division != divisionFilter) {
            continue;
          }
          if (_excludeDummies && isDummyFlag) {
            continue; // skip this player
          }

          final int matchCount = matchesPointsOnly[uid] ?? 0;
          final int winCount = winsPointsOnly[uid] ?? 0;
          final int lossCount = lossesPointsOnly[uid] ?? 0;
          final int matchCountPoints = matchesPointsOnly[uid] ?? 0;
          final int diff = diffs[uid] ?? 0;
          final int eventAttemptCount = eventAttempts[uid] ?? 0;
          final int eventHitCount = eventHits[uid] ?? 0;
          final double eventHitPct = eventAttemptCount > 0
              ? eventHitCount / eventAttemptCount
              : -1;
          final double eventOsi = osiFor(uid);
          perEvent.add({
            'uid': uid,
            'wins': winCount,
            'losses': lossCount,
            'matches': matchCountPoints,
            'diff': diff,
            'completed': matchCount > 0,
            'hitPct': eventHitPct,
            'osi': eventOsi,
            'division': division,
          });
        }

        // Rank: wins (using winner flag) desc, then hit%, then OSI, then diff
        perEvent.sort((a, b) {
          final int cw = (winsRanking[b['uid']] ?? 0).compareTo(
            winsRanking[a['uid']] ?? 0,
          );
          if (cw != 0) return cw;
          final double bHit = (b['hitPct'] as double?) ?? -1;
          final double aHit = (a['hitPct'] as double?) ?? -1;
          final int hitCmp = bHit.compareTo(aHit);
          if (hitCmp != 0) return hitCmp;
          final double bOsi = (b['osi'] as double?) ?? -1;
          final double aOsi = (a['osi'] as double?) ?? -1;
          final int osiCmp = bOsi.compareTo(aOsi);
          if (osiCmp != 0) return osiCmp;
          return (b['diff'] as int).compareTo(a['diff'] as int);
        });

        // Assign places (ties share place based on all tiebreakers)
        int lastWins = -1;
        double lastHitPct = -2;
        double lastOsi = -2;
        int lastDiff = -0x7FFFFFFF;
        int lastPlaceAssigned = 0;
        for (int i = 0; i < perEvent.length; i++) {
          final int w = perEvent[i]['wins'] as int;
          final double h = (perEvent[i]['hitPct'] as double?) ?? -1;
          final double o = (perEvent[i]['osi'] as double?) ?? -1;
          final int d = perEvent[i]['diff'] as int;
          if (i == 0) {
            lastPlaceAssigned = 1;
          } else {
            if (w == lastWins &&
                h == lastHitPct &&
                o == lastOsi &&
                d == lastDiff) {
              // same place
            } else {
              lastPlaceAssigned = i + 1;
            }
          }
          perEvent[i]['place'] = lastPlaceAssigned;
          lastWins = w;
          lastHitPct = h;
          lastOsi = o;
          lastDiff = d;
        }

        if (isTeamScored) {
          final Map<String, Map<String, dynamic>> teamRows = {};
          for (final row in perEvent) {
            final String uid = row['uid'] as String;
            final String? teamId = memberToTeam[uid];
            if (teamId == null || teamId.isEmpty) continue;
            teamRows.putIfAbsent(teamId, () => row);
          }
          final List<String> teamIds = teamRows.keys.toList();
          teamIds.sort((a, b) {
            final String repA = (teamMembersById[a]?.isNotEmpty ?? false)
                ? teamMembersById[a]!.first
                : (teamRows[a]!['uid'] as String);
            final String repB = (teamMembersById[b]?.isNotEmpty ?? false)
                ? teamMembersById[b]!.first
                : (teamRows[b]!['uid'] as String);
            final int winsA = winsRanking[repA] ?? 0;
            final int winsB = winsRanking[repB] ?? 0;
            if (winsA != winsB) return winsB.compareTo(winsA);
            final double osiA = (teamRows[a]!['osi'] as double?) ?? -1;
            final double osiB = (teamRows[b]!['osi'] as double?) ?? -1;
            final int osiCmp = osiB.compareTo(osiA);
            if (osiCmp != 0) return osiCmp;
            final int diffA = (teamRows[a]!['diff'] as int?) ?? 0;
            final int diffB = (teamRows[b]!['diff'] as int?) ?? 0;
            return diffB.compareTo(diffA);
          });

          int lastWins = -1;
          double lastOsi = -2;
          int lastDiff = -0x7FFFFFFF;
          int lastPlaceAssigned = 0;
          for (int i = 0; i < teamIds.length; i++) {
            final String teamId = teamIds[i];
            final String rep = (teamMembersById[teamId]?.isNotEmpty ?? false)
                ? teamMembersById[teamId]!.first
                : (teamRows[teamId]!['uid'] as String);
            final int w = winsRanking[rep] ?? 0;
            final double o = (teamRows[teamId]!['osi'] as double?) ?? -1;
            final int d = (teamRows[teamId]!['diff'] as int?) ?? 0;
            if (i == 0) {
              lastPlaceAssigned = 1;
            } else {
              if (w == lastWins && o == lastOsi && d == lastDiff) {
                // same place
              } else {
                lastPlaceAssigned = i + 1;
              }
            }
            teamPlace[teamId] = lastPlaceAssigned;
            lastWins = w;
            lastOsi = o;
            lastDiff = d;
          }
        }
      } else {
        // Standard events: compute attempts from actual putts in rounds
        final map = ev['players'] as Map<String, dynamic>;
        map.forEach((uid, pdata) {
          final bool isDummy = (pdata['isDummy'] ?? false) as bool;
          final String? division = _divisionIn(
            (ev['obj'] as LeagueEvent).divisionsEnabled,
            pdata,
            divisionIndex[uid],
          );
          if (divisionFilter != null &&
              divisionFilter.isNotEmpty &&
              division != divisionFilter) {
            return;
          }
          if (_excludeDummies && isDummy) return; // optionally exclude dummies
          final List<dynamic> rounds =
              (pdata['rounds'] as List<dynamic>?) ?? const [];
          int sumHits = 0;
          int sumPutts = 0;
          int validCount = 0;
          for (final r in rounds) {
            if (r is! Map) continue; // skip null or malformed entries
            final bool dns = _isTrueFlag(r['dns']);
            final bool dnf = _isTrueFlag(r['dnf']);
            if (dns || dnf) continue; // ignore DNS/DNF rounds entirely
            final Map<String, int> stats = _roundHitsPutts(
              Map<String, dynamic>.from(r),
            );
            sumHits += stats['hits'] ?? 0;
            sumPutts += stats['putts'] ?? 0;
            validCount++;
          }
          final bool completed =
              validCount > 0; // participated in at least one valid round
          final int attempts = sumPutts; // attempts now reflect recorded data
          perEvent.add({
            'uid': uid,
            'hits': sumHits,
            'attempts': attempts,
            'completed': completed,
            'validCount': validCount,
            'division': division,
          });
        });

        if (perEvent.isNotEmpty) {
          perEvent.sort(
            (a, b) => (b['hits'] as int).compareTo(a['hits'] as int),
          );
          int lastHits = -1;
          int lastPlaceAssigned = 0;
          for (int i = 0; i < perEvent.length; i++) {
            final int h = perEvent[i]['hits'] as int;
            if (i == 0) {
              lastPlaceAssigned = 1;
            } else {
              if (h == lastHits) {
                // same place as previous
              } else {
                lastPlaceAssigned = i + 1;
              }
            }
            perEvent[i]['place'] = lastPlaceAssigned;
            lastHits = h;
          }
        }

        if (isTeamScored) {
          final Map<String, int> teamHits = {};
          for (final row in perEvent) {
            final String uid = row['uid'] as String;
            final String? teamId = memberToTeam[uid];
            if (teamId == null) continue;
            final int hits = (row['hits'] as int?) ?? 0;
            teamHits[teamId] = (teamHits[teamId] ?? 0) + hits;
          }
          if (isStormputtOrStations) {
            teamHits.forEach((teamId, hits) {
              final int size = teamMembersById[teamId]?.length ?? 0;
              if (size == 1) {
                teamHits[teamId] = hits * 2;
              }
            });
          }
          final List<String> teamIds = teamHits.keys.toList()
            ..sort((a, b) => (teamHits[b] ?? 0).compareTo(teamHits[a] ?? 0));
          int lastHits = -1;
          int lastPlaceAssigned = 0;
          for (int i = 0; i < teamIds.length; i++) {
            final String teamId = teamIds[i];
            final int h = teamHits[teamId] ?? 0;
            if (i == 0) {
              lastPlaceAssigned = 1;
            } else {
              if (h == lastHits) {
                // same place
              } else {
                lastPlaceAssigned = i + 1;
              }
            }
            teamPlace[teamId] = lastPlaceAssigned;
            lastHits = h;
          }
        }
      }

      for (final row in perEvent) {
        final String uid = row['uid'] as String;
        // Exclude dummy players globally only if flag is set
        final Map<String, dynamic> evPlayers =
            ev['players'] as Map<String, dynamic>;
        final bool isDummyFlag = (evPlayers[uid]?['isDummy'] as bool?) ?? false;
        if (_excludeDummies && isDummyFlag) {
          continue; // skip dummy entries entirely
        }
        // Completed = participated in at least one valid unit (round or match)
        bool completed = (row['completed'] as bool?) ?? false;

        // Points & wins
        int place = row['place'] as int;
        if (isTeamScored) {
          final String? teamId = memberToTeam[uid];
          final int? teamRank = teamId == null ? null : teamPlace[teamId];
          if (teamRank != null) {
            place = teamRank;
          }
          if (!isCornholeEvent &&
              teamId != null &&
              teamMembersById.containsKey(teamId)) {
            completed = teamMembersById[teamId]!.any((memberUid) {
              final Map<String, dynamic> evPlayers =
                  ev['players'] as Map<String, dynamic>;
              final List<dynamic> rounds =
                  (evPlayers[memberUid]?['rounds'] as List<dynamic>?) ??
                  const [];
              for (final r in rounds) {
                if (r is! Map) continue;
                final bool dns = _isTrueFlag(r['dns']);
                final bool dnf = _isTrueFlag(r['dnf']);
                if (dns || dnf) continue;
                return true;
              }
              return false;
            });
          }
        }
        final int pts = pointsSystem.pointsFor(place, completed: completed);
        if (completed) {
          eventsPlayed[uid] = (eventsPlayed[uid] ?? 0) + 1;
        }
        // Finishing counts even when the floor is 0 and the place earns nothing.
        if (completed) {
          pointsTotal[uid] = (pointsTotal[uid] ?? 0) + pts;
          (pointsPerEvent[uid] ??= <int>[]).add(pts);
        }

        // Overall "wins": we count 1st-place finishes as event wins
        if (completed && place == 1) {
          eventWinsTotal[uid] = (eventWinsTotal[uid] ?? 0) + 1;
        }

        // Aggregate match totals (Cornhole only)
        final int matchCount = (row['matches'] as int?) ?? 0;
        final int matchWins = (row['wins'] as int?) ?? 0;
        final int matchLosses = (row['losses'] as int?) ?? 0;
        if (matchCount > 0 || matchWins > 0 || matchLosses > 0) {
          matchesPlayedTotal[uid] = (matchesPlayedTotal[uid] ?? 0) + matchCount;
          matchWinsTotal[uid] = (matchWinsTotal[uid] ?? 0) + matchWins;
          matchLossesTotal[uid] = (matchLossesTotal[uid] ?? 0) + matchLosses;
        }

        // Overall Hit% accumulation
        final int attempts = (row['attempts'] as int?) ?? 0;
        final int sumHits = (row['hits'] as int?) ?? 0;
        if (attempts > 0 || sumHits > 0) {
          hitsTotal[uid] = (hitsTotal[uid] ?? 0) + sumHits;
          attemptsTotal[uid] = (attemptsTotal[uid] ?? 0) + attempts;
        }
        if (cornhole) {
          final double? eventOsi = row['osi'] as double?;
          if (eventOsi != null) {
            osiTotals[uid] = (osiTotals[uid] ?? 0) + eventOsi;
            osiSamples[uid] = (osiSamples[uid] ?? 0) + 1;
          }
        }
      }
    }

    if (pointsTotal.isEmpty) return [];

    // A share of the league's events count: each player keeps their best.
    final int? validEvents = validRoundsShare?.countFor(finished.length);
    if (validEvents != null) {
      pointsPerEvent.forEach((uid, list) {
        pointsTotal[uid] = bestEventsTotal(list, validEvents);
      });
    }

    // Build final list with names and totals
    final List<Map<String, dynamic>> overall = pointsTotal.entries.map((e) {
      final uid = e.key;
      final int eventWins = eventWinsTotal[uid] ?? 0;
      final int hits = hitsTotal[uid] ?? 0;
      final int attempts = attemptsTotal[uid] ?? 0;
      final double? hitPct = attempts > 0 ? (100.0 * hits / attempts) : null;
      final int matchWins = matchWinsTotal[uid] ?? 0;
      final int matchLosses = matchLossesTotal[uid] ?? 0;
      final int matches = matchesPlayedTotal[uid] ?? (matchWins + matchLosses);
      final double? avgOsi = cornhole && (osiSamples[uid] ?? 0) > 0
          ? (osiTotals[uid]! / osiSamples[uid]!)
          : null;
      return {
        'uid': uid,
        'player': displayNames[uid] ?? uid,
        'points': e.value,
        'events': eventsPlayed[uid] ?? 0,
        'eventWins': eventWins,
        'wins': eventWins, // backwards compat
        'matches': matches,
        'matchWins': matchWins,
        'matchLosses': matchLosses,
        'hitPct': hitPct,
        'osi': avgOsi,
        'validEvents': validEvents,
        'leagueEvents': finished.length,
        'division': divisionIndex[uid],
      };
    }).toList();

    rankStandings(overall, byMatchWins: rankByMatchWins);

    return overall;
  }

  bool _isTrueFlag(dynamic value) {
    if (value is bool) return value;
    if (value is String) {
      final v = value.toLowerCase().trim();
      return v == 'true' || v == '1' || v == 'yes';
    }
    if (value is num) return value != 0;
    return false;
  }

  Map<String, int> _roundHitsPutts(Map<String, dynamic>? round) {
    if (round == null) return {'hits': 0, 'putts': 0};
    final List<dynamic>? hitsSeq = round['hitsPerSequence'] as List?;
    final List<dynamic>? puttsSeq = round['puttsPerSequence'] as List?;
    int hits = 0;
    int putts = 0;
    if (hitsSeq != null && hitsSeq.isNotEmpty) {
      hits = hitsSeq.fold<int>(
        0,
        (sum, e) => sum + ((e as num?)?.toInt() ?? 0),
      );
    } else {
      hits = (round['hits'] as num?)?.toInt() ?? 0;
    }
    if (puttsSeq != null && puttsSeq.isNotEmpty) {
      putts = puttsSeq.fold<int>(
        0,
        (sum, e) => sum + ((e as num?)?.toInt() ?? 0),
      );
    } else if (hitsSeq != null && hitsSeq.isNotEmpty) {
      putts = hitsSeq.length * 2;
    } else {
      putts = (round['putts'] as num?)?.toInt() ?? 0;
    }
    return {'hits': hits, 'putts': putts};
  }

  /// The division each player last had in the events of [season], for the
  /// events that did not use divisions.
  static Map<String, String> _buildDivisionIndex(
    List<LeagueEvent> events,
    String? season,
  ) {
    final Map<String, String> index = {};
    for (final e in events) {
      if (e.divisionsEnabled != true) continue;
      if (!matchesSeasonFilter(e, season)) continue;
      final Map<String, dynamic>? players = e.players;
      if (players == null) continue;
      players.forEach((uid, pdata) {
        final String? code = _normalizeDivisionCode(pdata['division']);
        if (code != null) {
          index[uid] = code;
        }
      });
    }
    return index;
  }

  /// The division a player has in one event. An event without divisions can
  /// still carry codes copied from an older one, so those are not trusted.
  static String? _divisionIn(
    bool? divisionsEnabled,
    dynamic player,
    String? fromSeason,
  ) {
    final dynamic own = divisionsEnabled == true && player is Map
        ? player['division']
        : null;
    return _normalizeDivisionCode(own) ?? fromSeason;
  }

  /// The divisions the leaderboard has players in under these filters. Empty
  /// until the events themselves are loaded.
  List<String> availableDivisions({
    String? seasonFilter,
    LeaderboardFormatFilter? formatFilter,
  }) => divisionsPlayed(
    activeLeagueProvider.activeLeague?.events ?? const <LeagueEvent>[],
    seasonFilter: seasonFilter,
    formatFilter: formatFilter,
  );

  static List<String> divisionsPlayed(
    List<LeagueEvent> events, {
    String? seasonFilter,
    LeaderboardFormatFilter? formatFilter,
  }) {
    final Map<String, String> index = _buildDivisionIndex(events, seasonFilter);
    final Set<String> codes = {
      for (final LeagueEvent e in events)
        if (e.finished == true &&
            matchesFormatFilter(e, formatFilter) &&
            matchesSeasonFilter(e, seasonFilter))
          for (final MapEntry<String, dynamic> p
              in (e.players ?? const <String, dynamic>{}).entries)
            ?_divisionIn(e.divisionsEnabled, p.value, index[p.key]),
    };
    return codes.toList()..sort();
  }

  static String? _normalizeDivisionCode(dynamic raw) {
    if (raw == null) return null;
    final String code = raw.toString().trim().toUpperCase();
    if (code.isEmpty) return null;
    return code;
  }
}
