import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:dgputt/models/league_models.dart';
import 'package:dgputt/providers/league/active_league/active_league_provider.dart';
import 'package:dgputt/models/format_config.dart';
import 'package:dgputt/models/league_event_enums.dart';
import 'package:dgputt/services/data/convert_services.dart';
import 'package:dgputt/providers/league/active_league/event_placements.dart';
import 'package:dgputt/providers/league/active_league/leaderboard_provider.dart';
import 'package:dgputt/providers/league/active_league/stats_comparison.dart';
import 'package:dgputt/models/valid_rounds_share.dart';
import 'package:dgputt/services/data/db_service.dart';
import 'package:firebase_database/firebase_database.dart' show DataSnapshot;
import 'package:dgputt/services/league/league_stats_totals_service.dart';
import 'package:dgputt/services/league/practice_putts_service.dart';
import 'package:dgputt/services/league/season_putts_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum StatsFormatFilter {
  stormputt,
  stormputtDoubles,
  stations,
  stationsDoubles,
  cornhole,
  cornholeDoubles,
}

extension StatsFormatFilterLabels on StatsFormatFilter {
  static StatsFormatFilter? of(LeagueEvent event) => switch (event.format) {
    EventFormat.stormputt =>
      event.isDoubles
          ? StatsFormatFilter.stormputtDoubles
          : StatsFormatFilter.stormputt,
    EventFormat.stations =>
      event.isDoubles
          ? StatsFormatFilter.stationsDoubles
          : StatsFormatFilter.stations,
    EventFormat.cornhole =>
      event.isDoubles
          ? StatsFormatFilter.cornholeDoubles
          : StatsFormatFilter.cornhole,
    null => null,
  };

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

/// One event in the All events list.
class PlayedEvent {
  const PlayedEvent({
    required this.title,
    required this.format,
    required this.date,
    required this.place,
    required this.hitPercent,
    required this.averagePercent,
  });

  final String title;
  final String format;
  final DateTime? date;

  /// Null until the event is finished.
  final int? place;
  final double hitPercent;

  /// Every putt in the event, the player's own included.
  final double averagePercent;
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

  /// The load under way, or null when the numbers are up to date.
  Future<void>? _loading;

  // Data Fields
  List<Map<String, dynamic>> yourRounds = [];

  /// The player's putts and the whole league's, for the boxes at the top.
  LeagueStatsTotals totals = LeagueStatsTotals();

  /// Events the player has putted in, newest first. Only filled in Overall.
  List<PlayedEvent> playedEvents = const [];

  /// The player's putts per season, oldest first. Only filled in Overall with
  /// all seasons shown.
  List<SeasonPutts> seasonPutts = const [];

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

  /// The league average until the player picks something else.
  CompareChoice compareChoice = CompareChoice.league;

  List<PracticeRound>? _practiceRounds;
  Future<DataSnapshot>? _practiceLoad;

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

  void _updateRounds() {
    if (_disposed) return;
    if (_suspended) {
      _needsRefresh = true;
      return;
    }
    final Future<void> load = _load(++_runId);
    _loading = load;
    load.whenComplete(() {
      if (identical(_loading, load)) _loading = null;
    });
  }

  /// Done when no load is under way, also when one was cancelled or failed.
  Future<void> loaded() async {
    while (_loading != null) {
      try {
        await _loading;
      } catch (_) {
        // Reported where the load was started.
      }
    }
  }

  Future<void> _load(int run) async {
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
    final List<LeagueEvent> shownEvents = [
      for (final LeagueEvent event in leagueEvents)
        if (_matchesFormatFilter(event, formatFilter) &&
            !(seasonsEnabled &&
                seasonFilter != null &&
                seasonFilter!.isNotEmpty &&
                event.seasonId != null &&
                event.seasonId != seasonFilter))
          event,
    ];

    for (var event in shownEvents) {
      if (event.players == null) continue;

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
            'seasonId': event.seasonId,
            'round': r,
          });
        }
      });
    }

    if (_shouldAbort(run)) return;
    yourRounds = extractedRounds;
    await _processStatistics(
      shownEvents,
      LeagueStatsTotalsService.of(
        events: shownEvents,
        matches: activeLeagueProvider.eventMatches,
        uid: user,
      ),
    );
    if (_shouldAbort(run)) return;
    _safeNotify();
    _hasLoadedOnce = true;
  }

  List<PlayedEvent> _playedEvents() {
    final List<PlayedEvent> out = [
      for (final EventPutts e in totals.events)
        PlayedEvent(
          title: e.event.title ?? 'Event',
          format: [
            ?StatsFormatFilterLabels.of(e.event)?.label,
            if (e.event.eventType == EventType.bracket) 'bracket',
          ].join(' '),
          date: DateTime.tryParse(e.event.date ?? ''),
          place: e.event.finished == true
              ? EventPlacements.placeOf(
                  user,
                  event: e.event,
                  matches: activeLeagueProvider.eventMatches[e.event.id],
                )
              : null,
          hitPercent: e.player.hitPercent ?? 0,
          averagePercent: e.field.hitPercent ?? 0,
        ),
    ];
    final DateTime unknown = DateTime.fromMillisecondsSinceEpoch(0);
    return out
      ..sort((a, b) => (b.date ?? unknown).compareTo(a.date ?? unknown));
  }

  void _resetStatistics() {
    totals = LeagueStatsTotals();
    playedEvents = const [];
    seasonPutts = const [];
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
  }

  Future<void> _processStatistics(
    List<LeagueEvent> shownEvents,
    LeagueStatsTotals newTotals,
  ) async {
    if (_disposed || _suspended || !hasListeners) return;
    _resetStatistics();
    totals = newTotals;
    totalHitsPerDst = totals.player.hitsPerDst;
    totalPuttsPerDst = totals.player.puttsPerDst;
    if (formatFilter == null) {
      playedEvents = _playedEvents();
      if (showsAllSeasons) {
        seasonPutts = SeasonPuttsService.of(
          events: shownEvents,
          played: totals.events,
          seasons: activeLeagueProvider.activeLeague?.seasons ?? const [],
        );
      }
    }
    if (yourRounds.isEmpty) {
      await _buildCompareCandidates(shownEvents);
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

    await _buildCompareCandidates(shownEvents);
    if (_disposed || _suspended || !hasListeners) return;
  }

  void setFilter(String newFilter) {
    if (filter != newFilter) {
      filter = newFilter;
      _safeNotify();
    }
  }

  /// Whether events from more than one season can be on screen.
  bool get showsAllSeasons =>
      (activeLeagueProvider.activeLeague?.seasonsEnabled ?? false) &&
      (seasonFilter ?? '').isEmpty;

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

  /// Everyone else with enough rounds to say something about their putting.
  Future<void> _buildCompareCandidates(List<LeagueEvent> shownEvents) async {
    if (_disposed || _suspended || !hasListeners) return;
    final Map<String, String> dummyNames = {
      for (final LeagueEvent event in shownEvents)
        for (final MapEntry<String, dynamic> e
            in event.players?.entries ?? const <MapEntry<String, dynamic>>[])
          if (e.value case {'isDummy': true})
            e.key:
                (e.value['displayName'] as String?) ??
                (e.value['name'] as String?) ??
                e.key,
    };
    final entries = totals.byUid.entries
        .where((e) => e.key != user && e.value.rounds >= 4)
        .where((e) => e.value.hasDistances)
        .toList();
    if (_disposed || _suspended) return;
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
            putts: e.value,
          ),
        )
        .toList();
    compareCandidates.sort(
      (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
    );

    if (compareChoice.kind == CompareKind.player && comparison == null) {
      compareChoice = CompareChoice.league;
    }
  }

  void setCompareChoice(CompareChoice choice) {
    if (choice == compareChoice) return;
    compareChoice = choice;
    if (choice.uid case final String uid) unawaited(_rememberCompared(uid));
    _safeNotify();
  }

  /// What the player's numbers are shown next to, or null for nothing.
  StatsComparison? get comparison {
    final CompareChoice choice = compareChoice;
    switch (choice.kind) {
      case CompareKind.none:
        return null;
      case CompareKind.league:
        return StatsComparison(
          choice: choice,
          label: 'League average',
          shortLabel: 'League',
          putts: totals.league,
        );
      case CompareKind.practice:
        return StatsComparison(
          choice: choice,
          label: 'My practice',
          shortLabel: 'Practice',
          putts: _practiceTotals(),
        );
      case CompareKind.player:
        for (final CompareCandidate c in compareCandidates) {
          if (c.uid != choice.uid) continue;
          return StatsComparison(
            choice: choice,
            label: c.name,
            shortLabel: c.name.trim().split(RegExp(r'\s+')).first,
            putts: c.putts,
          );
        }
        return null;
    }
  }

  /// The player's putts outside leagues, in the season shown.
  ///
  /// Reads every round they have saved, so only when they are about to
  /// choose. A failed read is tried again the next time.
  Future<PuttTotals> loadPractice() async {
    if (_practiceRounds == null) {
      final Future<DataSnapshot> load = _practiceLoad ??= DbService()
          .fetchUserRounds(user);
      try {
        _practiceRounds = PracticePuttsService.parse((await load).value);
      } finally {
        _practiceLoad = null;
      }
    }
    return _practiceTotals();
  }

  PuttTotals _practiceTotals() {
    final LeagueInstance? league = activeLeagueProvider.activeLeague;
    return PracticePuttsService.total(
      _practiceRounds ?? const [],
      period: league == null
          ? null
          : PracticePuttsService.periodOf(league, seasonFilter),
    );
  }

  /// The leaderboard for the season and format shown.
  Future<List<Standing>> loadStandings() async {
    final StatsFormatFilter? format = formatFilter;
    final rows =
        await LeaderboardProvider(activeLeagueProvider: activeLeagueProvider)
            .getOverallStandings(
              seasonFilter: seasonFilter,
              formatFilter: format == null
                  ? null
                  : LeaderboardFormatFilter.values.byName(format.name),
              // As on the Leaderboard tab: a format picked on purpose counts it all.
              validRoundsShare: format == null
                  ? activeLeagueProvider.activeLeague?.validRoundsShare ??
                        ValidRoundsShare.defaultShare
                  : null,
            );
    return [
      for (final Map<String, dynamic> row in rows)
        (uid: row['uid'] as String, place: row['pos'] as int),
    ];
  }

  String get _comparedKey =>
      'statsLastCompared_${activeLeagueProvider.activeLeague?.id}';

  Future<String?> lastCompared() async =>
      (await SharedPreferences.getInstance()).getString(_comparedKey);

  Future<void> _rememberCompared(String uid) async =>
      (await SharedPreferences.getInstance()).setString(_comparedKey, uid);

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
    // A load cut short would leave the numbers half filled in, so it runs
    // again on return.
    if (_loading != null) {
      _needsRefresh = true;
      _loading = null;
    }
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
