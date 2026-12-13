import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:dgputt/models/league_models.dart';
import 'package:dgputt/providers/league/active_league/active_league_provider.dart';
import 'package:dgputt/models/format_config.dart';
import 'package:dgputt/models/league_event_enums.dart';
import 'package:dgputt/services/data/convert_services.dart';

enum StatsFormatFilter {
  stormputt,
  stormputtDoubles,
  stations,
  stationsDoubles,
  cornhole,
  cornholeDoubles,
}

extension StatsFormatFilterLabels on StatsFormatFilter {
  String get label {
    switch (this) {
      case StatsFormatFilter.stormputt:
        return 'StormPutt';
      case StatsFormatFilter.stormputtDoubles:
        return 'StormPutt Doubles';
      case StatsFormatFilter.stations:
        return 'Stations';
      case StatsFormatFilter.stationsDoubles:
        return 'Stations Doubles';
      case StatsFormatFilter.cornhole:
        return 'Cornhole';
      case StatsFormatFilter.cornholeDoubles:
        return 'Cornhole Doubles';
    }
  }
}

class YourRoundsProvider with ChangeNotifier {
  final ActiveLeagueProvider activeLeagueProvider;
  final String user;
  final ConvertServices _convert = ConvertServices();
  bool _disposed = false;
  bool _suspended = false;
  int _runId = 0;
  bool _needsRefresh = false;
  bool _hasLoadedOnce = false;

  // Data Fields
  List<Map<String, dynamic>> yourRounds = [];

  // Processed Statistics
  int totalHits = 0;
  int totalPutts = 0;
  double avgPercent = 0.0;
  double avgHits = 0.0;
  int bestRoundHits = 0;
  int worstRoundHits = 0;
  double bestRoundPercent = 0.0;
  double worstRoundPercent = 0.0;
  List<int> totalHitsPerDst = List.filled(12, 0); // Assuming 12 distances
  List<int> totalPuttsPerDst = List.filled(12, 0);
  List<Map<String, dynamic>> sortedRoundsHits = [];
  List<Map<String, dynamic>> sortedRoundsDate = [];
  String filter = 'Score'; // Default filter
  String? seasonFilter;
  StatsFormatFilter? formatFilter;
  List<CompareCandidate> compareCandidates = const [];
  String? compareUid;
  String? compareName;
  List<int> compareHitsPerDst = List<int>.filled(12, 0);
  List<int> comparePuttsPerDst = List<int>.filled(12, 0);

  YourRoundsProvider({
    required this.activeLeagueProvider,
    required this.user,
    this.seasonFilter,
    this.formatFilter,
  }) {
    final bool seasonsEnabled =
        activeLeagueProvider.activeLeague?.seasonsEnabled ?? false;
    seasonFilter = seasonsEnabled
        ? (seasonFilter ?? activeLeagueProvider.activeLeague?.activeSeasonId)
        : null;
    // Listen to changes in ActiveLeagueProvider
    activeLeagueProvider.addListener(_updateRounds);
    // Initialize rounds
    _updateRounds();
  }

  // --- Safe helpers ---------------------------------------------------------
  int _toInt(dynamic v) {
    if (v is int) return v;
    if (v is String) return int.tryParse(v) ?? 0;
    return 0;
  }

  List<int> _toIntList(dynamic listLike) {
    if (listLike is List) {
      return listLike.map<int>((e) => _toInt(e)).toList(growable: false);
    }
    return const <int>[];
  }

  int _sumList(List<int> items) {
    return items.fold<int>(0, (sum, e) => sum + e);
  }

  bool _isStationsFilter(StatsFormatFilter? filter) {
    return filter == StatsFormatFilter.stations ||
        filter == StatsFormatFilter.stationsDoubles;
  }

  bool _matchesFormatFilter(LeagueEvent event, StatsFormatFilter? filter) {
    if (filter == null) return true;
    switch (filter) {
      case StatsFormatFilter.stormputt:
        return event.format == EventFormat.stormputt &&
            event.playerMode != PlayerMode.doubles;
      case StatsFormatFilter.stormputtDoubles:
        return event.format == EventFormat.stormputt &&
            event.playerMode == PlayerMode.doubles;
      case StatsFormatFilter.stations:
        return event.format == EventFormat.stations &&
            event.playerMode != PlayerMode.doubles;
      case StatsFormatFilter.stationsDoubles:
        return event.format == EventFormat.stations &&
            event.playerMode == PlayerMode.doubles;
      case StatsFormatFilter.cornhole:
        return event.format == EventFormat.cornhole &&
            event.playerMode != PlayerMode.doubles;
      case StatsFormatFilter.cornholeDoubles:
        return event.format == EventFormat.cornhole &&
            event.playerMode == PlayerMode.doubles;
    }
  }

  Map<String, int> _roundStats(Map? round, {required bool isStations}) {
    if (round == null) return const {'hits': 0, 'putts': 0};
    if (!isStations) {
      return {'hits': _toInt(round['hits']), 'putts': _toInt(round['putts'])};
    }
    final List<int> hitsSeq = _toIntList(round['hitsPerSequence']);
    final List<int> puttsSeq = _toIntList(round['puttsPerSequence']);
    return {'hits': _sumList(hitsSeq), 'putts': _sumList(puttsSeq)};
  }

  void _updateRounds() async {
    if (_disposed) return;
    if (_suspended) {
      _needsRefresh = true;
      return;
    }
    final int run = ++_runId;
    if (_shouldAbort(run)) return;
    if (activeLeagueProvider.activeLeague == null) {
      yourRounds = [];
      _resetStatistics();
      _safeNotify();
      _hasLoadedOnce = true;
      return;
    }

    // Adds up rounds across every event in the league, which no summary can
    // answer, so this is where the events themselves get loaded. Opening the
    // league no longer pays for it.
    await activeLeagueProvider.ensureFullEventsLoaded();
    if (_shouldAbort(run)) return;

    List<LeagueEvent>? leagueEvents = activeLeagueProvider.activeLeague!.events;

    if (_shouldAbort(run) || leagueEvents == null) {
      yourRounds = [];
      _resetStatistics();
      _safeNotify();
      _hasLoadedOnce = true;
      return;
    }

    // Extract yourRounds for the specified user
    List<Map<String, dynamic>> extractedRounds = [];
    final bool seasonsEnabled =
        activeLeagueProvider.activeLeague?.seasonsEnabled ?? false;

    for (var event in leagueEvents) {
      if (event.players == null) continue;
      if (seasonsEnabled &&
          seasonFilter != null &&
          seasonFilter!.isNotEmpty &&
          event.seasonId != null &&
          event.seasonId != seasonFilter) {
        continue;
      }
      if (!_matchesFormatFilter(event, formatFilter)) {
        continue;
      }

      event.players!.forEach((k, v) {
        if (k != user) return;
        final rounds = (v is Map && v['rounds'] is List)
            ? (v['rounds'] as List)
            : const [];
        for (final r in rounds) {
          if (r is! Map) continue;
          final bool dns = _isTrueFlag(r['dns']);
          final bool dnf = _isTrueFlag(r['dnf']);
          if (dns || dnf) continue; // exclude DNS/DNF from personal rounds
          extractedRounds.add({
            'date': event.date,
            'title': event.title,
            'id': event.id,
            'format': event.format,
            'round': r,
          });
        }
      });
    }

    if (_shouldAbort(run)) return;
    yourRounds = extractedRounds;
    await _processStatistics(leagueEvents);
    if (_shouldAbort(run)) return;
    _safeNotify();
    _hasLoadedOnce = true;
  }

  void _resetStatistics() {
    totalHits = 0;
    totalPutts = 0;
    avgPercent = 0.0;
    avgHits = 0.0;
    bestRoundHits = 0;
    worstRoundHits = 0;
    bestRoundPercent = 0.0;
    worstRoundPercent = 0.0;
    totalHitsPerDst = List.filled(12, 0);
    totalPuttsPerDst = List.filled(12, 0);
    sortedRoundsHits = [];
    sortedRoundsDate = [];
    filter = 'Score';
    compareCandidates = const [];
    compareUid = null;
    compareName = null;
    compareHitsPerDst = List<int>.filled(12, 0);
    comparePuttsPerDst = List<int>.filled(12, 0);
  }

  Future<void> _processStatistics(List<LeagueEvent> leagueEvents) async {
    if (_disposed || _suspended || !hasListeners) return;
    final String? prevCompare = compareUid;
    _resetStatistics();
    if (yourRounds.isEmpty) {
      await _buildCompareCandidates(leagueEvents, prevCompare: prevCompare);
      if (_disposed || _suspended || !hasListeners) return;
      return;
    }

    final int puttsPerRound = FormatConfigUtils.totalPuttsOf(
      activeLeagueProvider.activeLeague?.events?.isNotEmpty == true
          // Loaded by the time this runs: _processStatistics asks for them.
          ? activeLeagueProvider.activeLeague?.events?.first.formatConfig
          : null,
    );

    final bool stationsFilter = _isStationsFilter(formatFilter);
    final List<int> hitsList = [];
    final List<double> percentList = [];

    // Totals
    totalHits = 0;
    totalPutts = 0;
    for (final entry in yourRounds) {
      final EventFormat? fmt = entry['format'] as EventFormat?;
      final bool isStationsRound = fmt == EventFormat.stations;
      final Map? round = entry['round'] as Map?;
      final stats = _roundStats(round, isStations: isStationsRound);
      totalHits += stats['hits'] ?? 0;
      totalPutts += stats['putts'] ?? 0;
      hitsList.add(stats['hits'] ?? 0);
      if (isStationsRound && (stats['putts'] ?? 0) > 0) {
        percentList.add((stats['hits']! / stats['putts']!) * 100);
      }
    }
    avgPercent = totalPutts > 0 ? (totalHits / totalPutts) * 100 : 0.0;
    avgHits = yourRounds.isNotEmpty ? totalHits / yourRounds.length : 0.0;

    // Best/worst
    if (hitsList.isNotEmpty) {
      bestRoundHits = hitsList.reduce((a, b) => a > b ? a : b);
      worstRoundHits = hitsList.reduce((a, b) => a < b ? a : b);
    }
    if (stationsFilter && percentList.isNotEmpty) {
      bestRoundPercent = percentList.reduce((a, b) => a > b ? a : b);
      worstRoundPercent = percentList.reduce((a, b) => a < b ? a : b);
    } else {
      bestRoundPercent = puttsPerRound > 0
          ? (bestRoundHits / puttsPerRound) * 100
          : 0.0;
      worstRoundPercent = puttsPerRound > 0
          ? (worstRoundHits / puttsPerRound) * 100
          : 0.0;
    }

    // Per-distance totals (skip index 0 like original)
    for (final round in yourRounds) {
      final EventFormat? fmt = round['format'] as EventFormat?;
      if (fmt == EventFormat.stations) {
        // Stations uses per-sequence stats; skip per-distance aggregation.
        continue;
      }
      final Map? r = round['round'] as Map?;
      if (r == null) continue;
      final List<int> hitsPerDst = _toIntList(r['hitsPerDst']);
      final List<int> puttsPerDst = _toIntList(r['puttsPerDst']);

      // Ensure accumulators are long enough
      const int neededLen = 7; // use indices 1..6 for Stormputt distances
      if (totalHitsPerDst.length < neededLen) {
        totalHitsPerDst = [
          ...totalHitsPerDst,
          ...List<int>.filled(neededLen - totalHitsPerDst.length, 0),
        ];
      }
      if (totalPuttsPerDst.length < neededLen) {
        totalPuttsPerDst = [
          ...totalPuttsPerDst,
          ...List<int>.filled(neededLen - totalPuttsPerDst.length, 0),
        ];
      }

      final int maxIdx = hitsPerDst.length < neededLen
          ? hitsPerDst.length
          : neededLen;
      for (int j = 1; j < maxIdx; j++) {
        totalHitsPerDst[j] += hitsPerDst[j];
      }
      final int maxPuttsIdx = puttsPerDst.length < neededLen
          ? puttsPerDst.length
          : neededLen;
      for (int j = 1; j < maxPuttsIdx; j++) {
        totalPuttsPerDst[j] += puttsPerDst[j];
      }
    }

    // Sorters
    sortedRoundsHits = List<Map<String, dynamic>>.from(yourRounds)
      ..sort((a, b) {
        final int ha = _toInt((a['round'] as Map?)?['hits']);
        final int hb = _toInt((b['round'] as Map?)?['hits']);
        return hb.compareTo(ha);
      });
    sortedRoundsDate = List<Map<String, dynamic>>.from(yourRounds)
      ..sort((a, b) {
        final String da = (a['date'] as String?) ?? '';
        final String db = (b['date'] as String?) ?? '';
        final DateTime ta =
            DateTime.tryParse(da) ?? DateTime.fromMillisecondsSinceEpoch(0);
        final DateTime tb =
            DateTime.tryParse(db) ?? DateTime.fromMillisecondsSinceEpoch(0);
        return tb.compareTo(ta);
      });

    await _buildCompareCandidates(leagueEvents, prevCompare: prevCompare);
    if (_disposed || _suspended || !hasListeners) return;
  }

  void setFilter(String newFilter) {
    if (filter != newFilter) {
      filter = newFilter;
      _safeNotify();
    }
  }

  void setSeasonFilter(String? seasonId) {
    if (seasonFilter != seasonId) {
      seasonFilter = seasonId;
      _updateRounds();
    }
  }

  void setFormatFilter(StatsFormatFilter? format) {
    formatFilter = format;
    _updateRounds();
  }

  Future<void> _buildCompareCandidates(
    List<LeagueEvent> leagueEvents, {
    String? prevCompare,
  }) async {
    if (_disposed || _suspended || !hasListeners) return;
    // Only show compare for Stormputt singles; otherwise clear.
    if (formatFilter != null && formatFilter != StatsFormatFilter.stormputt) {
      compareCandidates = const [];
      compareUid = null;
      compareName = null;
      compareHitsPerDst = List<int>.filled(12, 0);
      comparePuttsPerDst = List<int>.filled(12, 0);
      return;
    }

    final Map<String, PlayerAgg> aggByPlayer = {};
    final Map<String, String> dummyNames = {};
    final bool seasonsEnabled =
        activeLeagueProvider.activeLeague?.seasonsEnabled ?? false;

    for (final event in leagueEvents) {
      if (event.finished != true) continue;
      if (event.format != EventFormat.stormputt ||
          event.playerMode == PlayerMode.doubles) {
        continue;
      }
      if (seasonsEnabled &&
          seasonFilter != null &&
          seasonFilter!.isNotEmpty &&
          event.seasonId != null &&
          event.seasonId != seasonFilter) {
        continue;
      }
      final players = event.players;
      if (players == null) continue;
      players.forEach((uid, val) {
        final String pid = uid;
        final isDummy = (val is Map && (val['isDummy'] ?? false) == true);
        if (isDummy) {
          final dn =
              (val['displayName'] as String?) ??
              (val['name'] as String?) ??
              pid;
          dummyNames[pid] = dn;
        }
        final rounds = (val is Map && val['rounds'] is List)
            ? (val['rounds'] as List)
            : const [];
        for (final r in rounds) {
          if (r is! Map) continue;
          final bool dns = _isTrueFlag(r['dns']);
          final bool dnf = _isTrueFlag(r['dnf']);
          if (dns || dnf) continue;
          final hitsPerDst = _toIntList(r['hitsPerDst']);
          final puttsPerDst = _toIntList(r['puttsPerDst']);
          final agg = aggByPlayer.putIfAbsent(pid, () => PlayerAgg());
          agg.rounds += 1;
          // Stormputt uses indices 1..6 for distances in these arrays.
          const int neededLen = 7; // up to index 6
          if (agg.hitsPerDst.length < neededLen) {
            agg.hitsPerDst.addAll(
              List<int>.filled(neededLen - agg.hitsPerDst.length, 0),
            );
            agg.puttsPerDst.addAll(
              List<int>.filled(neededLen - agg.puttsPerDst.length, 0),
            );
          }
          final int maxIdx = hitsPerDst.length < neededLen
              ? hitsPerDst.length
              : neededLen;
          for (int j = 1; j < maxIdx; j++) {
            agg.hitsPerDst[j] += hitsPerDst[j];
          }
          final int maxPuttsIdx = puttsPerDst.length < neededLen
              ? puttsPerDst.length
              : neededLen;
          for (int j = 1; j < maxPuttsIdx; j++) {
            agg.puttsPerDst[j] += puttsPerDst[j];
          }
        }
      });
    }

    final entries = aggByPlayer.entries
        .where((e) => e.key != user && e.value.rounds >= 4)
        .toList();
    if (_disposed || _suspended) return;
    if (entries.isEmpty) {
      compareCandidates = const [];
      compareUid = null;
      compareName = null;
      compareHitsPerDst = List<int>.filled(12, 0);
      comparePuttsPerDst = List<int>.filled(12, 0);
      return;
    }

    final Map<String, Future<String>> futures = {};
    for (final e in entries) {
      if (!dummyNames.containsKey(e.key)) {
        futures[e.key] = _convert.getDisplayNameFromUid(e.key);
      }
    }
    final Map<String, String> displayNames = {};
    await Future.wait(
      futures.entries.map((entry) async {
        final name = await entry.value;
        if (_disposed || _suspended || !hasListeners) return;
        displayNames[entry.key] = name;
      }),
    );
    if (_disposed || _suspended || !hasListeners) return;
    dummyNames.forEach((k, v) => displayNames[k] = v);
    for (final e in entries) {
      displayNames.putIfAbsent(e.key, () => e.key);
    }

    compareCandidates = entries
        .map(
          (e) => CompareCandidate(
            uid: e.key,
            name: displayNames[e.key] ?? e.key,
            agg: e.value,
          ),
        )
        .toList();
    compareCandidates.sort(
      (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
    );

    if (_disposed || _suspended) return;
    if (prevCompare != null &&
        compareCandidates.any((c) => c.uid == prevCompare)) {
      setCompareUid(prevCompare, notify: false);
    } else {
      // Leave compare selection empty until user picks one explicitly.
      setCompareUid(null, notify: false);
    }
  }

  void setCompareUid(String? uid, {bool notify = true}) {
    compareUid = uid;
    if (uid == null) {
      compareName = null;
      compareHitsPerDst = List<int>.filled(12, 0);
      comparePuttsPerDst = List<int>.filled(12, 0);
    } else {
      final cand = compareCandidates.firstWhere(
        (c) => c.uid == uid,
        orElse: () => CompareCandidate.empty(),
      );
      compareName = cand.name;
      compareHitsPerDst = List<int>.from(cand.agg.hitsPerDst);
      comparePuttsPerDst = List<int>.from(cand.agg.puttsPerDst);
    }
    if (notify) _safeNotify();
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

  @override
  void dispose() {
    _suspended = true;
    _runId++; // cancel in-flight work
    _disposed = true;
    activeLeagueProvider.removeListener(_updateRounds);
    super.dispose();
  }

  void _safeNotify() {
    if (_disposed || _suspended || !hasListeners) return;
    notifyListeners();
  }

  void suspend() {
    _suspended = true;
    _runId++; // cancel in-flight work
  }

  void resume() {
    if (_disposed) return;
    if (_suspended) {
      _suspended = false;
    }
    if (_needsRefresh || !_hasLoadedOnce) {
      _needsRefresh = false;
      _updateRounds();
    }
  }

  bool _shouldAbort(int run) {
    return _disposed || _suspended || run != _runId;
  }
}

class PlayerAgg {
  final List<int> hitsPerDst = List<int>.filled(12, 0);
  final List<int> puttsPerDst = List<int>.filled(12, 0);
  int rounds = 0;
}

class CompareCandidate {
  final String uid;
  final String name;
  final PlayerAgg agg;
  CompareCandidate({required this.uid, required this.name, required this.agg});
  factory CompareCandidate.empty() =>
      CompareCandidate(uid: '', name: '', agg: PlayerAgg());
}
