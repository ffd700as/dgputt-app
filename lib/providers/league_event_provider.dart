import 'dart:convert';
import 'dart:async';
import 'dart:math';

import 'package:dgputt/models/check_in_mode.dart';
import 'package:dgputt/models/event_message.dart';
import 'package:dgputt/models/league_event_enums.dart';
import 'package:dgputt/models/event_location.dart';
import 'package:dgputt/models/league_models.dart';
import 'package:dgputt/models/round.dart';
import 'package:dgputt/models/round_timer.dart';
import 'package:dgputt/services/data/save_round.dart';
import 'package:dgputt/services/league/league_event_service.dart';
import 'package:dgputt/services/league/league_next_event_service.dart';
import 'package:dgputt/services/league/swiss_feasibility_controller.dart';
import 'package:dgputt/services/league/swiss_pairing_service.dart';
import 'package:dgputt/services/league/swiss_rematch_planner.dart';
import 'package:dgputt/services/league/cornhole_match_service.dart';
import 'package:dgputt/services/league/event_summary_mirror.dart';
import 'package:dgputt/services/league/event_score_guard.dart';
import 'package:dgputt/services/league/cornhole_match_setup_service.dart';
import 'package:dgputt/services/league/cornhole_pairing_orchestrator_service.dart';
import 'package:dgputt/services/league/floating_teams_service.dart';
import 'package:dgputt/services/league/rating_balanced_pairing_service.dart';
import 'package:dgputt/services/compete/rating/player_rating_lookup.dart';
import 'package:dgputt/services/league/auto_check_in_service.dart';
import 'package:dgputt/services/league/event_timer_service.dart';
import 'package:dgputt/services/league/cornhole_results_service.dart';
import 'package:dgputt/services/league/cornhole_standings_service.dart';
import 'package:dgputt/services/league/field_results_rating_service.dart';
import 'package:dgputt/services/league/league_service.dart';
import 'package:dgputt/services/league/league_event_card_service.dart';
import 'package:dgputt/services/league/league_last_rated_event_service.dart';
import 'package:dgputt/screens/league/views/event/components/share/league_event_share.dart';
import 'package:dgputt/services/league/grouping_service.dart';
import 'package:dgputt/services/league/grouping_coordinator_service.dart';
import 'package:dgputt/services/league/round_save_planner.dart';
import 'package:dgputt/services/league/round_save_result.dart';
import 'package:dgputt/services/league/stations/bracket_stats_rounds.dart';
import 'package:dgputt/services/league/stations/stations_stats_round.dart';
import 'package:dgputt/services/league/score_entry_gate_service.dart';
import 'package:dgputt/services/league/bracket_winner_propagation_service.dart';
import 'package:dgputt/services/league/bracket_state_service.dart';
import 'package:dgputt/models/match_rules.dart';
import 'package:dgputt/services/league/bracket_match_rule_service.dart';
import 'package:dgputt/services/league/bracket_score_service.dart';
import 'package:dgputt/services/league/bracket_match_resolution_service.dart';
import 'package:dgputt/services/league/bracket_persistence_service.dart';
import 'package:dgputt/services/league/bracket_progression_planner.dart';
import 'package:dgputt/services/league/bracket_sync_service.dart';
import 'package:dgputt/services/league/bracket_generation_service.dart';
import 'package:dgputt/services/league/player_copy_service.dart';
import 'package:dgputt/services/league/player_enrollment_service.dart';
import 'package:dgputt/services/league/doubles_team_service.dart';
import 'package:dgputt/models/cornhole_models.dart';
import 'package:dgputt/constants/team_names.dart';
import 'package:dgputt/utils/map_utils.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:dgputt/providers/league/active_league/active_league_provider.dart';
import 'package:provider/provider.dart';
import 'package:dgputt/models/format_config.dart';
import 'package:dgputt/services/league/stations/format_config_service.dart';
import 'package:dgputt/services/league/stations/round_format_groups.dart';
import 'package:shared_preferences/shared_preferences.dart';

/*
 * LeagueEventProvider
 *
 * Manages the state and logic for a league event including:
 * - Event registration and check-in/out.
 * - Handling event state transitions (not started, ongoing, finished).
 * - Countdown timer and check-in scheduling.
 * - Group generation and round management.
 * - Synchronization with Firebase realtime database.
 *
 * It listens for Firebase updates, parses event data, updates player rounds,
 * and notifies UI changes via ChangeNotifier.
 */

/// How Cornhole entrants are matched against each other each round.
///
/// [float] belongs to floating-teams doubles, where the entrants are redrawn
/// every round and so carry no record for Swiss to seed on and no stable seat
/// for a Round Robin epoch.
enum PairingMode { swiss, roundRobin, float }

enum TeamClearResult {
  cleared,
  clearedAndMatchesDeleted,
  blockedScoringStarted,
  noPair,
}

/// A bracket match's scores, and its winner once it is decided.
typedef _BracketMatchState = ({
  int scoreA,
  int scoreB,
  bool started,
  String winnerId,
});

/// A round on its way to a player's statistics. [stations] holds the details
/// of a Stations round.
typedef _PlayerStatsRound = ({
  String uid,
  Round round,
  Map<String, Object?>? stations,
});

class LeagueEventProvider extends ChangeNotifier {
  static const Duration _eventWriteTimeout = Duration(seconds: 20);

  final Random _nameRng = Random();

  StreamSubscription<DatabaseEvent>? _eventSubscription;
  StreamSubscription<DatabaseEvent>? _bracketMatchesSubscription;
  String? _lastEventMetaSignature;
  final LeagueEventService eventService = LeagueEventService();
  final LeagueService leagueService = LeagueService();
  final LeagueNextEventService _nextEventService = LeagueNextEventService();
  final LeagueLastRatedEventService _lastRatedEventService =
      LeagueLastRatedEventService();
  final FormatConfigService _formatCfgService = FormatConfigService();
  ActiveLeagueProvider? _activeLeagueProv;
  LeagueInstance? _leagueDefaults;

  bool isLoading = true;
  bool isSaving = false;
  bool isCreatingNewRound = false;

  Round newRound = Round(
    uid: '',
    hitsPerDst: [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0],
    puttsPerDst: [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0],
    hitsPerSequence: [],
    puttsPerSequence: [],
    putts: 0,
    hits: 0,
    game: 'stormputt',
    tags: ['League'],
    group: 0,
    finished: false,
    dnf: false,
    dns: false,
  );

  LeagueEvent? activeEvent;
  DatabaseReference? eventRef;
  CornholeMatchService? _cornholeService;
  final BracketStateService _bracketStateService = BracketStateService();
  final BracketMatchRuleService _bracketMatchRuleService =
      BracketMatchRuleService();
  final BracketScoreService _bracketScoreService = BracketScoreService();
  final BracketMatchResolutionService _bracketMatchResolutionService =
      BracketMatchResolutionService();
  final BracketStatsRounds _bracketStatsRounds = BracketStatsRounds();
  final BracketPersistenceService _bracketPersistenceService =
      BracketPersistenceService();
  final BracketSyncService _bracketSyncService = const BracketSyncService();
  final BracketGenerationService _bracketGenerationService =
      const BracketGenerationService();
  final PlayerCopyService _playerCopyService = PlayerCopyService();
  final PlayerEnrollmentService _playerEnrollmentService =
      PlayerEnrollmentService();
  final CornholeMatchSetupService _cornholeMatchSetupService =
      CornholeMatchSetupService();
  final CornholePairingOrchestratorService _cornholePairingOrchestratorService =
      CornholePairingOrchestratorService();
  final GroupingCoordinatorService _groupingCoordinatorService =
      GroupingCoordinatorService();
  final DoublesTeamService _doublesTeamService = DoublesTeamService();
  final ScoreEntryGateService _scoreEntryGateService =
      const ScoreEntryGateService();
  String? uid;
  List<LeaguePlayer> players = [];
  List<LeaguePlayer> checkedInPlayers = [];

  Map<String, Map<String, dynamic>> playerAdditionalData = {};
  Map<String, String> pairNames = {};
  Map<String, String> pairDivisions = {};

  List<int> groupNumbers = [];

  // Round-scoped groups: groupsByRound[roundIndex][groupNo] => group map
  Map<int, Map<int, Map<String, dynamic>>> groupsByRound = {};

  EventRegistrationState regState = EventRegistrationState.closed;
  EventState eventState = EventState.notStarted;
  EventType eventType = EventType.classic;
  EventFormat eventFormat = EventFormat.stormputt;
  PlayerMode playerMode = PlayerMode.singles;
  DoublesPairingMode doublesPairingMode = DoublesPairingMode.manual;

  bool regOpen = false;
  bool finished = false;
  bool ongoing = false;
  bool started = false;

  bool registered = false;
  bool checkIn = false;

  /// How players are checked in, read from the event.
  CheckInMode checkInMode = CheckInMode.none;

  /// Whether this player gets a Check In button of their own. False when an
  /// admin does the checking in.
  bool get playerCanCheckInThemselves => checkInMode.playersCheckInThemselves;
  bool checkedIn = false;
  bool checkedOut = false;

  bool areCurrentRoundFinished = false;
  bool displayGroups = false;

  int limit = 99;
  int currentRound = 0;
  int currentPlayerRound = 0;

  /// Fires once when a Flex event's end time passes, so the score button goes
  /// away on an open screen without waiting for some other change.
  Timer? _flexEndTimer;

  /// Play time per round, keyed by 0-based round index.
  Map<int, RoundTimer> roundTimers = {};
  int rounds = 1;
  int regRound = 0;

  double saveProgress = 0.0;

  int activePlayerIndex = 0;

  // Cornhole-only state
  PairingMode pairingMode = PairingMode.swiss;
  int rrEpochStartRound = 0;
  int rrEpochSize = 0;
  List<String> rrSeatOrder = <String>[]; // includes 'BYE' when odd
  Map<int, List<CornholeMatch>> matchesPerRound = {};
  int dstIndex = 0; // Cornhole distance index (per-event fixed)
  bool swissNoMoreRounds = false;

  // TD Messages state
  List<EventMessage> eventMessages = [];
  Set<String> _readMessageIds = {};
  bool _isSyncingBracketProgression = false;
  bool _bracketChangedWhileSyncing = false;

  /// Number of unread messages for this event.
  int get unreadMessageCount {
    return eventMessages.where((m) => !_readMessageIds.contains(m.id)).length;
  }

  /// Mark all messages as read.
  Future<void> markAllMessagesAsRead() async {
    for (final msg in eventMessages) {
      _readMessageIds.add(msg.id);
    }
    notifyListeners();
    await _persistReadMessageIds();
  }

  Future<void> _persistReadMessageIds() async {
    final eventId = activeEvent?.id;
    if (eventId == null) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(
      'readMessages_$eventId',
      _readMessageIds.toList(),
    );
  }

  Future<void> _loadReadMessageIds() async {
    final eventId = activeEvent?.id;
    if (eventId == null) return;
    final prefs = await SharedPreferences.getInstance();
    final List<String>? stored = prefs.getStringList('readMessages_$eventId');
    if (stored != null) {
      _readMessageIds = stored.toSet();
    }
  }

  void _parseMessages(Map<String, dynamic>? messagesData) {
    if (messagesData == null) {
      eventMessages = [];
      return;
    }
    eventMessages =
        messagesData.entries
            .map((e) => EventMessage.fromFirebase(e.key, e.value))
            .toList()
          ..sort((a, b) => b.timestamp.compareTo(a.timestamp)); // newest first
  }

  void _log(String msg) {
    if (kDebugMode) {
      // ignore: avoid_print
      print('[LeagueEventProvider:${activeEvent?.id ?? 'no-event'}] $msg');
    }
  }

  /// Returns the current stations count for Stations format, or requiredPuttsPerStation length as fallback.
  int _currentStationsCount() {
    if (eventFormat != EventFormat.stations) {
      return requiredPuttsPerStation.length; // fallback for non-stations
    }
    final FormatConfig? cfg = _eventCfg;
    final int fromCfg = cfg?.stations.length ?? 0;
    // Fallback to requiredPuttsPerStation if config is missing
    return fromCfg > 0 ? fromCfg : requiredPuttsPerStation.length;
  }

  // --- Grouping behavior flags (event-scoped) ---

  /// True when this event should use grouping logic/UI.
  bool get allowsGrouping => activeEvent?.allowsGrouping ?? false;

  bool get isDoubles => playerMode == PlayerMode.doubles;

  /// True where teams are redrawn every round rather than fixed for the event.
  ///
  /// Cornhole only: no other format generates matches per round here, so no
  /// other format has a round to redraw teams for.
  bool get isFloatingTeams =>
      isDoubles &&
      eventFormat == EventFormat.cornhole &&
      doublesPairingMode == DoublesPairingMode.float;

  String? pairNameForId(String? pairId) {
    return _doublesTeamService.pairNameForId(pairNames, pairId);
  }

  String? pairDivisionForId(String? pairId) {
    return _doublesTeamService.pairDivisionForId(
      pairDivisions: pairDivisions,
      pairId: pairId,
      normalizeDivision: _playerEnrollmentService.normalizeDivisionValue,
    );
  }

  bool get allDoublesPaired {
    // Floating teams are drawn as the round is created, so there is never a
    // roster of unpaired players to gate setup on.
    if (isFloatingTeams) return true;
    return _doublesTeamService.allDoublesPaired(
      isDoubles: isDoubles,
      roster: _pairingRoster,
    );
  }

  String? pairIdForUid(String? uid) {
    return _doublesTeamService.pairIdForUid(players, uid);
  }

  LeaguePlayer? pairMateForUid(String? uid) {
    return _doublesTeamService.pairMateForUid(players, uid);
  }

  /// Floating teams carry no name, so they read as "Erlend & Jonathan".
  String get _teamLabelSeparator => isFloatingTeams
      ? DoublesTeamService.floatingSeparator
      : DoublesTeamService.defaultSeparator;

  String pairLabelForPlayer(LeaguePlayer player) {
    return _doublesTeamService.pairLabelForPlayer(
      player: player,
      players: players,
      pairNames: pairNames,
      separator: _teamLabelSeparator,
    );
  }

  String? effectiveDivisionForPlayer(LeaguePlayer player) {
    if (isDoubles) {
      final String? teamDivision = pairDivisionForId(player.pairId);
      if (teamDivision != null) return teamDivision;
    }
    return _playerEnrollmentService.normalizeDivisionValue(player.division);
  }

  String teamLabelForMembers(List<LeaguePlayer> members, {String? pairId}) {
    return _doublesTeamService.teamLabelForMembers(
      members: members,
      // A floating team's pair node is never given a name, so this falls
      // through to the members either way; the guard keeps it explicit.
      pairNames: isFloatingTeams ? const <String, String>{} : pairNames,
      pairId: pairId,
      separator: _teamLabelSeparator,
    );
  }

  /// The lines a team's name is shown over: its given name on one line, or,
  /// when it has none, one player per line as a floating team does.
  List<String> teamNameLines(List<String> memberNames, {String? pairId}) {
    final String? name = isFloatingTeams ? null : pairNameForId(pairId);
    if (name != null) return <String>[name];
    final List<String> names = <String>[
      for (final String n in memberNames)
        if (n.trim().isNotEmpty) n.trim(),
    ];
    if (names.length == 1) return <String>['${names.first} single'];
    return names.take(2).toList();
  }

  LeaguePlayer? _playerForUid(String uid) {
    for (final p in players) {
      if (p.uid == uid) return p;
    }
    return null;
  }

  String _letterKeyForName(String? name) {
    final String trimmed = (name ?? '').trim();
    if (trimmed.isEmpty) return 'A';
    final String letter = trimmed[0].toUpperCase();
    if (kTeamNameAdjectivesByLetter.containsKey(letter) &&
        kTeamNameNounsByLetter.containsKey(letter)) {
      return letter;
    }
    return 'A';
  }

  String? _randomTeamNameForNames(String? first, String? second) {
    if (first == null || second == null) return null;
    final String adjKey = _letterKeyForName(first);
    final String nounKey = _letterKeyForName(second);
    final List<String> adjs =
        kTeamNameAdjectivesByLetter[adjKey] ??
        kTeamNameAdjectivesByLetter['A']!;
    final List<String> nouns =
        kTeamNameNounsByLetter[nounKey] ?? kTeamNameNounsByLetter['A']!;

    const int maxLen = 14;
    final int attempts = adjs.length * nouns.length;
    for (int i = 0; i < attempts; i++) {
      final String adj = adjs[_nameRng.nextInt(adjs.length)];
      final String noun = nouns[_nameRng.nextInt(nouns.length)];
      final String name = '$adj $noun';
      if (name.length <= maxLen) {
        return name;
      }
    }

    return '${adjs.first} ${nouns.first}';
  }

  String? _randomTeamNameForPairId(String pairId) {
    final members = players.where((p) => p.pairId == pairId).toList();
    if (members.length < 2) return null;
    final String firstName =
        members[0].displayName ?? members[0].uid ?? 'Player';
    final String secondName =
        members[1].displayName ?? members[1].uid ?? 'Player';
    return _randomTeamNameForNames(firstName, secondName);
  }

  List<LeaguePlayer> collapsePairs(List<LeaguePlayer> source) {
    if (!isDoubles) return source;
    final Map<String, LeaguePlayer> byPair = {};
    for (final p in source) {
      final String key = (p.pairId != null && p.pairId!.isNotEmpty)
          ? p.pairId!
          : 'solo:${p.uid ?? p.displayName ?? 'unknown'}';
      byPair.putIfAbsent(key, () => p);
    }
    return byPair.values.toList();
  }

  List<LeaguePlayer> get checkedInTeams => collapsePairs(checkedInPlayers);

  bool get _enforceCheckInForTeams {
    if (checkIn) return true;
    return players.any(
      (p) => (p.checkedIn ?? false) || (p.checkedOut ?? false),
    );
  }

  List<LeaguePlayer> get _pairingRoster {
    if (!_enforceCheckInForTeams) return players;
    return players
        .where((p) => (p.checkedIn ?? false) && !(p.checkedOut ?? false))
        .toList();
  }

  bool _isCheckedInUid(String uid) {
    final LeaguePlayer? player = _playerForUid(uid);
    if (player == null) return false;
    return (player.checkedIn ?? false) && !(player.checkedOut ?? false);
  }

  List<LeaguePlayer> availablePairCandidates({String? forUid}) {
    final String? uidLocal = forUid ?? uid;
    final Set<String> openSolos = openSoloTeamUids.toSet();
    return _pairingRoster.where((p) {
      if (p.uid == null) return false;
      if (p.uid == uidLocal) return false;
      if (p.pairId != null && p.pairId!.isNotEmpty) {
        // A player on their own is waiting for a partner, so they can still
        // be picked: their single team is taken apart as the pair is made.
        return openSolos.contains(p.uid);
      }
      return true;
    }).toList();
  }

  /// Pair id -> members, for every team on the roster.
  Map<String, List<String>> get _teamMembersByPairId {
    final Map<String, List<String>> byPair = <String, List<String>>{};
    for (final LeaguePlayer p in players) {
      final String? pid = p.pairId;
      final String? puid = p.uid;
      if (pid == null || pid.isEmpty || puid == null) continue;
      byPair.putIfAbsent(pid, () => <String>[]).add(puid);
    }
    return byPair;
  }

  /// Players who are a team on their own.
  List<String> get soloTeamUids => <String>[
    for (final List<String> members in _teamMembersByPairId.values)
      if (members.length == 1) members.first,
  ];

  /// Players on their own whose team has not scored yet. They go back into
  /// any draw or manual pairing, so a late arrival gets a partner instead of
  /// a second single team appearing.
  List<String> get openSoloTeamUids =>
      soloTeamUids.where((u) => !teamHasStartedScoringForUid(u)).toList();

  bool _teamDrawBusy = false;

  /// True while a draw or a clear is being written, so a second tap (or a
  /// second admin) cannot write a competing set of teams at the same time.
  bool get teamDrawBusy => _teamDrawBusy;

  /// True when the last draw had to take apart a single team that already
  /// had matches, which deleted the match setup.
  bool lastTeamDrawResetMatches = false;

  /// Writes [teams] in one update. Any single team in [reopenedUids] is taken
  /// apart in the same write, so local state is never read half way through.
  Future<void> _commitTeams(
    List<List<String>> teams, {
    Set<String> reopenedUids = const <String>{},
  }) async {
    final DatabaseReference? ref = eventRef;
    if (ref == null) return;
    final Map<String, Object?> updates = <String, Object?>{};
    final String now = DateTime.now().toIso8601String();

    bool reopenedInMatches = false;
    for (final String solo in reopenedUids) {
      final String? pid = pairIdForUid(solo);
      if (pid == null) continue;
      updates['_pairs/$pid'] = null;
      updates['_players/$solo/pairId'] = null;
      if (allowsGrouping && rounds > 0) {
        for (int i = 0; i < rounds; i++) {
          updates['_players/$solo/rounds/$i/group'] = 0;
        }
      }
      if (eventFormat == EventFormat.cornhole &&
          _teamIsInAnyMatch(pid, <String>{solo})) {
        reopenedInMatches = true;
      }
    }

    for (final List<String> team in teams) {
      if (team.isEmpty || team.length > 2) continue;
      final String? pairId = ref.child('_pairs').push().key;
      if (pairId == null) continue;
      updates['_pairs/$pairId/createdAt'] = now;
      for (final String member in team) {
        updates['_pairs/$pairId/members/$member'] = true;
        updates['_players/$member/pairId'] = pairId;
      }
    }
    if (updates.isEmpty) return;
    if (reopenedInMatches) updates['matches'] = null;
    await ref.update(updates);
    lastTeamDrawResetMatches = reopenedInMatches;
    if (reopenedInMatches) {
      matchesPerRound = {};
      notifyListeners();
    }
  }

  bool _teamIsInAnyMatch(String pid, Set<String> memberUids) {
    bool sideBelongsToTeam(Map<String, dynamic> side) {
      final String? sideUid = side['uid']?.toString();
      if (sideUid != null && sideUid == pid) return true;
      final dynamic members = side['members'];
      if (members is List) {
        for (final dynamic m in members) {
          if (m is! Map) continue;
          final String? mUid = m['uid']?.toString();
          if (mUid != null && memberUids.contains(mUid)) return true;
        }
      }
      return false;
    }

    for (final List<CornholeMatch> matches in matchesPerRound.values) {
      for (final CornholeMatch match in matches) {
        if (sideBelongsToTeam(match.player1) ||
            sideBelongsToTeam(match.player2)) {
          return true;
        }
      }
    }
    return false;
  }

  Future<void> createPairWith({
    required String partnerUid,
    String? forUid,
  }) async {
    final String? a = forUid ?? uid;
    if (a == null || eventRef == null || a == partnerUid) return;
    if (_enforceCheckInForTeams &&
        (!_isCheckedInUid(a) || !_isCheckedInUid(partnerUid))) {
      return;
    }
    // Each side must be free: unpaired, or alone on a team nobody has scored
    // for. Anything else would put a third player on a team.
    final Set<String> openSolos = openSoloTeamUids.toSet();
    final Set<String> reopened = <String>{};
    for (final String member in <String>[a, partnerUid]) {
      if (pairIdForUid(member) == null) continue;
      if (!openSolos.contains(member)) return;
      reopened.add(member);
    }
    await _commitTeams(<List<String>>[
      <String>[a, partnerUid],
    ], reopenedUids: reopened);
  }

  Future<void> setPairName({
    required String pairId,
    required String name,
  }) async {
    if (eventRef == null) return;
    // A blank name is the default, the two players, so the node goes away
    // rather than holding an empty string.
    final String trimmed = name.trim();
    await eventRef!
        .child('_pairs/$pairId/name')
        .set(trimmed.isEmpty ? null : trimmed);
  }

  Future<void> setPairDivision({
    required String pairId,
    String? division,
  }) async {
    if (eventRef == null) return;
    final String? normalized = _playerEnrollmentService.normalizeDivisionValue(
      division,
    );
    await eventRef!.child('_pairs/$pairId/division').set(normalized);
    if (normalized == null) {
      pairDivisions.remove(pairId);
    } else {
      pairDivisions[pairId] = normalized;
    }
    notifyListeners();
  }

  String? generateRandomTeamNameForPairId(String pairId) {
    return _randomTeamNameForPairId(pairId);
  }

  bool teamHasStartedScoringForUid(String uid) {
    final String? pid = pairIdForUid(uid);
    if (pid == null) return false;
    final Set<String> memberUids = <String>{
      for (final p in players)
        if (p.pairId == pid && p.uid != null) p.uid!,
    };
    if (memberUids.isEmpty) {
      memberUids.add(uid);
    }

    bool hasListProgress(dynamic raw) {
      if (raw is! List) return false;
      for (final dynamic e in raw) {
        if ((int.tryParse('$e') ?? 0) > 0) return true;
      }
      return false;
    }

    for (final LeaguePlayer player in players) {
      final String puid = player.uid ?? '';
      if (!memberUids.contains(puid)) continue;
      final List<Round>? rs = player.rounds;
      if (rs == null) continue;
      for (final Round r in rs) {
        if ((r.hits ?? 0) > 0 || (r.putts ?? 0) > 0) return true;
        if (hasListProgress(r.hitsPerSequence) ||
            hasListProgress(r.puttsPerSequence) ||
            hasListProgress(r.tieBreakHitsPerSequence) ||
            hasListProgress(r.tieBreakPuttsPerSequence)) {
          return true;
        }
      }
    }

    bool sideBelongsToTeam(Map<String, dynamic> side) {
      final String? sideUid = side['uid']?.toString();
      if (sideUid != null && sideUid == pid) return true;
      final dynamic members = side['members'];
      if (members is List) {
        for (final dynamic m in members) {
          if (m is! Map) continue;
          final String? mUid = m['uid']?.toString();
          if (mUid != null && memberUids.contains(mUid)) return true;
        }
      }
      return false;
    }

    for (final List<CornholeMatch> matches in matchesPerRound.values) {
      for (final CornholeMatch match in matches) {
        if (!sideBelongsToTeam(match.player1) &&
            !sideBelongsToTeam(match.player2)) {
          continue;
        }
        if (_sideHasEnteredScores(match.player1) ||
            _sideHasEnteredScores(match.player2) ||
            (match.started ?? false) ||
            (match.finished ?? false)) {
          return true;
        }
      }
    }
    return false;
  }

  Future<TeamClearResult> clearPairForUid(
    String uid, {
    bool force = false,
  }) async {
    if (eventRef == null) return TeamClearResult.noPair;
    final String? pid = pairIdForUid(uid);
    if (pid == null) return TeamClearResult.noPair;
    if (!force && teamHasStartedScoringForUid(uid)) {
      return TeamClearResult.blockedScoringStarted;
    }
    final LeaguePlayer? mate = pairMateForUid(uid);
    final Set<String> memberUids = <String>{
      for (final p in players)
        if (p.pairId == pid && p.uid != null) p.uid!,
    };
    bool teamIsAssignedInMatches = false;

    bool sideBelongsToTeam(Map<String, dynamic> side) {
      final String? sideUid = side['uid']?.toString();
      if (sideUid != null && sideUid == pid) return true;
      final dynamic members = side['members'];
      if (members is List) {
        for (final dynamic m in members) {
          if (m is! Map) continue;
          final String? mUid = m['uid']?.toString();
          if (mUid != null && memberUids.contains(mUid)) return true;
        }
      }
      return false;
    }

    if (eventFormat == EventFormat.cornhole) {
      for (final matches in matchesPerRound.values) {
        for (final match in matches) {
          if (sideBelongsToTeam(match.player1) ||
              sideBelongsToTeam(match.player2)) {
            teamIsAssignedInMatches = true;
            break;
          }
        }
        if (teamIsAssignedInMatches) break;
      }
    }

    final List<String> members = <String>[
      uid,
      if (mate?.uid != null) mate!.uid!,
    ];
    final Map<String, Object?> updates = {
      '_players/$uid/pairId': null,
      '_pairs/$pid': null,
    };
    if (mate?.uid != null) {
      updates['_players/${mate!.uid}/pairId'] = null;
    }
    if (allowsGrouping && rounds > 0) {
      for (final memberUid in members) {
        for (int i = 0; i < rounds; i++) {
          updates['_players/$memberUid/rounds/$i/group'] = 0;
        }
      }
    }
    if (teamIsAssignedInMatches) {
      updates['matches'] = null;
    }
    await eventRef!.update(updates);
    if (teamIsAssignedInMatches) {
      matchesPerRound = {};
      notifyListeners();
      return TeamClearResult.clearedAndMatchesDeleted;
    }
    return TeamClearResult.cleared;
  }

  /// Puts [uid] on a team alone. Refused when someone else is already on
  /// their own: two singles should be one pair, not two single teams.
  Future<void> createSingleTeamForUid(String uid) async {
    if (eventRef == null) return;
    if (pairIdForUid(uid) != null) return;
    if (_enforceCheckInForTeams && !_isCheckedInUid(uid)) return;
    if (soloTeamUids.isNotEmpty) return;
    await _commitTeams(<List<String>>[
      <String>[uid],
    ]);
  }

  /// Everyone a draw may place: the unpaired, plus anyone alone on a team
  /// that has not scored yet, who goes back in before the rest are drawn.
  List<LeaguePlayer> _drawPool() {
    final Set<String> openSolos = openSoloTeamUids.toSet();
    return _pairingRoster.where((p) {
      final String? puid = p.uid;
      if (puid == null) return false;
      if (p.pairId == null || p.pairId!.isEmpty) return true;
      return openSolos.contains(puid);
    }).toList();
  }

  /// Players a draw would place right now, the reopened single included.
  int get drawPoolCount => _drawPool().length;

  /// Players with no team at all on the pairing roster.
  int get unpairedRosterCount => _pairingRoster
      .where((p) => p.uid != null && (p.pairId == null || p.pairId!.isEmpty))
      .length;

  /// Removes every team in the event. Refused while any team has scored,
  /// unless [force]. Cornhole matches go too, since they point at the teams.
  Future<TeamClearResult> clearAllTeams({bool force = false}) async {
    final DatabaseReference? ref = eventRef;
    if (ref == null || _teamDrawBusy) return TeamClearResult.noPair;
    final List<String> paired = <String>[
      for (final LeaguePlayer p in players)
        if (p.uid != null && (p.pairId?.isNotEmpty ?? false)) p.uid!,
    ];
    if (paired.isEmpty) return TeamClearResult.noPair;
    if (!force && anyTeamHasStartedScoring) {
      return TeamClearResult.blockedScoringStarted;
    }

    _teamDrawBusy = true;
    notifyListeners();
    try {
      final Map<String, Object?> updates = <String, Object?>{'_pairs': null};
      for (final String member in paired) {
        updates['_players/$member/pairId'] = null;
        if (allowsGrouping && rounds > 0) {
          for (int i = 0; i < rounds; i++) {
            updates['_players/$member/rounds/$i/group'] = 0;
          }
        }
      }
      final bool hadMatches =
          eventFormat == EventFormat.cornhole &&
          matchesPerRound.values.any((m) => m.isNotEmpty);
      if (hadMatches) updates['matches'] = null;
      await ref.update(updates);
      if (hadMatches) {
        matchesPerRound = {};
        return TeamClearResult.clearedAndMatchesDeleted;
      }
      return TeamClearResult.cleared;
    } finally {
      _teamDrawBusy = false;
      notifyListeners();
    }
  }

  bool get anyTeamHasStartedScoring {
    final Set<String> seen = <String>{};
    for (final LeaguePlayer p in players) {
      final String? pid = p.pairId;
      final String? puid = p.uid;
      if (pid == null || pid.isEmpty || puid == null) continue;
      if (!seen.add(pid)) continue;
      if (teamHasStartedScoringForUid(puid)) return true;
    }
    return false;
  }

  final RatingBalancedPairingService _ratingPairingService =
      const RatingBalancedPairingService();

  /// Pairs everyone still unpaired by putting rating, strongest with weakest.
  ///
  /// Returns what it had to work with, so the caller can say plainly how many
  /// players carried no rating into the draw. Players who are already on a
  /// team are left alone, exactly as [generateRandomPairs] leaves them.
  Future<RatingBalancedDraw?> generateRatingBalancedPairs() async {
    if (eventRef == null || _teamDrawBusy) return null;
    final List<LeaguePlayer> pool = _drawPool();
    if (unpairedRosterCount == 0) return null;

    _teamDrawBusy = true;
    lastTeamDrawResetMatches = false;
    notifyListeners();
    try {
      // One read each, in parallel: the ratings live outside the event.
      final Map<String, int?> ratings = <String, int?>{};
      await Future.wait(
        pool.map((p) async {
          final String uid = p.uid!;
          ratings[uid] = await PlayerRatingLookup.currentRating(uid);
        }),
      );

      final RatingBalancedDraw draw = _ratingPairingService.draw(
        players: pool,
        ratings: ratings,
      );
      await _commitTeams(<List<String>>[
        for (final RatingBalancedTeam team in draw.teams)
          <String>[
            for (final LeaguePlayer m in team.members)
              if (m.uid != null) m.uid!,
          ],
      ], reopenedUids: _reopenedIn(pool));
      return draw;
    } finally {
      _teamDrawBusy = false;
      notifyListeners();
    }
  }

  /// Draws teams at random from the unpaired players. Anyone alone on a team
  /// that has not scored goes back into the draw first, so there is never
  /// more than one single team.
  Future<void> generateRandomPairs({String? createdByUid}) async {
    if (eventRef == null || _teamDrawBusy) return;
    final List<LeaguePlayer> pool = _drawPool();
    if (unpairedRosterCount == 0) return;

    _teamDrawBusy = true;
    lastTeamDrawResetMatches = false;
    notifyListeners();
    try {
      final List<String> uids = <String>[for (final p in pool) p.uid!]
        ..shuffle();
      await _commitTeams(<List<String>>[
        for (int i = 0; i < uids.length; i += 2)
          uids.sublist(i, i + 2 > uids.length ? uids.length : i + 2),
      ], reopenedUids: _reopenedIn(pool));
    } finally {
      _teamDrawBusy = false;
      notifyListeners();
    }
  }

  Set<String> _reopenedIn(List<LeaguePlayer> pool) => <String>{
    for (final LeaguePlayer p in pool)
      if (p.uid != null && (p.pairId?.isNotEmpty ?? false)) p.uid!,
  };

  bool adminRegisterScoreView = false;
  int adminRegisterScoreGroup = -1;
  String adminRegisterScoreMatchId = '';

  bool showCheckIn = false;
  Future<void> _rosterMutationFence = Future<void>.value();

  Completer<void>? _initialLoadCompleter;

  // Timer service handles countdown + check-in scheduling
  final EventTimerService _timerService = EventTimerService();
  final SwissFeasibilityController _swissCtrl = SwissFeasibilityController();
  bool _pendingSwissRosterRecheck =
      false; // run recheck after next snapshot builds checkedInPlayers

  // Getters for formatted time components
  int get days => _timerService.remainingTime.inDays;
  int get hours => _timerService.remainingTime.inHours % 24;
  int get minutes => _timerService.remainingTime.inMinutes % 60;
  String get description => activeEvent?.description ?? '';

  /// Round whose format the format getters below read. Null means the
  /// event's current format, which the newest round plays. Set it with
  /// [inRound].
  int? _scopeRound;

  /// Runs [body] with the format getters reading round [roundIndex]'s
  /// format. A station format can change between rounds (the win condition
  /// can't), so anything about one round's stations, putts or points reads
  /// that round's own format. Null keeps the enclosing round.
  T inRound<T>(int? roundIndex, T Function() body) {
    final int? previous = _scopeRound;
    _scopeRound = roundIndex ?? previous;
    try {
      return body();
    } finally {
      _scopeRound = previous;
    }
  }

  /// Format played in round [roundIndex] (the event's format when the round
  /// has none of its own).
  FormatConfig? formatConfigForRound(int? roundIndex) =>
      activeEvent?.formatConfigForRound(roundIndex);

  /// Round (0-based) open on the score entry screen, null while it's
  /// closed: the format getters then read that round's format. Kept apart
  /// from [regRound], which goes back to the event's current round on every
  /// database update; in a flex event a player can be rounds ahead of it.
  int? _registerRound;

  /// Score entry opens on round [roundIndex] (0-based), or closes (null):
  /// see [_registerRound].
  void setRegisterRound(int? roundIndex) => _registerRound = roundIndex;

  /// Round the format getters read: [inRound]'s, else the round being
  /// entered, else null for the event's current format.
  int? get _formatRound => _scopeRound ?? _registerRound;

  FormatConfig? get _eventCfg =>
      activeEvent?.formatConfigForRound(_formatRound);

  /// Most stations any round plays, for tables showing every round.
  int get maxStationsCount {
    final LeagueEvent? event = activeEvent;
    if (event == null) return 0;
    int most = event.formatConfig?.stations.length ?? 0;
    for (final FormatConfig f in event.roundFormats.values) {
      most = max(most, f.stations.length);
    }
    return most;
  }

  /// Format of the round in scope (see [inRound]): the round being entered
  /// on the score entry screen, else the event's current format.
  FormatConfig? get roundFormat => _eventCfg;

  /// Index of [round] among its player's rounds, or null when it isn't a
  /// stored round (or none has a format of its own).
  int? _roundIndexOf(Round? round) {
    if (round == null || !(activeEvent?.hasRoundFormats ?? false)) return null;
    return _locate(round)?.index;
  }

  /// Required putts per station for the active event (model-driven).
  List<int> get requiredPuttsPerStation =>
      activeEvent?.requiredPuttsPerStationForRound(_formatRound) ??
      const <int>[6, 6, 6, 6, 6, 6];

  List<int> get stationWeights {
    final event = activeEvent;
    if (event == null) return const <int>[];
    final weights = event.stationWeightsForRound(_formatRound);
    if (weights.isNotEmpty) return weights;
    final puttsLen = requiredPuttsPerStation.length;
    if (puttsLen == 0) return const <int>[];
    return List<int>.filled(puttsLen, 1, growable: false);
  }

  /// Format of a stations event that ends on a target score. Bracket
  /// events always play all stations, so they never count.
  FormatConfig? get _targetCfg {
    if (eventFormat != EventFormat.stations) return null;
    if (eventType == EventType.bracket) return null;
    final FormatConfig? cfg = _eventCfg;
    return (cfg != null && cfg.isCyclingRound) ? cfg : null;
  }

  /// True when rounds cycle the stations until decided: a target score or
  /// HORSE. Most round handling (laps, end station, cut-back) is shared.
  bool get isTargetRound => _targetCfg != null;

  /// True for the Survival win condition, any variant (HORSE included):
  /// misses cost lives, last player left wins.
  bool get isHorseRound => _targetCfg?.isHorse ?? false;

  /// Results tables show the score where the hit percentage usually goes
  /// in Time, where the time fills the score column. (Survival shows its
  /// score in the score column and the letters or lives there.)
  bool get showsScoreInPercentColumn => isTimeRound;

  /// Column header for the Survival letters or lives.
  String get horseColumnLabel =>
      (_ruleCfg?.usesWord ?? false) ? 'Letters' : 'Lives';

  /// Survival with increasing distance: the score shown is the distance
  /// reached, the station a player went out on (or last played).
  bool get survivalShowsDistance =>
      horseScoring && (_ruleCfg?.isIncreasingSurvival ?? false);

  /// Header for the Survival score column.
  String get survivalScoreHeader =>
      survivalShowsDistance ? 'Distance' : 'Score';

  /// Distance reached after [entered] station sequences, in the
  /// player's [standardLabels] for standard distances; '–' before any.
  String survivalDistanceText(int entered, List<String> standardLabels) {
    final FormatConfig? cfg = _ruleCfg;
    if (cfg == null || entered <= 0 || cfg.stations.isEmpty) return '–';
    return cfg.stationDistanceText(
          cfg.stationAtSequence(entered - 1),
          standardLabels,
        ) ??
        '–';
  }

  /// Survival score cell: [points], or with increasing distance the
  /// distance reached: in one round on tab [tabIndex], or the furthest
  /// over all rounds on the total. [roundsByPlayer] holds one player's
  /// rounds, or each team member's (the team's is the furthest).
  String survivalScoreLabel(
    List<List<Round>> roundsByPlayer, {
    required bool total,
    required int tabIndex,
    required int points,
    required List<String> standardLabels,
  }) {
    return inRound(total ? null : tabIndex - 1, () {
      if (!survivalShowsDistance) return '$points';
      int furthest = 0;
      for (final List<Round> rounds in roundsByPlayer) {
        final Iterable<Round> picked = total
            ? rounds
            : (tabIndex >= 1 && tabIndex <= rounds.length
                  ? <Round>[rounds[tabIndex - 1]]
                  : const <Round>[]);
        for (final Round r in picked) {
          final int entered = targetProgressFor(r)?.entered ?? 0;
          if (entered > furthest) furthest = entered;
        }
      }
      return survivalDistanceText(furthest, standardLabels);
    });
  }

  /// Gauntlet: each player climbs the ladder of stations and back down on
  /// their own; fewest putts wins.
  bool get isGauntletRound => _ruleCfg?.isGauntlet ?? false;

  /// Where [round]'s player stands on the Gauntlet ladder, or null outside
  /// Gauntlet.
  GauntletState? gauntletStateFor(Round? round) {
    return inRound(_roundIndexOf(round), () {
      final FormatConfig? cfg = _ruleCfg;
      if (cfg == null || !cfg.isGauntlet || round == null) return null;
      return cfg.gauntletState(
        List<int>.from((round.hitsPerSequence ?? const <int>[]).cast<int>()),
        List<int>.from((round.puttsPerSequence ?? const <int>[]).cast<int>()),
      );
    });
  }

  /// Each player putts from their own station on an attempt page: Gauntlet
  /// and Score by makes, in events and brackets alike.
  bool get ownStationRound => _ruleCfg?.perPlayerStation ?? false;

  /// Station (0-based) [round]'s player putts from on attempt page
  /// [sequence], from their own attempts before it (Gauntlet, Score by
  /// makes). Otherwise the page's station.
  int ownStationFor(Round? round, int sequence) {
    final FormatConfig? cfg = _ruleCfg;
    if (cfg == null || !cfg.perPlayerStation || round == null) {
      return stationIndexForSequence(sequence);
    }
    return cfg.ownStationAt(
      List<int>.from((round.hitsPerSequence ?? const <int>[]).cast<int>()),
      List<int>.from((round.puttsPerSequence ?? const <int>[]).cast<int>()),
      sequence,
    );
  }

  /// Putts [round]'s player takes on attempt page [sequence]: their own
  /// station's (Gauntlet, Score by makes).
  int ownPuttsFor(Round round, int sequence) {
    final FormatConfig? cfg = _ruleCfg;
    if (cfg == null || !cfg.perPlayerStation) return 0;
    return cfg.stations[ownStationFor(round, sequence)].putts;
  }

  /// Where [round]'s player putts from on attempt page [sequence], as score
  /// entry shows it next to their name: 'S3 · 7 m ↑' (↓ on the way down),
  /// or 'Done' once they've come back down before this attempt. Score by
  /// makes adds the points per hit: 'S6 · 10 m · 10 pts'.
  String ownStationLabel(
    Round round,
    int sequence,
    List<String> standardLabels,
  ) {
    final FormatConfig? cfg = _ruleCfg;
    if (cfg == null || !cfg.perPlayerStation) return '';
    if (cfg.isByMakes) {
      final int at = ownStationFor(round, sequence);
      return _stationText(cfg, at, standardLabels, cfg.stations[at].weight);
    }
    final GauntletState st = cfg.gauntletState(
      List<int>.from((round.hitsPerSequence ?? const <int>[]).cast<int>()),
      List<int>.from((round.puttsPerSequence ?? const <int>[]).cast<int>()),
      limit: sequence,
    );
    if (st.finishedAt != null) return 'Done';
    if (st.outOfAttempts) return 'Out of attempts';
    // There and back: which way they're heading.
    final String arrow = cfg.gauntletThereAndBack
        ? (st.goingUp ? ' ↑' : ' ↓')
        : '';
    return '${_stationText(cfg, st.station, standardLabels, null)}$arrow';
  }

  /// 'S3 · 7 m': station [index]'s key and a challenge station's own label,
  /// else its distance, plus [pointsPerHit] when given.
  String _stationText(
    FormatConfig cfg,
    int index,
    List<String> standardLabels,
    int? pointsPerHit,
  ) {
    final StationDef station = cfg.stations[index];
    final String label = (station.labelOverride ?? '').trim();
    final String detail = label.isNotEmpty
        ? label
        : (cfg.stationDistanceText(station, standardLabels) ?? '');
    return [
      FormatConfig.autoLabel(index),
      if (detail.isNotEmpty) detail,
      if (pointsPerHit != null)
        '$pointsPerHit pt${pointsPerHit == 1 ? '' : 's'}',
    ].join(' · ');
  }

  /// Gauntlet score cell: putts taken, in one round on tab [tabIndex] or
  /// over all rounds on the total. [roundsByPlayer] holds one player's
  /// rounds, or each team member's (added up).
  String gauntletPuttsLabel(
    List<List<Round>> roundsByPlayer, {
    required bool total,
    required int tabIndex,
  }) {
    int sum = 0;
    bool any = false;
    for (final List<Round> rounds in roundsByPlayer) {
      final Iterable<Round> picked = total
          ? rounds
          : (tabIndex >= 1 && tabIndex <= rounds.length
                ? <Round>[rounds[tabIndex - 1]]
                : const <Round>[]);
      for (final Round r in picked) {
        final GauntletState? st = gauntletStateFor(r);
        if (st == null || st.attempts == 0) continue;
        sum += st.putts;
        any = true;
      }
    }
    return any ? '$sum' : '–';
  }

  /// The format being played with a HORSE-style, target or Time rule: an
  /// event's, or a bracket match rule's.
  FormatConfig? get _ruleCfg => _targetCfg ?? bracketMatchRuleCfg;

  /// HORSE or Survival scoring (one point per hit, misses cost lives), in
  /// events and brackets alike.
  bool get horseScoring => _ruleCfg?.isHorse ?? false;

  /// Survival scoring: misses are entered, in events and brackets alike.
  bool get survivalScoring => _ruleCfg?.isSurvival ?? false;

  /// Survival, lose missed putts: a player putts with the putts they (or
  /// their team) have left, in events and brackets alike.
  bool get losePuttsScoring => _ruleCfg?.isLosePutts ?? false;

  /// Putts at a station vary per player (Survival, make every putt or lose
  /// missed putts), so anything entered completes the station.
  /// Gauntlet too: each player putts their own station's putts.
  bool get variablePuttsScoring =>
      survivalScoring ||
      losePuttsScoring ||
      ownStationRound ||
      exactTargetScoring;

  /// Stations repeat (S1..Sn, S1..Sn, ...) until the round or match is
  /// decided: target score, HORSE and Survival, in events and brackets.
  bool get stationsRepeat => _ruleCfg?.isCyclingRound ?? false;

  /// Survival: misses [player] can still enter at station page [sequence]
  /// of round [roundIndex] before going out. Counts their (in doubles,
  /// their team's) misses on earlier stations and anything their partner
  /// already entered here, leaving out [player]'s own entry on this page.
  /// A one-player team's misses count double, so they have half as many.
  /// In a bracket the team is their match side, [matchSide].
  int survivalMissesLeft(
    LeaguePlayer player,
    int roundIndex,
    int sequence,
    Round current, {
    Map<String, dynamic>? matchSide,
  }) {
    return inRound(roundIndex, () {
      final FormatConfig? cfg = _ruleCfg;
      if (cfg == null || !cfg.isSurvival) return 0;
      return _livesLeft(
        cfg,
        player,
        roundIndex,
        sequence,
        current,
        matchSide: matchSide,
        endAt: sequence + 1,
      );
    });
  }

  /// Lose missed putts: putts [player] has at station page [sequence] of
  /// round [roundIndex]. Their (in doubles, their team's shared) lives
  /// left when the station starts: misses there, by anyone, count from the
  /// next station. A one-player team's misses count double. 0 is out.
  int losePuttsAvailable(
    LeaguePlayer player,
    int roundIndex,
    int sequence,
    Round current, {
    Map<String, dynamic>? matchSide,
  }) {
    return inRound(roundIndex, () {
      final FormatConfig? cfg = _ruleCfg;
      if (cfg == null || !cfg.isLosePutts) return 0;
      return _livesLeft(
        cfg,
        player,
        roundIndex,
        sequence,
        current,
        matchSide: matchSide,
        endAt: sequence,
      );
    });
  }

  /// Target score hit exactly, in events and brackets alike.
  bool get exactTargetScoring => _ruleCfg?.isExactTarget ?? false;

  /// Exact target: putts [player] takes at station page [sequence] of
  /// round [roundIndex]: the fewest that can still reach the target from
  /// their (in doubles, their team's) points before the station, the
  /// station's putts at most. [current] is [player]'s own round.
  int exactPuttsAvailable(
    LeaguePlayer player,
    int roundIndex,
    int sequence,
    Round current, {
    Map<String, dynamic>? matchSide,
  }) {
    return inRound(roundIndex, () {
      final FormatConfig? cfg = _ruleCfg;
      if (cfg == null || !cfg.isExactTarget) return 0;
      final ({int points, int factor}) before = _exactPointsBefore(
        cfg,
        player,
        roundIndex,
        sequence,
        current,
        matchSide: matchSide,
      );
      return cfg.exactPuttsAt(
        cfg.stationIndexForSequence(sequence),
        cfg.targetScore - before.points,
        factor: before.factor,
      );
    });
  }

  /// Exact target: points [player] (or their team) has to go before page
  /// [sequence], shown by their name: '3 left'.
  String exactLeftLabel(
    LeaguePlayer player,
    int roundIndex,
    int sequence,
    Round current, {
    Map<String, dynamic>? matchSide,
  }) {
    return inRound(roundIndex, () {
      final FormatConfig? cfg = _ruleCfg;
      if (cfg == null || !cfg.isExactTarget) return '';
      final int left =
          cfg.targetScore -
          _exactPointsBefore(
            cfg,
            player,
            roundIndex,
            sequence,
            current,
            matchSide: matchSide,
          ).points;
      return '$left left';
    });
  }

  /// Exact target: [player]'s (or their team's) points over the stations
  /// before [sequence], and how many times each point counts.
  ({int points, int factor}) _exactPointsBefore(
    FormatConfig cfg,
    LeaguePlayer player,
    int roundIndex,
    int sequence,
    Round current, {
    Map<String, dynamic>? matchSide,
  }) {
    List<int> ints(List? src) => List<int>.from((src ?? const []).cast<int>());
    final List<({List<int> hits, List<int> putts, List<int>? masks})> team;
    final int factor;
    if (bracketMatchRuleCfg != null && matchSide != null) {
      final List<Map<String, dynamic>> members = [
        for (final Map<String, dynamic> m in _bracketMatchRuleService.membersOf(
          matchSide,
          doubles: isDoubles,
        ))
          (!isDoubles || m['uid']?.toString() == player.uid)
              ? {
                  ...m,
                  'sequences': ints(current.hitsPerSequence),
                  'puttsPerSequence': ints(current.puttsPerSequence),
                  'madePerSequence': current.madePerSequence,
                }
              : m,
      ];
      final MatchSide side = _bracketMatchRuleService.sideOf(
        isDoubles ? {'members': members} : members.first,
        doubles: isDoubles,
      );
      team = [
        for (final MatchMember m in side.members)
          (hits: m.hits, putts: m.putts, masks: m.masks),
      ];
      factor = side.factor;
    } else if (isDoubles) {
      final List<LeaguePlayer> mates = _teamOf(player);
      team = [
        for (final LeaguePlayer m in mates)
          () {
            final Round? r = m.uid == player.uid
                ? current
                : _roundAt(m, roundIndex);
            return (
              hits: ints(r?.hitsPerSequence),
              putts: ints(r?.puttsPerSequence),
              masks: r?.madePerSequence,
            );
          }(),
      ];
      factor = mates.length == 1 ? 2 : 1;
    } else {
      team = [
        (
          hits: ints(current.hitsPerSequence),
          putts: ints(current.puttsPerSequence),
          masks: current.madePerSequence,
        ),
      ];
      factor = 1;
    }
    return (
      points: cfg.exactWalk(team, factor: factor, limit: sequence).points,
      factor: factor,
    );
  }

  /// Lives [player] (or their team) has left over the stations before
  /// [endAt], leaving out [player]'s own entry on page [sequence].
  int _livesLeft(
    FormatConfig cfg,
    LeaguePlayer player,
    int roundIndex,
    int sequence,
    Round current, {
    Map<String, dynamic>? matchSide,
    required int endAt,
  }) {
    List<int> without(List? src) {
      final List<int> l = List<int>.from((src ?? const []).cast<int>());
      if (sequence < l.length) l[sequence] = 0;
      return l;
    }

    final int misses;
    final int factor;
    if (bracketMatchRuleCfg != null && matchSide != null) {
      // The side's members, with [player]'s own lists from [current].
      final List<Map<String, dynamic>> members = [
        for (final Map<String, dynamic> m in _bracketMatchRuleService.membersOf(
          matchSide,
          doubles: isDoubles,
        ))
          (!isDoubles || m['uid']?.toString() == player.uid)
              ? {
                  ...m,
                  'sequences': without(current.hitsPerSequence),
                  'puttsPerSequence': without(current.puttsPerSequence),
                }
              : m,
      ];
      final MatchSide side = _bracketMatchRuleService.sideOf(
        isDoubles ? {'members': members} : members.first,
        doubles: isDoubles,
      );
      misses = cfg
          .teamHorseProgress(
            [
              for (final MatchMember m in side.members)
                (hits: m.hits, putts: m.putts),
            ],
            endAt: endAt,
            soloCountsDouble: isDoubles,
          )
          .misses;
      factor = side.factor;
    } else {
      final Round copy = Round(
        hitsPerSequence: without(current.hitsPerSequence),
        puttsPerSequence: without(current.puttsPerSequence),
      );
      misses =
          targetProgressFor(
            copy,
            owner: player,
            roundIndex: roundIndex,
            endAt: endAt,
          )?.misses ??
          0;
      factor = isDoubles && _teamOf(player).length == 1 ? 2 : 1;
    }
    final int left = cfg.lives - misses;
    if (left <= 0) return 0;
    return (left + factor - 1) ~/ factor;
  }

  /// HORSE / Survival in a bracket: [matchSide]'s shared progress (letters,
  /// lives, knock-out) from the match data.
  TargetProgress? bracketHorseProgress(Map<String, dynamic>? matchSide) {
    final FormatConfig? cfg = bracketMatchRuleCfg;
    if (cfg == null || !cfg.isHorse || matchSide == null) return null;
    final MatchSide side = _bracketMatchRuleService.sideOf(
      matchSide,
      doubles: isDoubles,
    );
    return cfg.teamHorseProgress([
      for (final MatchMember m in side.members) (hits: m.hits, putts: m.putts),
    ], soloCountsDouble: isDoubles);
  }

  /// [bracketHorseProgress] as the Letters / Lives cell shows it.
  String bracketMissesLabel(Map<String, dynamic>? matchSide) {
    final TargetProgress? p = bracketHorseProgress(matchSide);
    if (p == null) return '';
    return bracketMatchRuleCfg!.missesLabel(p.misses);
  }

  /// Format of a timed stations event: the Time win condition, or Score
  /// with equal scores settled on time.
  FormatConfig? get _timeCfg {
    // Brackets included: each player's clock lives on their own round there
    // too, and the match rule compares the sides' times.
    if (eventFormat != EventFormat.stations) return null;
    final FormatConfig? cfg = _eventCfg;
    return (cfg != null && cfg.isTimed) ? cfg : null;
  }

  /// True for the Time win condition: lowest time wins.
  bool get isTimeRound => _timeCfg?.isTimeRound ?? false;

  /// True when rounds run against the clock (Start, clock, time per
  /// round): Time, or Score settled on time.
  bool get isTimedRound => _timeCfg != null;

  /// Score with equal scores settled on time.
  bool get isScoreTiesOnTime => _timeCfg?.isScoreTiesOnTime ?? false;

  /// A timed round with one clock for the whole round.
  bool get isContinuousTime => _timeCfg?.isContinuousTime ?? false;

  /// The clock right now: banked time plus a running stretch. Per station
  /// that's the current station's clock; continuous, the round's.
  /// With a time limit the clock never goes past the limit.
  int clockMs(Round round, {int? nowMs}) {
    final int now = nowMs ?? DateTime.now().millisecondsSinceEpoch;
    final int? started = round.timerStartedAt;
    final int ms =
        (round.timeBankedMs ?? 0) + (started != null ? now - started : 0);
    final FormatConfig? cfg = _timeCfg;
    if (cfg != null && cfg.isTimeLimit && ms > cfg.timeLimitMs) {
      return cfg.timeLimitMs;
    }
    return ms;
  }

  /// Score with a time limit: one clock per round, stations repeat until
  /// it runs out, most points wins.
  bool get isTimeLimitRound => _timeCfg?.isTimeLimit ?? false;

  /// The time limit in ms, or 0 without one.
  int get timeLimitMs {
    final FormatConfig? cfg = _timeCfg;
    return (cfg != null && cfg.isTimeLimit) ? cfg.timeLimitMs : 0;
  }

  /// Time limit: true once [round]'s clock has run out.
  bool isTimeUp(Round round, {int? nowMs}) {
    final int limit = timeLimitMs;
    return limit > 0 && roundTimeMs(round, nowMs: nowMs) >= limit;
  }

  /// Time limit: station sequences that count for [round] once its clock
  /// ran out (the station putted at the buzzer is the last); null while
  /// time is left, or without a time limit.
  int? timeLimitEndFor(Round? round) {
    final FormatConfig? cfg = _ruleCfg ?? _timeCfg;
    if (cfg == null || !cfg.isTimeLimit || round == null) return null;
    return cfg.timeLimitEndAt(round.timePerSequence, roundTimeMs(round));
  }

  /// True once the round is saved: its time is fixed from then on.
  bool isTimeLocked(Round round) => round.timeTotalMs != null;

  /// Time spent in [round]: the fixed total once saved, otherwise what the
  /// clock shows (per station: the stations done plus the current one).
  int roundTimeMs(Round round, {int? nowMs}) {
    if (round.timeTotalMs != null) return round.timeTotalMs!;
    if (isContinuousTime) return clockMs(round, nowMs: nowMs);
    final int done = (round.timePerSequence ?? const <int>[]).fold<int>(
      0,
      (a, b) => a + b,
    );
    return done + clockMs(round, nowMs: nowMs);
  }

  /// Seconds added per missed putt in a Time round.
  int get missPenaltySeconds => _timeCfg?.effectiveMissPenaltySeconds ?? 0;

  /// Missed putts in [round]: putts taken minus hits, over every station.
  int roundMisses(Round round) {
    final List<int> hits = List<int>.from(
      (round.hitsPerSequence ?? const <int>[]).cast<int>(),
    );
    final List<int> putts = List<int>.from(
      (round.puttsPerSequence ?? const <int>[]).cast<int>(),
    );
    int misses = 0;
    for (int i = 0; i < putts.length; i++) {
      final int h = i < hits.length ? hits[i] : 0;
      if (putts[i] > h) misses += putts[i] - h;
    }
    return misses;
  }

  /// A Time round counts once every station is entered and the clock has
  /// stopped (continuous: fixed on save).
  bool isTimeRoundFinished(Round round) {
    return inRound(_roundIndexOf(round), () {
      if ((round.putts ?? 0) < totalPuttsRequired) return false;
      return round.timeTotalMs != null || round.timerStartedAt == null;
    });
  }

  /// Time plus miss penalties for [round], as results rank it.
  /// [misses] overrides the round's own (a bracket keeps scores on the
  /// match, not the round).
  int roundAdjustedTimeMs(Round round, {int? nowMs, int? misses}) {
    return inRound(_roundIndexOf(round), () {
      final FormatConfig? cfg = _timeCfg;
      final int t = roundTimeMs(round, nowMs: nowMs);
      return cfg == null
          ? t
          : cfg.adjustedTimeMs(t, misses ?? roundMisses(round));
    });
  }

  /// 'm:ss.t' (or 'h:mm:ss' from an hour) for [ms].
  static String formatTime(int ms) {
    if (ms < 0) ms = 0;
    final int tenths = (ms ~/ 100) % 10;
    final int totalSec = ms ~/ 1000;
    final int sec = totalSec % 60;
    final int min = (totalSec ~/ 60) % 60;
    final int hours = totalSec ~/ 3600;
    final String ss = sec.toString().padLeft(2, '0');
    if (hours > 0) {
      return '$hours:${min.toString().padLeft(2, '0')}:$ss';
    }
    return '$min:$ss.$tenths';
  }

  /// Time cell for results: adjusted time for one round, or with [total]
  /// added up over the rounds played; '–' before any station is entered.
  String timeLabel(
    List<Round> rounds, {
    required bool total,
    required int tabIndex,
  }) {
    final Iterable<Round> picked = total
        ? rounds
        : (tabIndex >= 1 && tabIndex <= rounds.length
              ? <Round>[rounds[tabIndex - 1]]
              : const <Round>[]);
    int sum = 0;
    bool any = false;
    for (final Round r in picked) {
      if ((r.putts ?? 0) == 0 && r.timerStartedAt == null) continue;
      sum += roundAdjustedTimeMs(r);
      any = true;
    }
    return any ? formatTime(sum) : '–';
  }

  /// Station played on station page [sequence]; stations repeat in a
  /// target round.
  int stationIndexForSequence(int sequence) {
    final FormatConfig? cfg = _eventCfg;
    if (cfg == null || cfg.stations.isEmpty) return sequence;
    if (stationsRepeat) return cfg.stationIndexForSequence(sequence);
    return sequence;
  }

  /// Progress towards the target for [round], or null when this event
  /// doesn't play to a target.
  /// Progress towards the target for [round]. [endAt] overrides the
  /// round's end station, which is otherwise looked up for the event (see
  /// [groupEndFor]). In doubles a team reaches the target together, so
  /// [owner] and [roundIndex] (found from the round when omitted) say whose
  /// team [round] belongs to; [round] stands in for [owner]'s stored round.
  TargetProgress? targetProgressFor(
    Round? round, {
    int? endAt,
    LeaguePlayer? owner,
    int? roundIndex,
  }) => inRound(
    roundIndex ?? _roundIndexOf(round),
    () => _targetProgressFor(
      round,
      endAt: endAt,
      owner: owner,
      roundIndex: roundIndex,
    ),
  );

  TargetProgress? _targetProgressFor(
    Round? round, {
    int? endAt,
    LeaguePlayer? owner,
    int? roundIndex,
  }) {
    final FormatConfig? cfg = _targetCfg;
    if (cfg == null) return null;
    if (round != null && owner == null) {
      final ({LeaguePlayer player, int index})? found = _locate(round);
      owner = found?.player;
      roundIndex = found?.index;
    }
    final int? end =
        endAt ??
        ((owner != null && roundIndex != null)
            ? groupEndFor(owner, roundIndex, override: round)
            : (round == null || cfg.isHorse
                  ? null
                  : _ownReachedAt(cfg, round)));
    final TargetProgress own = cfg.targetProgress(
      List<int>.from((round?.hitsPerSequence ?? const <int>[]).cast<int>()),
      List<int>.from((round?.puttsPerSequence ?? const <int>[]).cast<int>()),
      madeMasks: round?.madePerSequence,
      endAt: end,
    );
    if (!isDoubles || owner == null || roundIndex == null) return own;
    // Gauntlet and Score by makes: each player at their own station, in
    // doubles too.
    if (cfg.perPlayerStation) return own;
    if (cfg.isHorse) {
      // Doubles HORSE: the team shares the word, so the letters and the
      // knock-out are the team's.
      final TargetProgress team = _horseTeamProgress(
        cfg,
        owner,
        roundIndex,
        override: round,
        endAt: end,
      );
      return TargetProgress(
        points: team.points,
        entered: own.entered,
        reachedAt: null,
        maxSequences: own.maxSequences,
        eliminatedAt: team.eliminatedAt,
        misses: team.misses,
      );
    }
    if (cfg.isExactTarget) {
      // Exact doubles: the putts and overshooting go by the team's points,
      // so the player's own count comes from the team's walk.
      final List<LeaguePlayer> mates = _teamOf(owner);
      final int me = mates.indexWhere((m) => m.uid == owner!.uid);
      final w = cfg.exactWalk(
        [
          for (final LeaguePlayer m in mates)
            () {
              final Round? r = (round != null && m.uid == owner!.uid)
                  ? round
                  : _roundAt(m, roundIndex!);
              return (
                hits: List<int>.from(
                  (r?.hitsPerSequence ?? const <int>[]).cast<int>(),
                ),
                putts: List<int>.from(
                  (r?.puttsPerSequence ?? const <int>[]).cast<int>(),
                ),
                masks: r?.madePerSequence,
              );
            }(),
        ],
        factor: mates.length == 1 ? 2 : 1,
        limit: end ?? own.maxSequences,
      );
      return TargetProgress(
        points: me < 0 ? own.points : w.memberPoints[me],
        entered: me < 0 ? own.entered : w.memberEntered[me],
        reachedAt: w.reachedAt,
        maxSequences: own.maxSequences,
      );
    }
    // Doubles: reached means the team's combined points reached it.
    final int? teamAt = _teamReachedAt(
      cfg,
      owner,
      roundIndex,
      override: round,
      limit: own.maxSequences,
    );
    return TargetProgress(
      points: own.points,
      entered: own.entered,
      reachedAt: teamAt,
      maxSequences: own.maxSequences,
    );
  }

  ({LeaguePlayer player, int index})? _locate(Round round) {
    // Checked-in players can be separate objects from [players].
    for (final List<LeaguePlayer> list in [players, checkedInPlayers]) {
      for (final LeaguePlayer p in list) {
        final List<Round>? rounds = p.rounds;
        if (rounds == null) continue;
        for (int i = 0; i < rounds.length; i++) {
          if (identical(rounds[i], round)) return (player: p, index: i);
        }
      }
    }
    return null;
  }

  /// A player's progress on their own results, ignoring the round's end.
  TargetProgress _uncappedProgress(FormatConfig cfg, Round? round) =>
      cfg.targetProgress(
        List<int>.from((round?.hitsPerSequence ?? const <int>[]).cast<int>()),
        List<int>.from((round?.puttsPerSequence ?? const <int>[]).cast<int>()),
        madeMasks: round?.madePerSequence,
      );

  /// HORSE: station [round]'s player spelled the word on (in doubles,
  /// their team, which shares the word), ignoring the round's end. Null
  /// while still in, or outside HORSE. Pass [owner] and [roundIndex] when
  /// [round] may be a copy; it then stands in for [owner]'s round.
  int? knockedOutAt(Round round, {LeaguePlayer? owner, int? roundIndex}) {
    return inRound(roundIndex ?? _roundIndexOf(round), () {
      final FormatConfig? cfg = _targetCfg;
      if (cfg == null || !cfg.isHorse) return null;
      if (isDoubles) {
        final found = owner == null ? _locate(round) : null;
        final LeaguePlayer? who = owner ?? found?.player;
        final int? index = owner == null ? found?.index : roundIndex;
        if (who != null && index != null) {
          return _horseTeamProgress(
            cfg,
            who,
            index,
            override: round,
          ).eliminatedAt;
        }
      }
      return _uncappedProgress(cfg, round).eliminatedAt;
    });
  }

  /// Doubles HORSE: [player]'s team's shared progress in round
  /// [roundIndex] ([override] stands in for [player]'s own round), capped
  /// at [endAt] when given.
  TargetProgress _horseTeamProgress(
    FormatConfig cfg,
    LeaguePlayer player,
    int roundIndex, {
    Round? override,
    int? endAt,
  }) {
    return cfg.teamHorseProgress([
      for (final LeaguePlayer m in _teamOf(player))
        () {
          final Round? r = (override != null && m.uid == player.uid)
              ? override
              : _roundAt(m, roundIndex);
          return (
            hits: List<int>.from(
              (r?.hitsPerSequence ?? const <int>[]).cast<int>(),
            ),
            putts: List<int>.from(
              (r?.puttsPerSequence ?? const <int>[]).cast<int>(),
            ),
          );
        }(),
    ], endAt: endAt);
  }

  /// HORSE misses in [rounds]: the round on tab [tabIndex] (1-based), or
  /// with [total] every round, counting only stations that count.
  int horseMisses(
    List<Round> rounds, {
    required bool total,
    required int tabIndex,
  }) {
    return inRound(total ? null : tabIndex - 1, () {
      if (!isHorseRound) return 0;
      final Iterable<Round> picked = total
          ? rounds
          : (tabIndex >= 1 && tabIndex <= rounds.length
                ? <Round>[rounds[tabIndex - 1]]
                : const <Round>[]);
      return picked.fold<int>(
        0,
        (sum, r) => sum + (targetProgressFor(r)?.misses ?? 0),
      );
    });
  }

  /// HORSE score cell: the letters for one round ('–' with none), or on the
  /// total tab each played round's letters in turn.
  String horseLettersLabel(
    List<Round> rounds, {
    required bool total,
    required int tabIndex,
  }) {
    return inRound(total ? null : tabIndex - 1, () {
      final FormatConfig? cfg = _targetCfg;
      if (cfg != null && !cfg.usesWord) {
        // Lives: lives left, added up over the rounds played on the total.
        if (!total) {
          if (tabIndex < 1 || tabIndex > rounds.length) return '–';
          return cfg.missesLabel(
            targetProgressFor(rounds[tabIndex - 1])?.misses ?? 0,
          );
        }
        int left = 0;
        for (final Round r in rounds) {
          if ((r.putts ?? 0) <= 0) continue;
          final int m = targetProgressFor(r)?.misses ?? 0;
          left += (cfg.lives - m).clamp(0, cfg.lives);
        }
        return '$left';
      }
      // Letters: each round played spells its own word, so the total lists
      // them round by round ('HO · HORSE') rather than adding them up.
      if (total) {
        final List<String> parts = <String>[];
        for (int i = 0; i < rounds.length; i++) {
          final Round r = rounds[i];
          if ((r.putts ?? 0) <= 0) continue;
          parts.add(
            inRound(i, () {
              final String letters =
                  _targetCfg?.lettersFor(targetProgressFor(r)?.misses ?? 0) ??
                  '';
              return letters.isEmpty ? '–' : letters;
            }),
          );
        }
        return parts.isEmpty ? '–' : parts.join(' · ');
      }
      final int misses = horseMisses(rounds, total: total, tabIndex: tabIndex);
      final String letters = cfg?.lettersFor(misses) ?? '';
      return letters.isEmpty ? '–' : letters;
    });
  }

  /// HORSE letters [round] has (in doubles, the team's shared letters),
  /// counting only stations that count. Survival: the lives left.
  String lettersFor(Round round, {LeaguePlayer? owner, int? roundIndex}) {
    final FormatConfig? cfg = _targetCfg;
    if (cfg == null || !cfg.isHorse) return '';
    return cfg.missesLabel(
      targetProgressFor(round, owner: owner, roundIndex: roundIndex)?.misses ??
          0,
    );
  }

  /// Station a player reached the target on, playing on their own. With a
  /// time limit, the station their clock ran out on.
  int? _ownReachedAt(FormatConfig cfg, Round? round) => cfg.isTimeLimit
      ? timeLimitEndFor(round)
      : cfg
            .targetProgress(
              List<int>.from(
                (round?.hitsPerSequence ?? const <int>[]).cast<int>(),
              ),
              List<int>.from(
                (round?.puttsPerSequence ?? const <int>[]).cast<int>(),
              ),
              madeMasks: round?.madePerSequence,
            )
            .reachedAt;

  /// [player]'s doubles team: everyone sharing their pair id, or just them.
  List<LeaguePlayer> _teamOf(LeaguePlayer player) {
    final String? pid = player.pairId;
    if (pid == null || pid.isEmpty) return [player];
    final List<LeaguePlayer> team = [
      for (final LeaguePlayer p in players)
        if (p.pairId == pid) p,
    ];
    return team.isEmpty ? [player] : team;
  }

  /// Station [player]'s doubles team reached the target on in round
  /// [roundIndex]: the first station both partners have played where their
  /// points added up reach it. A one-player team counts double, as in the
  /// results. [override] stands in for [player]'s own round.
  int? _teamReachedAt(
    FormatConfig cfg,
    LeaguePlayer player,
    int roundIndex, {
    Round? override,
    int? limit,
  }) {
    final List<LeaguePlayer> team = _teamOf(player);
    final List<Round?> rounds = [
      for (final LeaguePlayer m in team)
        (override != null && m.uid == player.uid)
            ? override
            : _roundAt(m, roundIndex),
    ];
    return cfg.teamReachedAt([
      for (final Round? r in rounds)
        (
          hits: List<int>.from(
            (r?.hitsPerSequence ?? const <int>[]).cast<int>(),
          ),
          putts: List<int>.from(
            (r?.puttsPerSequence ?? const <int>[]).cast<int>(),
          ),
          masks: r?.madePerSequence,
        ),
    ], limit: limit);
  }

  /// Station [player] (or in doubles their team) reached the target on in
  /// round [roundIndex], on their own results only.
  int? _unitReachedAt(
    FormatConfig cfg,
    LeaguePlayer player,
    int roundIndex, {
    Round? override,
  }) {
    if (isDoubles) {
      return _teamReachedAt(cfg, player, roundIndex, override: override);
    }
    final Round? r = (override != null)
        ? override
        : _roundAt(player, roundIndex);
    return _ownReachedAt(cfg, r);
  }

  /// Everyone whose result can end round [roundIndex] for [player]: every
  /// player in the event with that round, whatever their group.
  List<LeaguePlayer> roundMatesFor(LeaguePlayer player, int roundIndex) {
    final List<LeaguePlayer> mates = [
      for (final LeaguePlayer p in players)
        if (_roundAt(p, roundIndex) != null) p,
    ];
    if (!mates.any((p) => p.uid == player.uid)) mates.add(player);
    return mates;
  }

  Round? _roundAt(LeaguePlayer p, int roundIndex) {
    final List<Round>? rounds = p.rounds;
    if (rounds == null || roundIndex < 0 || roundIndex >= rounds.length) {
      return null;
    }
    return rounds[roundIndex];
  }

  /// In a target round, the station the round ends on for the whole
  /// event: the first station where any player (in doubles, any team)
  /// reached the target in this round. Everyone plays up to and including
  /// it; nothing after it counts. Null until someone reaches the target.
  /// [override] stands in for [player]'s own round (e.g. a score just
  /// saved that the provider hasn't heard back yet).
  int? groupEndFor(LeaguePlayer player, int roundIndex, {Round? override}) =>
      inRound(
        roundIndex,
        () => _groupEndFor(player, roundIndex, override: override),
      );

  int? _groupEndFor(LeaguePlayer player, int roundIndex, {Round? override}) {
    final FormatConfig? cfg = _targetCfg;
    // Gauntlet and Score by makes: nobody's round ends on anyone else's.
    if (cfg == null || cfg.perPlayerStation) return null;
    // Time limit: each player's round ends on their own clock.
    if (cfg.isTimeLimit) {
      return timeLimitEndFor(override ?? _roundAt(player, roundIndex));
    }
    if (cfg.isHorse) {
      // Decided once at most one player (in doubles, team) is left after a
      // station.
      if (isDoubles) {
        final Set<String> seen = <String>{};
        final List<TargetProgress> teams = [];
        for (final LeaguePlayer mate in roundMatesFor(player, roundIndex)) {
          final String pid = mate.pairId ?? '';
          final String key = pid.isEmpty ? 'solo:${mate.uid}' : pid;
          if (!seen.add(key)) continue;
          final bool mine =
              mate.uid == player.uid ||
              (pid.isNotEmpty && pid == (player.pairId ?? ''));
          teams.add(
            mine
                ? _horseTeamProgress(
                    cfg,
                    player,
                    roundIndex,
                    override: override,
                  )
                : _horseTeamProgress(cfg, mate, roundIndex),
          );
        }
        return cfg.horseRoundEnd(teams);
      }
      return cfg.horseRoundEnd([
        for (final LeaguePlayer mate in roundMatesFor(player, roundIndex))
          _uncappedProgress(
            cfg,
            (override != null && mate.uid == player.uid)
                ? override
                : _roundAt(mate, roundIndex),
          ),
      ]);
    }
    int? end;
    for (final LeaguePlayer mate in roundMatesFor(player, roundIndex)) {
      // [override] belongs to [player]; their partner's team result needs it
      // too, so pass it whenever the team includes [player].
      final bool sameTeam =
          mate.uid == player.uid ||
          (isDoubles &&
              (player.pairId ?? '').isNotEmpty &&
              mate.pairId == player.pairId);
      final int? at = sameTeam
          ? _unitReachedAt(cfg, player, roundIndex, override: override)
          : _unitReachedAt(cfg, mate, roundIndex);
      if (at != null && (end == null || at < end)) end = at;
    }
    return end;
  }

  /// [groupEndFor] for a round object from the provider's players.
  int? _groupEndForRound(Round round) {
    return inRound(_roundIndexOf(round), () {
      final found = _locate(round);
      if (found != null) return groupEndFor(found.player, found.index);
      // Not one of ours (e.g. a working copy): only its own result counts.
      final FormatConfig? cfg = _targetCfg;
      return cfg == null ? null : _ownReachedAt(cfg, round);
    });
  }

  /// Last station that counts for [round]: in a target round, the station
  /// the round ended on for the event (null while still open, or otherwise).
  int? countedStationsFor(Round round) {
    return inRound(_roundIndexOf(round), () {
      if (!isTargetRound) return null;
      final int? end = _groupEndForRound(round);
      if (!isHorseRound) return end;
      // HORSE: nothing after a player's (or their team's) knock-out counts.
      final int? out = knockedOutAt(round);
      if (out == null) return end;
      return end == null || out < end ? out : end;
    });
  }

  /// [round]'s per-station [source] list (hits or putts) cut at the
  /// round's end station in a target round.
  List<int> countedPerStation(Round round, List? source) {
    return inRound(_roundIndexOf(round), () {
      final List<int> list = List<int>.from((source ?? const []).cast<int>());
      final int? end = countedStationsFor(round);
      return end == null || list.length <= end ? list : list.sublist(0, end);
    });
  }

  /// Hits and putts that count for [round] (all of them outside target
  /// rounds), added up.
  int countedHitsFor(Round round) => countedPerStation(
    round,
    round.hitsPerSequence,
  ).fold<int>(0, (sum, e) => sum + e);

  int countedPuttsFor(Round round) => isTargetRound
      ? countedPerStation(
          round,
          round.puttsPerSequence,
        ).fold<int>(0, (sum, e) => sum + e)
      : (round.putts ?? 0);

  /// Points for [round] as results show them. In a target round nothing
  /// after the round's end station counts, even if it was entered.
  int roundPointsFor(Round round) {
    return inRound(_roundIndexOf(round), () {
      if (!isTargetRound) return round.hits ?? 0;
      // Exact target: in doubles the team's points decide the putts and
      // what overshoots, so the progress has them.
      if (_targetCfg?.isExactTarget ?? false) {
        return targetProgressFor(round)?.points ?? 0;
      }
      final int? end = countedStationsFor(round);
      List<int> cut(List? src) {
        final List<int> list = List<int>.from((src ?? const []).cast<int>());
        return end == null || list.length <= end ? list : list.sublist(0, end);
      }

      return weightedStationsScore(
        cut(round.hitsPerSequence),
        round.madePerSequence == null ? null : cut(round.madePerSequence),
      );
    });
  }

  /// True when [round] is played to the end: every station's putts in, or
  /// in a target round the target reached or the laps used up.
  /// True when [round] has every putt (or, in a target or HORSE round, has
  /// played every station the round lasted for). Pass [owner] and
  /// [roundIndex] when known: without them the round's end for the event
  /// has to be found by looking the round up, and a copy can't be found.
  bool isRoundComplete(Round? round, {LeaguePlayer? owner, int? roundIndex}) {
    return inRound(roundIndex ?? _roundIndexOf(round), () {
      if (round == null) return false;
      final TargetProgress? p = targetProgressFor(
        round,
        owner: owner,
        roundIndex: roundIndex,
      );
      if (p != null) return p.complete;
      return (round.putts ?? 0) >= totalPuttsRequired;
    });
  }

  /// DNF as results should show it. A target or HORSE round that played
  /// every station it lasted for is never DNF, even if an earlier save
  /// flagged it before the round's end was known.
  bool isRoundDnf(Round? round, {LeaguePlayer? owner, int? roundIndex}) {
    return inRound(roundIndex ?? _roundIndexOf(round), () {
      if (round == null || round.dnf != true) return false;
      if (!isTargetRound) return true;
      return !isRoundComplete(round, owner: owner, roundIndex: roundIndex);
    });
  }

  /// True when [rounds] reached the target: the round on tab [tabIndex]
  /// (1-based), or with [total] every round the player has played.
  bool reachedTarget(
    List<Round> rounds, {
    required bool total,
    required int tabIndex,
  }) {
    return inRound(total ? null : tabIndex - 1, () {
      if (!isTargetRound) return false;
      bool won(Round r) {
        if (!isHorseRound) return targetProgressFor(r)?.reached ?? false;
        // HORSE: still in when the round was decided.
        return countedStationsFor(r) != null &&
            _groupEndForRound(r) != null &&
            !(targetProgressFor(r)?.eliminated ?? true);
      }

      if (!total) {
        if (tabIndex < 1 || tabIndex > rounds.length) return false;
        return won(rounds[tabIndex - 1]);
      }
      final List<Round> played = [
        for (final Round r in rounds)
          if ((r.putts ?? 0) > 0) r,
      ];
      return played.isNotEmpty && played.every(won);
    });
  }

  /// Sort key for results, higher is better. Normally the round's points;
  /// in a target round, fewest stations to the target, then points.
  int roundRankValue(Round? round) {
    return inRound(_roundIndexOf(round), () {
      final FormatConfig? timeCfg = _timeCfg;
      if (timeCfg != null && timeCfg.isTimeLimit) {
        // Most points within the time: ranked like any other Score round.
        return targetProgressFor(round)?.points ?? round?.hits ?? 0;
      }
      if (timeCfg != null && timeCfg.isScoreTiesOnTime) {
        if (round == null) return 0;
        return timeCfg.scoreTimeRankValue(
          points: round.hits ?? 0,
          timeFinal: isTimeRoundFinished(round),
          timeMs: roundTimeMs(round),
        );
      }
      if (timeCfg != null) {
        if (round == null) return 0;
        return timeCfg.timeRankValue(
          finished: isTimeRoundFinished(round),
          timeMs: roundTimeMs(round),
          misses: roundMisses(round),
          points: round.hits ?? 0,
        );
      }
      final FormatConfig? cfg = _targetCfg;
      if (cfg == null) return round?.hits ?? 0;
      if (cfg.isGauntlet) {
        final GauntletState? st = gauntletStateFor(round);
        return st == null ? 0 : cfg.gauntletRankValue(st);
      }
      final TargetProgress p = targetProgressFor(round)!;
      return cfg.isHorse ? cfg.horseRankValue(p) : cfg.targetRankValue(p);
    });
  }

  /// Regulation points for per-station [hits]. [madeMasks] (which putts were
  /// made, bit 0 = first) lets first/last putt bonuses apply; without it
  /// only count-based rules (fixed, escalating, made-every-putt) score.
  int weightedStationsScore(List<int> hits, [List<int>? madeMasks]) {
    if (eventFormat != EventFormat.stations) {
      return hits.fold<int>(0, (sum, h) => sum + h);
    }
    final FormatConfig? cfg = _eventCfg;
    if (cfg != null && cfg.stations.isNotEmpty) {
      return cfg.roundPoints(hits, madeMasks: madeMasks);
    }
    final weights = stationWeights;
    int total = 0;
    for (int i = 0; i < hits.length; i++) {
      final int weight = (i < weights.length && weights[i] >= 0)
          ? weights[i]
          : 1;
      total += hits[i] * weight;
    }
    return total;
  }

  /// Regulation points for a bracket side. Doubles add each member's own
  /// points (escalating and made-putt bonuses are per player); singles use
  /// the side's hits and made-putt masks.
  int _sideRegulationPoints({
    required bool doublesSide,
    required List<Map<String, dynamic>> members,
    required List<int> sideSeq,
    List<int>? singlesMasks,
  }) {
    final dynamic loneMemberMasks = doublesSide && members.length == 1
        ? members.first['madePerSequence']
        : null;
    return _bracketScoreService.regulationScoreOf(
      side: <String, dynamic>{
        'members': doublesSide ? members : const <dynamic>[],
        'sequences': sideSeq,
        'madePerSequence': doublesSide ? loneMemberMasks : singlesMasks,
      },
      weightedStationsScore: weightedStationsScore,
    );
  }

  /// Stations bracket whose win condition is decided by a match rule
  /// (target score, HORSE, Survival, Time); null for Score and elsewhere.
  FormatConfig? get bracketMatchRuleCfg {
    if (eventType != EventType.bracket) return null;
    if (eventFormat != EventFormat.stations) return null;
    final FormatConfig? cfg = _eventCfg;
    return (cfg != null && cfg.stations.isNotEmpty && cfg.usesMatchRule)
        ? cfg
        : null;
  }

  /// Bracket match result between [side1] and [side2] in round
  /// [roundIndex] under the match rule, or null for Score. [current]
  /// stands in for [currentUid]'s round (a save not heard back yet).
  BracketMatchRuleResult? bracketMatchRuleResult(
    Map<String, dynamic> side1,
    Map<String, dynamic> side2, {
    required int roundIndex,
    String? currentUid,
    Round? current,
  }) {
    return inRound(roundIndex, () {
      final FormatConfig? cfg = bracketMatchRuleCfg;
      if (cfg == null) return null;
      final List<int> required = requiredPuttsPerStation;
      return _bracketMatchRuleService.resultOf(
        cfg: cfg,
        side1: side1,
        side2: side2,
        doubles: isDoubles,
        tieBreakPutts: required.isEmpty ? 0 : required.last,
        tieBreakScore: tieBreakStationsScore,
        timeFor: _matchTimeFor(
          cfg,
          roundIndex,
          currentUid: currentUid,
          current: current,
        ),
      );
    });
  }

  /// Time round: a match member's time with penalties (their clock is on
  /// their own round), and whether it's final. Null outside Time.
  MatchTime Function(String uid, int misses)? _matchTimeFor(
    FormatConfig cfg,
    int roundIndex, {
    String? currentUid,
    Round? current,
  }) {
    if (!cfg.isTimed) return null;
    return (String memberUid, int misses) {
      final Round? r = (current != null && memberUid == currentUid)
          ? current
          : _roundOfUid(memberUid, roundIndex);
      if (r == null) return (ms: 0, isFinal: false, endAt: null);
      final int? endAt = cfg.timeLimitEndAt(r.timePerSequence, roundTimeMs(r));
      return (
        ms: cfg.adjustedTimeMs(roundTimeMs(r), misses),
        isFinal: cfg.isTimeLimit ? endAt != null : r.timerStartedAt == null,
        endAt: endAt,
      );
    };
  }

  /// A bracket side's result as the match card shows it under a match
  /// rule: points (target score), letters or lives (HORSE, Survival) or
  /// time (Time), plus tie-break hits once played. Null for Score.
  String? bracketSideLabel(Map<String, dynamic> side, int roundIndex) {
    return inRound(roundIndex, () {
      final FormatConfig? cfg = bracketMatchRuleCfg;
      if (cfg == null) return null;
      final MatchSide s = _bracketMatchRuleService.sideOf(
        side,
        doubles: isDoubles,
        timeFor: _matchTimeFor(cfg, roundIndex),
      );
      final String main;
      if (cfg.isTimeRound) {
        final int ms =
            s.members.fold<int>(0, (sum, m) => sum + m.timeMs) * s.factor;
        main = ms > 0 ? formatTime(ms) : '–';
      } else if (cfg.isHorse) {
        final String label = bracketMissesLabel(side);
        main = label.isEmpty ? '–' : label;
      } else if (cfg.isGauntlet) {
        // Putts so far; a one-player team counts double.
        final int putts =
            s.members.fold<int>(
              0,
              (sum, m) => sum + cfg.gauntletState(m.hits, m.putts).putts,
            ) *
            s.factor;
        main = putts > 0 ? '$putts putts' : '–';
      } else if (cfg.isExactTarget) {
        // The team's points, with the putts and overshooting by them.
        main =
            '${cfg.exactWalk([for (final MatchMember m in s.members) (hits: m.hits, putts: m.putts, masks: m.masks)], factor: s.factor).points}';
      } else {
        final int points = s.members.fold<int>(
          0,
          (sum, m) => sum + cfg.roundPoints(m.hits, madeMasks: m.masks),
        );
        main = '${points * s.factor}';
      }
      final List<int> tb = _bracketScoreService.parseIntList(
        side['tieBreakSequences'],
      );
      if (tb.isEmpty) return main;
      return '$main · TB ${tb.fold<int>(0, (a, b) => a + b)}';
    });
  }

  Round? _roundOfUid(String uid, int roundIndex) {
    for (final LeaguePlayer p in players) {
      if (p.uid == uid) return _roundAt(p, roundIndex);
    }
    return null;
  }

  int _pointsInRound(int roundIndex, List<int> hits, [List<int>? masks]) =>
      inRound(roundIndex, () => weightedStationsScore(hits, masks));

  int _tieBreakInRound(int roundIndex, List<int> hits) =>
      inRound(roundIndex, () => tieBreakStationsScore(hits));

  int tieBreakStationsScore(List<int> hits) {
    if (hits.isEmpty) return 0;
    final List<int> weights = stationWeights;
    final int weight = weights.isEmpty
        ? 1
        : (weights.last <= 0 ? 1 : weights.last);
    return hits.fold<int>(0, (sum, h) => sum + h) * weight;
  }

  /// Total required putts for one round (model-driven).
  int get totalPuttsRequired =>
      activeEvent?.totalPuttsRequiredForRound(_formatRound) ?? 36;

  /// True when Stations format has any custom (non-standard) distances. Informational only.
  bool get hasCustomDistances {
    if (activeEvent?.format != EventFormat.stations) return false;
    final FormatConfig? cfg = _eventCfg;
    return cfg?.hasCustomDistances ?? false;
  }

  /// True if any player has any putts > 0 across any round.
  bool get hasScores {
    if (eventFormat == EventFormat.cornhole) {
      return hasCornholeScores;
    }
    for (final p in players) {
      final rs = p.rounds;
      if (rs == null) continue;
      for (final r in rs) {
        final int v = (r.putts ?? 0);
        if (v > 0) return true;
      }
    }
    return false;
  }

  bool get hasCornholeScores {
    if (eventFormat != EventFormat.cornhole) return false;
    for (final matches in matchesPerRound.values) {
      for (final match in matches) {
        if (_sideHasScoring(match.player1) || _sideHasScoring(match.player2)) {
          return true;
        }
      }
    }
    return false;
  }

  /// Index of the newest round: the one a format change applies from.
  int get newestRoundIndex => _maxRegRoundIndex;

  /// True when anyone entered a score in round [roundIndex]: on their own
  /// round, or on a bracket match of that round.
  bool roundHasScores(int roundIndex) {
    for (final LeaguePlayer p in players) {
      final List<Round>? rs = p.rounds;
      if (rs == null || roundIndex >= rs.length) continue;
      if ((rs[roundIndex].putts ?? 0) > 0) return true;
    }
    for (final CornholeMatch m in matchesPerRound[roundIndex] ?? const []) {
      // A walkover is decided without anyone putting.
      if (m.player1['uid'] == 'BYE' || m.player2['uid'] == 'BYE') continue;
      if (_sideHasScoring(m.player1) || _sideHasScoring(m.player2)) {
        return true;
      }
    }
    return false;
  }

  /// The starting format in Edit event can't change once the event is under
  /// way; each round's format is then edited on its own page.
  bool get startingFormatLocked =>
      started ||
      [for (int i = 0; i <= newestRoundIndex; i++) i].any(roundHasScores);

  /// Rounds playing the same format as round 1: the ones the starting
  /// format is for.
  List<int> get startingFormatRounds => <int>[
    for (int i = 0; i <= newestRoundIndex; i++)
      if (roundsShareFormat(i, 0)) i,
  ];

  /// True when rounds [a] and [b] play the same format, putts or distance.
  bool roundsShareFormat(int a, int b) => eventFormat == EventFormat.stations
      ? sameRoundFormat(formatConfigForRound(a), formatConfigForRound(b))
      : activeEvent?.roundValueFor(a) == activeEvent?.roundValueFor(b);

  /// Cornhole distance index of round [roundIndex] (0-based).
  int dstIndexForRound(int roundIndex) =>
      activeEvent?.roundValues[roundIndex] ?? activeEvent?.dstIndex ?? dstIndex;

  /// Gives [rounds] (0-based) the putts (StormPutt) or distance index
  /// (Cornhole) [value]; every other round keeps its own. A round with
  /// scores can't change.
  Future<void> updateRoundValue({
    required List<int> rounds,
    required int value,
  }) async {
    final LeagueEvent? event = activeEvent;
    if (event == null || eventRef == null) {
      throw StateError('The event is not loaded. Try again.');
    }
    _checkNoScores(rounds);
    await _saveRoundValues(
      event,
      _roundValuePatch(
        event,
        roundCount: newestRoundIndex + 1,
        changed: <int, int>{for (final int i in rounds) i: value},
      ),
    );
  }

  void _checkNoScores(List<int> rounds) {
    for (final int i in rounds) {
      if (roundHasScores(i)) {
        throw StateError(
          'Round ${i + 1} has scores, so its format can\'t change.',
        );
      }
    }
  }

  /// The database fields for [assignRoundValues]; empty when the event has
  /// no such values.
  Map<String, Object?> _roundValuePatch(
    LeagueEvent event, {
    required int roundCount,
    Map<int, int> changed = const <int, int>{},
  }) {
    final String? key = LeagueEvent.roundValueKey(event.format);
    if (key == null) return const <String, Object?>{};
    final next = assignRoundValues(
      event,
      roundCount: roundCount,
      changed: changed,
    );
    return <String, Object?>{
      key: next.value,
      'roundFormats': next.own.isEmpty
          ? null
          : LeagueEvent.roundValuesToJson(next.own, key),
    };
  }

  Future<void> _saveRoundValues(
    LeagueEvent event,
    Map<String, Object?> patch,
  ) async {
    if (patch.isEmpty) return;
    await eventRef!.update(patch);

    // Update local cache so UI reflects changes immediately.
    event.roundValues = LeagueEvent.parseRoundValues(
      patch['roundFormats'],
      event.format,
    );
    if (event.format == EventFormat.stormputt) {
      event.stormPuttPutts = patch['stormPuttPutts'] as int?;
    } else {
      event.dstIndex = patch['dstIndex'] as int?;
    }
    notifyListeners();
    await EventSummaryMirror.mirrorPatch(eventRef!, patch);
  }

  /// After deleting a round, makes the next one start with the format of the
  /// round before it instead of the deleted round's.
  Future<void> _followNewestRound(int roundCount) async {
    final LeagueEvent? event = activeEvent;
    if (event == null || !event.hasRoundFormats || roundCount < 1) return;
    if (event.format == EventFormat.stations) {
      await _saveRoundFormats(event, roundCount: roundCount);
    } else {
      await _saveRoundValues(
        event,
        _roundValuePatch(event, roundCount: roundCount),
      );
    }
  }

  /// Every round plays to the same win condition so scores add up, so it
  /// can't change for [rounds] while the event has others.
  bool winConditionLockedFor(List<int> rounds) =>
      [for (int i = 0; i <= newestRoundIndex; i++) i]
          .any((i) => !rounds.contains(i));

  bool _sideHasScoring(Map<String, dynamic> side) {
    final dynamic seq = side['sequences'];
    if (seq is List && seq.isNotEmpty) return true;
    if (seq is Map && seq.isNotEmpty) return true;
    final dynamic score = side['score'];
    if (score is num && score > 0) return true;
    if (score is String) {
      final int? parsed = int.tryParse(score);
      if (parsed != null && parsed > 0) return true;
    }
    final dynamic members = side['members'];
    if (members is List) {
      for (final dynamic m in members) {
        if (m is! Map) continue;
        final dynamic mSeq = m['sequences'];
        if (mSeq is List && mSeq.isNotEmpty) return true;
        if (mSeq is Map && mSeq.isNotEmpty) return true;
      }
    }
    return false;
  }

  /// Gives [rounds] (0-based) the format [config]; every other round keeps
  /// its own. A round with scores can't change.
  Future<void> updateRoundFormat({
    required List<int> rounds,
    required FormatConfig config,
    DistanceIndexValidator? isDistanceIndexValid,
  }) async {
    final LeagueEvent? event = activeEvent;
    if (event == null || eventRef == null) {
      throw StateError('The event is not loaded. Try again.');
    }
    final List<String> errors = _formatCfgService.validate(
      config,
      isDistanceIndexValid: isDistanceIndexValid,
    );
    if (errors.isNotEmpty) throw StateError(errors.first);
    _checkNoScores(rounds);
    final FormatConfig? current = formatConfigForRound(rounds.first);
    if (current != null &&
        current.roundEnd != config.roundEnd &&
        winConditionLockedFor(rounds)) {
      throw StateError(
        'Every round plays to the same win condition, so it must stay '
        '${current.roundEnd.label}.',
      );
    }

    await _saveRoundFormats(
      event,
      roundCount: newestRoundIndex + 1,
      changed: <int, FormatConfig>{for (final int i in rounds) i: config},
    );
  }

  Future<void> _saveRoundFormats(
    LeagueEvent event, {
    required int roundCount,
    Map<int, FormatConfig> changed = const <int, FormatConfig>{},
  }) async {
    final next = assignRoundFormats(
      event,
      roundCount: roundCount,
      changed: changed,
    );
    final FormatConfig? format = next.format;
    if (format == null) return;
    await _formatCfgService.saveEventFormats(
      eventRef!,
      format: format,
      roundFormats: next.own,
    );

    // Update local cache so UI reflects changes immediately.
    event.formatConfig = format;
    event.roundFormats = next.own;
    event.invalidateFormatCache();
    notifyListeners();
  }

  // Cached, cheap getter for UI (don’t recompute during build)
  bool get canGenerateNextRoundCached => _swissCtrl.canGenerateNextRound;

  bool get canRegenerateCurrentSwissRoundCached =>
      (eventFormat != EventFormat.cornhole || pairingMode != PairingMode.swiss)
      ? true
      : _swissCtrl.canRegenerateCurrentRound;

  /// Highest round index register score can open. A bracket's event
  /// `rounds` stays 1 while its matches run over several rounds, so there
  /// the bracket's own rounds count; clamping to `rounds` sent later bracket
  /// rounds back to round 0 (its clock and scores).
  int get _maxRegRoundIndex {
    final int fromRounds = rounds > 0 ? rounds - 1 : 0;
    if (matchesPerRound.isEmpty) return fromRounds;
    final int fromMatches = matchesPerRound.keys.reduce(max);
    return max(fromRounds, fromMatches);
  }

  /// Opens register score as the TD for round [round] (0-based). Always
  /// switches admin mode on rather than flipping it, so a screen that was
  /// left without switching it off can't make this turn it off.
  void openAdminRegisterScoreView(int round) {
    adminRegisterScoreView = true;
    regRound = round.clamp(0, _maxRegRoundIndex);
    notifyListeners();
  }

  /// Leaves the TD's register score: admin mode off and the round back to
  /// the current one. [notify] is false when called while the screen is
  /// being disposed, where rebuilding other listeners isn't allowed.
  void closeAdminRegisterScoreView({bool notify = true}) {
    if (!adminRegisterScoreView) return;
    adminRegisterScoreView = false;
    regRound = (currentRound - 1).clamp(0, _maxRegRoundIndex);
    adminRegisterScoreGroup = -1;
    adminRegisterScoreMatchId = '';
    if (notify) notifyListeners();
  }

  void preparePlayerRegisterScoreContext() {
    adminRegisterScoreView = false;
    adminRegisterScoreGroup = -1;
    adminRegisterScoreMatchId = '';
    final int maxIndex = _maxRegRoundIndex;
    final int targetRoundIndex = eventType == EventType.bracket
        ? currentRound - 1
        : (eventType == EventType.flex
              ? currentPlayerRound - 1
              : currentRound - 1);
    regRound = targetRoundIndex.clamp(0, maxIndex);
    notifyListeners();
  }

  void openAdminRegisterScoreForExactMatch({
    required int roundIndex,
    int group = -1,
    String matchId = '',
  }) {
    adminRegisterScoreView = true;
    final int maxIndex = _maxRegRoundIndex;
    final int targetRoundIndex = roundIndex.clamp(0, maxIndex);
    regRound = targetRoundIndex;
    adminRegisterScoreGroup = group;
    adminRegisterScoreMatchId = matchId.trim();
    notifyListeners();
  }

  void resetActivePlayerIndex() {
    activePlayerIndex = 0;
  }

  void incrementActivePlayerIndex() {
    activePlayerIndex++;
  }

  void decrementActivePlayerIndex() {
    activePlayerIndex--;
  }

  Future setActiveEvent(
    LeagueEvent event,
    DatabaseReference leagueRef,
    BuildContext context,
  ) async {
    await _activateEvent(
      event: event,
      context: context,
      resolvedEventRef: leagueRef.child('events').child(event.id!),
    );
  }

  Future setStandaloneEvent(
    LeagueEvent event,
    DatabaseReference directEventRef,
    BuildContext context,
  ) async {
    await _activateEvent(
      event: event,
      context: context,
      resolvedEventRef: directEventRef,
    );
  }

  Future<void> _activateEvent({
    required LeagueEvent event,
    required BuildContext context,
    required DatabaseReference resolvedEventRef,
  }) async {
    isLoading = true;
    resetData();
    _log('setActiveEvent -> ${event.id}');

    _activeLeagueProv = Provider.of<ActiveLeagueProvider>(
      context,
      listen: false,
    );
    _leagueDefaults = _activeLeagueProv?.activeLeague;

    // An event may still be attached from an earlier activation, e.g. an
    // action run from the leagues page without opening the event. Detach it,
    // so the new subscription is not skipped by the unchanged-data guard and
    // the initial load can complete.
    await stopListeningToEventChanges();

    // Backward compatibility: fill missing type/format from league defaults
    final defaults = _leagueDefaults;
    if (event.format == null && defaults?.format != null) {
      event.format = defaults!.format;
    }
    if (event.type == null && defaults?.competitionType != null) {
      event.type = defaults!.competitionType!.name;
    }

    // Prefer event-scoped type/format; fall back to legacy league values.
    eventFormat =
        event.format ?? _leagueDefaults?.format ?? EventFormat.stormputt;
    eventType = event.type != null
        ? event.eventType
        : (_leagueDefaults?.competitionType ?? EventType.classic);
    playerMode = event.playerMode;
    doublesPairingMode = event.doublesPairingMode;

    activeEvent = event;

    // Load read message IDs from local storage
    await _loadReadMessageIds();

    eventRef = resolvedEventRef;
    uid = FirebaseAuth.instance.currentUser!.uid;
    _log('eventRef set: ${eventRef?.path}');
    _cornholeService = CornholeMatchService(eventRef: eventRef!);

    _timerService.setupEventTimer(
      eventDate: activeEvent?.date != null
          ? DateTime.parse(activeEvent!.date!).toLocal()
          : null,
      isFlexEvent: eventType == EventType.flex,
      finished: finished,
      checkInEnabled:
          activeEvent?.resolvedCheckInMode.playersCheckInThemselves ?? false,
      started: started,
      ongoing: ongoing,
      onMarkOngoing: () {
        ongoing = true;
      },
      onNotify: () {
        notifyListeners();
      },
      setShowCheckIn: _setShowCheckIn,
    );

    // Initialize the Completer
    _initialLoadCompleter = Completer<void>();

    // Start listening to event changes
    await setupEventChangeListener();
    _scheduleFlexEndTimer();
    _log('listener attached');

    _timerService.startCountdown(
      eventDate: activeEvent?.date != null
          ? DateTime.parse(activeEvent!.date!).toLocal()
          : null,
      ongoing: ongoing,
      onNotify: () {
        notifyListeners();
      },
    );

    // Await the completion of the initial data load
    await _initialLoadCompleter!.future;
    _log('initial load complete');

    // Flex-only: on entry, auto-start once if event time has passed.
    await _maybeAutoStartFlexOnEntry();

    // Set isLoading to false after initial data is loaded
    isLoading = false;
    _log('notify after setActiveEvent (isLoading=false)');
    notifyListeners();
  }

  Future setupEventChangeListener() async {
    _log('setupEventChangeListener subscribing to ${eventRef?.path}');
    _eventSubscription = eventRef!.onValue.listen((DatabaseEvent event) {
      _log('onValue snapshot received');
      _listenerRetries = 0;
      if (event.snapshot.value != null && event.snapshot.value is Map) {
        final String? prevDateString = activeEvent?.date;
        final CheckInMode? prevCheckInMode = activeEvent?.resolvedCheckInMode;
        final bool prevStarted = started;
        final bool prevOngoing = ongoing;

        Map<String, dynamic> eventData = Map<String, dynamic>.from(
          event.snapshot.value as Map,
        );
        roundTimers = _parseRoundTimers(eventData['roundTimes']);
        final dynamic matchesData = eventData.remove('matches');
        final String metaSignature = jsonEncode(eventData);
        if (_lastEventMetaSignature == metaSignature) {
          // Nothing changed, but a caller may still be waiting on the first
          // snapshot; leaving it pending would hang setActiveEvent.
          if (_initialLoadCompleter?.isCompleted == false) {
            _initialLoadCompleter!.complete();
          }
          return;
        }
        _lastEventMetaSignature = metaSignature;
        // Backward compatibility: if event lacks format/type, borrow from league defaults
        if (_leagueDefaults != null) {
          eventData.putIfAbsent('format', () => _leagueDefaults!.format?.name);
          eventData.putIfAbsent(
            'type',
            () => _leagueDefaults!.competitionType?.name,
          );
        }
        activeEvent = LeagueEvent.fromJson(eventData);
        eventFormat = activeEvent?.format ?? eventFormat;
        eventType = activeEvent?.eventType ?? eventType;
        _setupBracketSyncListener();
        playerMode = activeEvent?.playerMode ?? playerMode;
        doublesPairingMode =
            activeEvent?.doublesPairingMode ?? doublesPairingMode;
        final List<String> normalizedDivisions = divisions
            .map((d) => d.toUpperCase())
            .toList();
        if (selectedDivisionFilter != null &&
            !normalizedDivisions.contains(selectedDivisionFilter)) {
          selectedDivisionFilter = null;
        }

        // Cornhole extras
        final int? dstFromDb = (eventData['dstIndex'] as num?)?.toInt();
        if (dstFromDb != null) dstIndex = dstFromDb;

        // Pairing mode from DB (string) if present
        final String? pm = (eventData['pairingMode'] as String?);
        if (pm == 'round_robin') {
          pairingMode = PairingMode.roundRobin;
        } else if (pm == 'swiss') {
          pairingMode = PairingMode.swiss;
        } else if (pm == 'float') {
          pairingMode = PairingMode.float;
        }

        // RR epoch state (optional)
        final rr = eventData['rr'] as Map?;
        if (rr != null) {
          final m = convertKeysToStrings(Map<dynamic, dynamic>.from(rr));
          rrEpochStartRound =
              (m['epochStartRound'] as int?) ?? rrEpochStartRound;
          rrEpochSize = (m['epochSize'] as int?) ?? rrEpochSize;
          final so = m['seatOrder'];
          if (so is List) {
            rrSeatOrder = so.whereType<String>().toList();
          }
        }

        // Matches are handled by a dedicated listener to avoid reparsing the
        // entire event state on every score update.
        if (matchesPerRound.isEmpty) {
          matchesPerRound = _cornholeService!.parseMatches(matchesData);
        }

        // TD Messages
        final messagesData = eventData['_messages'] as Map<dynamic, dynamic>?;
        if (messagesData != null) {
          _parseMessages(convertKeysToStrings(messagesData));
        } else {
          eventMessages = [];
        }

        Map<dynamic, dynamic> mapPlayers = eventData['_players'] ?? {};
        registered = mapPlayers.containsKey(uid);
        _log(
          'snapshot players: rawCount=${mapPlayers.length} registered=$registered currentUid=$uid',
        );

        if (registered) {
          checkedIn = mapPlayers[uid]['checkedIn'] ?? false;
          checkedOut = mapPlayers[uid]['checkedOut'] ?? false;
        }
        if (checkedIn && showCheckIn) {
          showCheckIn = false;
        }
        finished = activeEvent!.finished!;
        started = activeEvent!.started!;

        storeAdditionalData();

        players.clear(); // Clear the list before adding new players
        mapPlayers.forEach((uid, playerData) {
          if (playerData is Map) {
            Map<String, dynamic> playerMap = Map<String, dynamic>.from(
              playerData,
            );
            players.add(LeaguePlayer.fromJson(playerMap));
          }
        });
        _log('parsed players list count=${players.length}');

        final Map<String, String> newPairNames = {};
        final Map<String, String> newPairDivisions = {};
        final pairsRaw = eventData['_pairs'];
        if (pairsRaw is Map) {
          final Map<dynamic, dynamic> pairsMap = Map<dynamic, dynamic>.from(
            pairsRaw,
          );
          pairsMap.forEach((pid, val) {
            if (val is Map) {
              final String? name = val['name']?.toString();
              if (name != null && name.trim().isNotEmpty) {
                newPairNames[pid.toString()] = name.trim();
              }
              final String? division = val['division']?.toString();
              if (division != null && division.trim().isNotEmpty) {
                newPairDivisions[pid.toString()] = division.trim();
              }
            }
          });
        }
        pairNames = newPairNames;
        pairDivisions = newPairDivisions;

        for (var player in players) {
          var additionalData = playerAdditionalData[player.uid];
          if (additionalData != null) {
            player.totalScore = additionalData['totalScore'];
            player.lastRoundGroup = additionalData['lastRoundGroup'];
          }
        }

        checkedInPlayers = players
            .where((player) => player.checkedIn! && !player.checkedOut!)
            .toList();

        // Derive groups index strictly from per-player round assignments
        _rebuildGroupsIndexFromPlayers();

        // If a roster-changing action requested a recheck, run it now on fresh roster
        if (_pendingSwissRosterRecheck) {
          _pendingSwissRosterRecheck = false;
          _scheduleSwissFeasibilityRecheck(force: true);
        }

        if (!ongoing && !finished) {
          players.sort((a, b) {
            final aJoined = a.joined;
            final bJoined = b.joined;

            if (aJoined == null && bJoined == null) return 0;
            if (aJoined == null) return 1; // place nulls last
            if (bJoined == null) return -1;

            // Newest first
            return -bJoined.compareTo(aJoined);
          });
        }

        rounds = activeEvent!.rounds!;
        currentRound = activeEvent!.currentRound!;

        // Find current round for player - is this the quickest way?
        LeaguePlayer? currentUser;
        try {
          currentUser = players.firstWhere((player) => player.uid == uid);
        } catch (e) {
          currentUser = null;
        }
        if (currentUser != null && currentUser.rounds != null) {
          // Loop through rounds until we find one not finished.
          for (int i = 0; i < currentUser.rounds!.length; i++) {
            if (!(currentUser.rounds![i].finished ?? false)) {
              currentPlayerRound = i + 1;
              break;
            }
            // If all rounds are finished, set it to the last round index.
            if (i == currentUser.rounds!.length - 1) {
              currentPlayerRound = i + 1;
            }
          }
          notifyListeners();
        }

        checkIn = activeEvent!.checkIn!;
        checkInMode = activeEvent!.resolvedCheckInMode;
        limit = activeEvent!.limit!;
        if (!adminRegisterScoreView) {
          regRound = (currentRound - 1).clamp(0, _maxRegRoundIndex);
        }

        regOpen = activeEvent!.registration!;

        regState = regOpen && !finished
            ? EventRegistrationState.open
            : EventRegistrationState.closed;

        finished = activeEvent!.finished!;
        started = activeEvent!.started!;

        eventState = currentRound == 0
            ? EventState.notStarted
            : finished
            ? EventState.finished
            : EventState.ongoing;

        ongoing = eventState == EventState.ongoing;

        toggleCurrentRoundFinished();

        final bool dateChanged = activeEvent?.date != prevDateString;
        // The TD can move the end while the event runs.
        _scheduleFlexEndTimer();
        final bool checkInChanged =
            activeEvent?.resolvedCheckInMode != prevCheckInMode;
        final bool startedStateChanged =
            started != prevStarted || ongoing != prevOngoing;
        final DateTime? eventDate = activeEvent?.date != null
            ? DateTime.tryParse(activeEvent!.date!)?.toLocal()
            : null;
        if ((dateChanged || checkInChanged || startedStateChanged) &&
            eventDate != null) {
          _timerService.setupEventTimer(
            eventDate: eventDate,
            isFlexEvent: eventType == EventType.flex,
            finished: finished,
            checkInEnabled:
                activeEvent?.resolvedCheckInMode.playersCheckInThemselves ??
                false,
            started: started,
            ongoing: ongoing,
            onMarkOngoing: () {
              ongoing = true;
            },
            onNotify: () {
              notifyListeners();
            },
            setShowCheckIn: _setShowCheckIn,
          );
          _timerService.startCountdown(
            eventDate: eventDate,
            ongoing: ongoing,
            onNotify: () => notifyListeners(),
          );
        }

        // Only now are checkInMode, finished and showCheckIn current for this
        // snapshot. Syncing earlier saw the reset mode (none) on the first
        // snapshot, so the poll waited for an unrelated event change to start.
        _syncAutoCheckIn();

        if (_initialLoadCompleter != null &&
            !_initialLoadCompleter!.isCompleted) {
          _initialLoadCompleter!.complete();
        }
        _log('notify after processing snapshot');
        notifyListeners();
      }
    }, onError: _onListenerError);
  }

  static const int _maxListenerRetries = 5;
  Timer? _listenerRetryTimer;
  int _listenerRetries = 0;

  /// A database listener that fails never delivers again, which would leave
  /// old data on screen. Start both again, waiting longer each time.
  void _onListenerError(Object error, StackTrace stack) {
    _log('event listener failed: $error');
    unawaited(
      FirebaseCrashlytics.instance.recordError(
        error,
        stack,
        reason: 'League event listener stopped',
      ),
    );
    if (_listenerRetries >= _maxListenerRetries ||
        (_listenerRetryTimer?.isActive ?? false)) {
      return;
    }
    final Duration wait = Duration(seconds: 2 << _listenerRetries);
    _listenerRetries++;
    _listenerRetryTimer = Timer(wait, () async {
      await _eventSubscription?.cancel();
      await _bracketMatchesSubscription?.cancel();
      _bracketMatchesSubscription = null;
      _lastEventMetaSignature = null;
      await setupEventChangeListener();
    });
  }

  Future<void> _maybeAutoStartFlexOnEntry() async {
    if (eventType != EventType.flex) return;
    if (finished || started || currentRound != 0) return;
    final String? eventDateString = activeEvent?.date;
    if (eventDateString == null || eventDateString.isEmpty) return;
    final DateTime? eventDate = DateTime.tryParse(eventDateString)?.toLocal();
    if (eventDate == null) return;
    if (DateTime.now().isBefore(eventDate)) return;

    await changeCurrentRoundState(1);
  }

  void toggleCurrentRoundFinished() {
    if (checkedInPlayers.isEmpty) {
      areCurrentRoundFinished = false;
      return;
    }

    final int roundIndex = currentRound == 0 ? 0 : currentRound - 1;

    if (eventFormat == EventFormat.cornhole) {
      final service = _cornholeService;
      if (service != null) {
        areCurrentRoundFinished = service.roundFinished(
          matchesPerRound: matchesPerRound,
          roundIndex: roundIndex,
        );
      } else {
        areCurrentRoundFinished = false;
      }
      return;
    }

    // Classic / Flex logic (no separate online mode)
    areCurrentRoundFinished = checkedInPlayers.every((player) {
      final roundsList = player.rounds;
      if (roundsList == null || roundsList.length <= roundIndex) return false;
      return roundsList[roundIndex].finished ?? false;
    });
  }

  /// Goes up each time an event is opened, so a save that lands late can
  /// tell that the state here is no longer its own event's.
  int _eventSession = 0;

  void resetData() {
    _eventSession++;
    _bracketMatchesSubscription?.cancel();
    _bracketMatchesSubscription = null;
    players = [];
    selectedDivisionFilter = null;
    regState = EventRegistrationState.closed;
    eventState = EventState.notStarted;
    eventType = EventType.classic;
    eventFormat = EventFormat.stormputt;
    playerMode = PlayerMode.singles;
    doublesPairingMode = DoublesPairingMode.manual;
    pairNames = {};
    pairDivisions = {};

    regOpen = false;
    finished = false;
    ongoing = false;
    showCheckIn = false;

    registered = false;
    checkIn = false;
    checkInMode = CheckInMode.none;
    _stopAutoCheckIn();
    checkedIn = false;
    checkedOut = false;

    areCurrentRoundFinished = false;

    limit = 99;
    currentRound = 0;
    rounds = 1;
    roundTimers = {};

    // Messages
    eventMessages = [];
    _readMessageIds = {};
  }

  void _rebuildGroupsIndexFromPlayers() {
    groupsByRound.clear();
    if (!(allowsGrouping && eventType == EventType.flex)) {
      _log('groups index: grouping disabled or not flex → cleared');
      return;
    }
    for (final p in players) {
      final List<Round>? rs = p.rounds;
      if (rs == null || p.uid == null) continue;
      for (int i = 0; i < rs.length; i++) {
        final int? g = rs[i].group;
        if (g == null || g <= 0) continue;
        final roundMap = groupsByRound.putIfAbsent(
          i,
          () => <int, Map<String, dynamic>>{},
        );
        final groupMap = roundMap.putIfAbsent(
          g,
          () => <String, dynamic>{'members': <String, bool>{}},
        );
        final members = groupMap['members'] as Map<String, bool>;
        members[p.uid!] = true;
      }
    }
    int totalGroups = 0;
    for (final round in groupsByRound.values) {
      totalGroups += round.length;
    }
    _log(
      'groups index rebuilt from players: rounds=${groupsByRound.length}, groups=$totalGroups',
    );
  }

  List<int> calculatePositions(
    List<LeaguePlayer> players,
    bool total,
    int tabIndex,
  ) {
    // Create a list of tuples (player index, total hits for each player)
    List<MapEntry<int, int>> scores = players.asMap().entries.map((entry) {
      int totalHits;
      if (total) {
        totalHits =
            entry.value.rounds?.fold(
              0,
              (sum, round) => sum! + roundRankValue(round),
            ) ??
            0;
      } else {
        final rs = entry.value.rounds;
        totalHits = (rs != null && tabIndex >= 1 && rs.length >= tabIndex)
            ? roundRankValue(rs[tabIndex - 1])
            : 0;
      }
      return MapEntry(entry.key, totalHits);
    }).toList();

    // Sort by total hits in descending order
    scores.sort((a, b) => b.value.compareTo(a.value));

    // Assign positions, considering ties
    List<int> positions = List.filled(players.length, 0);
    int currentPosition = 1;

    for (int i = 0; i < scores.length; i++) {
      if (i > 0 && scores[i].value == scores[i - 1].value) {
        positions[scores[i].key] = positions[scores[i - 1].key];
      } else {
        positions[scores[i].key] = currentPosition;
      }
      currentPosition++;
    }

    return positions;
  }

  void changeEventRegistrationState(EventRegistrationState regState) {
    this.regState = regState;
    eventService.setRegistration(
      eventRef!,
      regState == EventRegistrationState.open,
    );
    notifyListeners();
  }

  bool _sideHasEnteredScores(Map<String, dynamic> side) {
    bool listHasAnyEntry(dynamic raw) {
      if (raw is List) {
        for (final dynamic e in raw) {
          final int v = int.tryParse('$e') ?? 0;
          if (v != 0) return true;
        }
      }
      if (raw is Map) {
        for (final dynamic e in raw.values) {
          final int v = int.tryParse('$e') ?? 0;
          if (v != 0) return true;
        }
      }
      return false;
    }

    if (listHasAnyEntry(side['sequences'])) return true;
    if (listHasAnyEntry(side['puttsPerSequence'])) return true;
    if (listHasAnyEntry(side['tieBreakSequences'])) return true;
    if (listHasAnyEntry(side['tieBreakPuttsPerSequence'])) return true;

    final int score = int.tryParse('${side['score'] ?? 0}') ?? 0;
    if (score != 0) return true;

    final dynamic members = side['members'];
    if (members is List) {
      for (final dynamic raw in members) {
        if (raw is! Map) continue;
        final Map<String, dynamic> member = convertKeysToStrings(
          Map<dynamic, dynamic>.from(raw),
        );
        if (listHasAnyEntry(member['sequences'])) return true;
        if (listHasAnyEntry(member['puttsPerSequence'])) return true;
        if (listHasAnyEntry(member['tieBreakSequences'])) return true;
        if (listHasAnyEntry(member['tieBreakPuttsPerSequence'])) return true;
      }
    }
    return false;
  }

  bool _bracketScoresEnteredInRawMatches(dynamic rawMatches) {
    if (rawMatches is! Map) return false;
    final Map<String, dynamic> rounds = convertKeysToStrings(
      Map<dynamic, dynamic>.from(rawMatches),
    );
    for (final dynamic roundRaw in rounds.values) {
      if (roundRaw is! Map) continue;
      final Map<String, dynamic> matchMap = convertKeysToStrings(
        Map<dynamic, dynamic>.from(roundRaw),
      );
      for (final dynamic mRaw in matchMap.values) {
        if (mRaw is! Map) continue;
        final Map<String, dynamic> match = convertKeysToStrings(
          Map<dynamic, dynamic>.from(mRaw),
        );
        final Map<String, dynamic> p1 = (match['player1'] is Map)
            ? convertKeysToStrings(
                Map<dynamic, dynamic>.from(match['player1'] as Map),
              )
            : <String, dynamic>{};
        final Map<String, dynamic> p2 = (match['player2'] is Map)
            ? convertKeysToStrings(
                Map<dynamic, dynamic>.from(match['player2'] as Map),
              )
            : <String, dynamic>{};
        if (_sideHasEnteredScores(p1) || _sideHasEnteredScores(p2)) {
          return true;
        }
      }
    }
    return false;
  }

  bool get bracketScoresEntered {
    if (eventType != EventType.bracket) return false;
    return _anyMatchScoresEntered();
  }

  String _displayNameForUid(Map<String, dynamic> playersMap, String? uid) {
    if (uid == null || uid.isEmpty || uid == 'BYE') return 'BYE';
    final String? pairName = pairNameForId(uid);
    if (pairName != null && pairName.isNotEmpty) return pairName;
    final dynamic raw = playersMap[uid];
    if (raw is Map) {
      final Map<String, dynamic> p = convertKeysToStrings(
        Map<dynamic, dynamic>.from(raw),
      );
      final String? name = p['displayName']?.toString();
      if (name != null && name.trim().isNotEmpty) return name.trim();
    }
    for (final p in players) {
      if (p.uid == uid) return p.displayName ?? uid;
    }
    final List<String> teamNames = <String>[];
    playersMap.forEach((_, rawPlayer) {
      if (rawPlayer is! Map) return;
      final Map<String, dynamic> p = convertKeysToStrings(
        Map<dynamic, dynamic>.from(rawPlayer),
      );
      if ((p['pairId'] ?? '').toString() != uid) return;
      final String name = (p['displayName'] ?? '').toString().trim();
      if (name.isNotEmpty) teamNames.add(name);
    });
    if (teamNames.isNotEmpty) {
      return teamNames.join(' / ');
    }
    return uid;
  }

  Future<void> syncBracketProgressionFromMatches() async {
    if (eventRef == null || eventType != EventType.bracket) return;
    if (_isSyncingBracketProgression) {
      _bracketChangedWhileSyncing = true;
      return;
    }
    _isSyncingBracketProgression = true;
    try {
      do {
        _bracketChangedWhileSyncing = false;
        final DatabaseReference? ref = eventRef;
        if (ref == null) return;
        await _bracketSyncService.syncProgressionFromMatches(
          eventRef: ref,
          eventFormat: eventFormat,
          displayNameForUid: _displayNameForUid,
        );
      } while (_bracketChangedWhileSyncing);
    } finally {
      _isSyncingBracketProgression = false;
    }
  }

  void _setupBracketSyncListener() {
    if (eventRef == null) return;
    _bracketMatchesSubscription ??= eventRef!.child('matches').onValue.listen((
      event,
    ) {
      matchesPerRound = _cornholeService!.parseMatches(event.snapshot.value);
      // The check after creating a round runs before that round's matches
      // arrive here, so it sees one round too few and reports fresh matchups
      // that are already used. Re-run it on the matches as they now stand.
      if (eventFormat == EventFormat.cornhole &&
          pairingMode == PairingMode.swiss) {
        _scheduleSwissFeasibilityRecheck(force: true);
      }
      if (eventType == EventType.bracket) {
        unawaited(syncBracketProgressionFromMatches());
      }
      notifyListeners();
    }, onError: _onListenerError);
  }

  /// True where at least one checked-in player carries a placement from the
  /// event they were copied from, which is the only thing a placement draw can
  /// rank on.
  bool get canSeedBracketByPlacement {
    for (final LeaguePlayer p in checkedInPlayers) {
      if ((p.seedingNumber ?? 0) > 0) return true;
    }
    return false;
  }

  Future<void> generateBracket({
    BracketDrawMode drawMode = BracketDrawMode.random,
  }) async {
    if (eventRef == null) return;
    final DataSnapshot snap = await eventRef!.get();
    if (!snap.exists || snap.value is! Map) return;
    final Map<String, dynamic> eventData = convertKeysToStrings(
      Map<dynamic, dynamic>.from(snap.value as Map),
    );

    if (_bracketScoresEnteredInRawMatches(eventData['matches'])) {
      throw StateError('Cannot regenerate bracket after scoring has started.');
    }
    await eventRef!.child('bracket').remove();
    await eventRef!.update(
      _bracketGenerationService.buildGenerateBracketUpdates(
        eventData: eventData,
        playerMode: playerMode,
        displayNameForUid: _displayNameForUid,
        isValidPairId: _isValidPairId,
        drawMode: drawMode,
        ratings: drawMode == BracketDrawMode.rating
            ? await _bracketSeedRatings(eventData)
            : const <String, int?>{},
      ),
    );
    await syncBracketProgressionFromMatches();
  }

  /// Every entrant's current putting rating, for a draw seeded on rating.
  ///
  /// One read each, in parallel.
  Future<Map<String, int?>> _bracketSeedRatings(
    Map<String, dynamic> eventData,
  ) async {
    final Object? raw = eventData['_players'];
    if (raw is! Map) return const <String, int?>{};

    final List<String> uids = <String>[
      for (final MapEntry<dynamic, dynamic> e in raw.entries)
        if (e.value is Map && (e.value as Map)['isDummy'] != true)
          e.key.toString().trim(),
    ].where((uid) => uid.isNotEmpty).toList(growable: false);

    final Map<String, int?> ratings = <String, int?>{};
    await Future.wait(
      uids.map((uid) async {
        ratings[uid] = await PlayerRatingLookup.currentRating(uid);
      }),
    );
    return ratings;
  }

  /// The current user's result card for this event, or null when they have no
  /// played round to report.
  ///
  /// Assembled here because the placement comes from the same
  /// [calculatePositions] the results screen ranks by, so the card and the
  /// standings can never disagree.
  LeagueEventCardData? buildCardForCurrentUser({
    required List<String> distanceLabels,
    String? flag,
  }) {
    final String? myUid = uid;
    final LeagueEvent? event = activeEvent;
    if (myUid == null || event == null) return null;

    final int index = players.indexWhere((p) => p.uid == myUid);
    if (index < 0) return null;

    if (event.format == EventFormat.cornhole) {
      return _buildCornholeCardForCurrentUser(
        event: event,
        myUid: myUid,
        distanceLabels: distanceLabels,
        flag: flag,
      );
    }

    final List<int> positions = calculatePositions(players, true, 0);
    if (index >= positions.length) return null;

    return LeagueEventCardService.buildForPlayer(
      eventId: event.id ?? eventRef?.key ?? '',
      eventTitle: event.title ?? 'Event',
      format: event.format,
      leagueName: _activeLeagueProv?.activeLeague?.title,
      isSingleEvent: _activeLeagueProv?.isStandaloneSingleEventContext == true,
      rounds: players[index].rounds ?? const <Round>[],
      place: positions[index],
      fieldSize: players.length,
      date: DateTime.tryParse(event.date ?? '') ?? DateTime.now(),
      distanceLabel: LeagueEventCardService.rangeLabel(
        format: event.format,
        distanceLabels: distanceLabels,
        dstIndex: event.sharedDstIndex,
      ),
      flag: flag,
    );
  }

  /// The cornhole card, tallied from the event's matches.
  ///
  /// Cornhole keeps nothing on a player's event round but a finished flag, so
  /// place, hits, putts and rating all come from [CornholeStandingsService] -
  /// the same tally the cornhole leaderboard ranks by.
  LeagueEventCardData? _buildCornholeCardForCurrentUser({
    required LeagueEvent event,
    required String myUid,
    required List<String> distanceLabels,
    String? flag,
  }) {
    // Floating teams last one round, so they are tallied per player and the
    // card reports the player's own run rather than any one team's.
    final bool teamEntrants = isDoubles && !isFloatingTeams;
    final Map<String, String> memberToPair = <String, String>{};
    if (teamEntrants) {
      for (final LeaguePlayer p in players) {
        final String? memberUid = p.uid;
        final String? pairId = p.pairId;
        if (memberUid == null || pairId == null || pairId.isEmpty) continue;
        memberToPair[memberUid] = pairId;
      }
    }

    // In fixed-team doubles the entrant is the team, so the card reports the
    // team's run.
    final List<String> entrantUids = <String>[
      ...<String>{
        for (final LeaguePlayer p in players)
          if (teamEntrants)
            ((p.pairId?.isNotEmpty ?? false) ? p.pairId! : (p.uid ?? ''))
          else
            (p.uid ?? ''),
      }.where((String uid) => uid.isNotEmpty),
    ];
    final String myEntrantUid = teamEntrants
        ? (pairIdForUid(myUid) ?? myUid)
        : myUid;

    final CornholeStandings standings = CornholeStandingsService.build(
      entrantUids: entrantUids,
      matchesPerRound: matchesPerRound,
      memberToPair: memberToPair,
      isDoubles: isDoubles,
      floatingTeams: isFloatingTeams,
    );

    return LeagueEventCardService.buildForCornholeEntrant(
      eventId: event.id ?? eventRef?.key ?? '',
      eventTitle: event.title ?? 'Event',
      standing: standings[myEntrantUid],
      place: standings.placeOf(myEntrantUid),
      fieldSize: entrantUids.length,
      leagueName: _activeLeagueProv?.activeLeague?.title,
      isSingleEvent: _activeLeagueProv?.isStandaloneSingleEventContext == true,
      date: DateTime.tryParse(event.date ?? '') ?? DateTime.now(),
      distanceLabel: LeagueEventCardService.rangeLabel(
        format: EventFormat.cornhole,
        distanceLabels: distanceLabels,
        dstIndex: event.sharedDstIndex,
      ),
      flag: flag,
    );
  }

  /// Fire-and-forget finish, for callers with no UI to hold onto - the Swiss
  /// auto-finish. A TD tapping Finish should use [setEventFinishedState] so it
  /// can show progress and confirm the ratings landed.
  void changeEventFinishedState(EventState eventState) {
    unawaited(setEventFinishedState(eventState));
  }

  /// Finish or reopen the event, completing once any rating work has landed.
  Future<FieldRatingRunSummary> setEventFinishedState(
    EventState eventState,
  ) async {
    this.eventState = eventState;
    final bool isFinished = eventState == EventState.finished;
    eventService.setFinished(eventRef!, isFinished);
    unawaited(
      EventSummaryMirror.mirrorPatch(eventRef!, {'finished': isFinished}),
    );
    _syncLeagueNextEventState(finished: isFinished);
    notifyListeners();

    if (!isFinished) {
      return const FieldRatingRunSummary.notRated(FieldRatingSkipReason.none);
    }

    final FieldRatingRunSummary summary =
        await _applyFieldRatingForFinishedEvent();
    if (await _shouldPublishLastRatedEvent(summary)) {
      // Point the league at this event so followed players can find their
      // result card without loading every event the league has run.
      await _syncLeagueLastRatedEvent();
    }
    return summary;
  }

  /// Whether this finish should point the league at the event.
  ///
  /// Field events are answered by their rating run. Cornhole has already
  /// rated its matches by the time it finishes, so it is asked on its own
  /// terms; only then is the stored toggle worth a read.
  Future<bool> _shouldPublishLastRatedEvent(
    FieldRatingRunSummary summary,
  ) async {
    if (summary.didRate) return true;
    if (eventFormat != EventFormat.cornhole) return false;
    return LeagueLastRatedEventService.shouldPublishOnFinish(
      fieldRoundsRated: false,
      format: eventFormat,
      playerMode: activeEvent?.playerMode,
      ratingEnabled: await _storedRatingEnabled(),
      hasPlayedMatches: _anyMatchScoresEntered(),
    );
  }

  /// The event's rating toggle as stored, which is the authority.
  ///
  /// A TD can save the toggle and finish before the event listener has rebuilt
  /// the in-memory event, so the in-memory value is only the fallback.
  Future<bool> _storedRatingEnabled() async {
    final bool fallback = activeEvent?.ratingEnabled ?? false;
    final DatabaseReference? ref = eventRef;
    if (ref == null) return fallback;
    try {
      final DataSnapshot snapshot = await ref.get();
      return FieldResultsRatingService.ratingEnabledFrom(
        snapshot.value is Map
            ? Map<dynamic, dynamic>.from(snapshot.value! as Map)
            : <dynamic, dynamic>{},
        fallback: fallback,
      );
    } catch (e) {
      _log('rating toggle read failed: $e');
      return fallback;
    }
  }

  /// True when any match in the event has a score on it.
  bool _anyMatchScoresEntered() {
    for (final List<CornholeMatch> round in matchesPerRound.values) {
      for (final CornholeMatch match in round) {
        if (_sideHasEnteredScores(match.player1) ||
            _sideHasEnteredScores(match.player2)) {
          return true;
        }
      }
    }
    return false;
  }

  /// Follows the event's league for a player who just joined it.
  ///
  /// Registering for an event is how a player says they are part of a league,
  /// and following it is what puts the league's events, and their result card
  /// when it is rated, in front of them. Applies to players a TD adds too,
  /// who have no way to follow on their own.
  ///
  /// Best-effort: a failed follow must never break the registration. Dummies
  /// have no account to follow with, and standalone single events have no
  /// league to follow.
  Future<void> _followLeagueForJoiningPlayer({
    required String uid,
    required bool isDummy,
    required bool isStandaloneSingleEvent,
  }) async {
    if (isDummy || isStandaloneSingleEvent) return;
    if (!LeagueEventCardService.isFollowableUid(uid)) return;
    final String? leagueId = _activeLeagueProv?.activeLeague?.id;
    if (leagueId == null || leagueId.isEmpty) return;

    try {
      await leagueService.followLeagueForUser(leagueId: leagueId, userId: uid);
      _log('joinEvent: $uid now follows league $leagueId');
    } catch (error) {
      _log('joinEvent: follow league $leagueId for $uid FAILED: $error');
    }
  }

  /// Caches this event on its league as the most recently rated one.
  ///
  /// No-op for standalone single events, which have no league to cache on;
  /// those are reached through the event menu's Share entry instead.
  Future<void> _syncLeagueLastRatedEvent() async {
    if (_activeLeagueProv?.isStandaloneSingleEventContext == true) return;
    await _lastRatedEventService.trySet(
      leagueId: _activeLeagueProv?.activeLeague?.id,
      eventId: activeEvent?.id,
      title: activeEvent?.title ?? 'Event',
    );
  }

  /// Feeds a finished Stormputt/Stations event into the player rating.
  ///
  /// Never throws; the service guards on format, player mode and the event's
  /// rating toggle, so this is a no-op elsewhere.
  Future<FieldRatingRunSummary> _applyFieldRatingForFinishedEvent() async {
    final DatabaseReference? ref = eventRef;
    if (ref == null) {
      return const FieldRatingRunSummary.notRated(
        FieldRatingSkipReason.notFieldEvent,
      );
    }
    try {
      return await FieldResultsRatingService(
        eventRef: ref,
        logger: (m) => _log(m),
      ).applyForEvent(activeEvent: activeEvent);
    } catch (e) {
      _log('field rating after finish ERROR: $e');
      return const FieldRatingRunSummary.notRated(
        FieldRatingSkipReason.notFieldEvent,
      );
    }
  }

  void startEvent() {
    eventService.setStarted(eventRef!, true);
    unawaited(EventSummaryMirror.mirrorPatch(eventRef!, {'started': true}));
    _syncLeagueNextEventState(started: true);
    notifyListeners();
  }

  Map<int, RoundTimer> _parseRoundTimers(Object? raw) {
    final Map<int, RoundTimer> timers = {};
    if (raw is Map) {
      raw.forEach((key, val) {
        final int? index = int.tryParse(key.toString());
        if (index != null && val is Map) {
          timers[index] = RoundTimer.fromJson(val);
        }
      });
    } else if (raw is List) {
      for (int i = 0; i < raw.length; i++) {
        final Object? val = raw[i];
        if (val is Map) timers[i] = RoundTimer.fromJson(val);
      }
    }
    return timers;
  }

  Future<void> _writeRoundTimer(int roundIndex, RoundTimer? timer) async {
    if (timer == null) {
      roundTimers.remove(roundIndex);
    } else {
      roundTimers[roundIndex] = timer;
    }
    await eventRef!.child('roundTimes/$roundIndex').set(timer?.toJson());
  }

  Future<void> _startRoundTimer(int roundIndex) async {
    // Flex players each play on their own time, so a shared round clock
    // means nothing there.
    if (eventType == EventType.flex) return;
    final RoundTimer timer = roundTimers[roundIndex] ?? const RoundTimer();
    if (timer.ended || timer.isRunning) return;
    await _writeRoundTimer(roundIndex, timer.started(DateTime.now()));
  }

  /// Banks the time played so far. [end] also locks the timer for good.
  Future<void> _stopRoundTimer(int roundIndex, {bool end = false}) async {
    final RoundTimer? timer = roundTimers[roundIndex];
    if (timer == null || (timer.ended && !timer.isRunning)) return;
    if (!timer.isRunning && !end) return;
    await _writeRoundTimer(roundIndex, timer.stopped(DateTime.now(), end: end));
  }

  Future<void> changeCurrentRoundState(int currentRound) async {
    final int nextRound = currentRound < 0 ? 0 : currentRound;
    final int previousRound = this.currentRound;
    this.currentRound = nextRound;

    if (nextRound == 0) {
      // Flex events can have a newer round running than currentRound points
      // at, so a pause stops every running timer.
      for (final int i in roundTimers.keys.toList()) {
        await _stopRoundTimer(i);
      }
    } else if (previousRound > 0 && previousRound != nextRound) {
      await _stopRoundTimer(previousRound - 1);
    }
    if (nextRound > 0) {
      await _startRoundTimer(nextRound - 1);
    }

    if (nextRound == 0) {
      ongoing = false;
      eventState = EventState.notStarted;
    } else {
      started = true;
      ongoing = !finished;
      eventState = finished ? EventState.finished : EventState.ongoing;
    }

    final Map<String, Object?> patch = {
      'currentRound': nextRound,
      if (nextRound > 0) 'started': true,
    };
    await eventRef!.update(patch);
    await EventSummaryMirror.mirrorPatch(eventRef!, patch);
    if (nextRound > 0) {
      _syncLeagueNextEventState(started: true);
    }
    notifyListeners();
  }

  void changeRoundsState(int rounds) {
    this.rounds = rounds;
    eventService.setRounds(eventRef!, this.rounds);
    notifyListeners();
  }

  Future<void> _trackRosterMutation(Future<void> mutation) {
    _rosterMutationFence = _rosterMutationFence
        .then((_) => mutation)
        .catchError((_) {
          // Keep the fence usable even when a write fails.
        });
    return _rosterMutationFence;
  }

  // --- Auto check-in ---

  final AutoCheckInService _autoCheckInService = AutoCheckInService();
  Timer? _autoCheckInTimer;
  bool _autoCheckInRunning = false;
  bool _autoCheckInPromptedForPermission = false;

  /// Why auto check-in has not checked this player in yet, for the event
  /// screen to explain. Null when it is working or does not apply.
  String? autoCheckInHint;

  bool get _autoCheckInApplies =>
      checkInMode == CheckInMode.auto &&
      registered &&
      !checkedIn &&
      !finished &&
      eventRef != null &&
      uid != null;

  /// Starts or stops the auto check-in poll to match the current state.
  ///
  /// The poll only runs while the app is open, because it asks for the
  /// position while the app is in use. A player who opens the app after the
  /// window has opened is checked in on the first pass, so no particular
  /// screen has to be showing.
  void _syncAutoCheckIn() {
    if (!_autoCheckInApplies) {
      _stopAutoCheckIn();
      return;
    }
    if (_autoCheckInTimer != null) return;
    _autoCheckInTimer = Timer.periodic(
      const Duration(seconds: 20),
      (_) => _runAutoCheckIn(),
    );
    _runAutoCheckIn();
  }

  /// Sets [showCheckIn], and checks for auto check-in the moment the window
  /// opens rather than on the next poll tick, up to 20 s later.
  void _setShowCheckIn(bool value) {
    final bool opened = value && !showCheckIn;
    showCheckIn = value;
    if (opened && _autoCheckInTimer != null) _runAutoCheckIn();
  }

  void _stopAutoCheckIn() {
    _autoCheckInTimer?.cancel();
    _autoCheckInTimer = null;
    autoCheckInHint = null;
  }

  Future<void> _runAutoCheckIn() async {
    if (_autoCheckInRunning || !_autoCheckInApplies || !showCheckIn) return;
    final EventLocation? venue = activeEvent?.locationData;
    if (venue == null || !venue.hasCoordinates) return;

    _autoCheckInRunning = true;
    try {
      final bool mayPrompt = !_autoCheckInPromptedForPermission;
      _autoCheckInPromptedForPermission = true;
      final bool? atVenue = await _autoCheckInService.isAtVenue(
        venue,
        mayPrompt: mayPrompt,
      );
      if (!_autoCheckInApplies) return;

      final String? hint = switch (atVenue) {
        null => 'Location is off, so check in with the button.',
        false => 'You are checked in automatically once you are at the venue.',
        true => null,
      };
      if (hint != autoCheckInHint) {
        autoCheckInHint = hint;
        notifyListeners();
      }
      if (atVenue == true) await playerCheckInOut();
    } finally {
      _autoCheckInRunning = false;
    }
  }

  Future<void> playerCheckInOut() async {
    if (checkedIn) {
      checkedOut = true;
      await _trackRosterMutation(
        eventService.setPlayerCheckedOut(eventRef!, uid!, true),
      );
    }
    checkedIn = true;
    await _trackRosterMutation(
      eventService.setPlayerCheckedIn(eventRef!, uid!, true),
    );
  }

  bool allPlayersCheckedIn() {
    return checkedInPlayers.length == players.length;
  }

  Future<void> checkInAllPlayers() async {
    await _trackRosterMutation(
      eventService.checkInAllPlayers(eventRef!, players),
    );
  }

  Future<void> setPlayerDivision(String uid, String? division) async {
    final String? normalized = _playerEnrollmentService.normalizeDivisionValue(
      division,
    );
    if (isDoubles) {
      final String? pid = pairIdForUid(uid);
      if (pid != null) {
        await setPairDivision(pairId: pid, division: normalized);
        return;
      }
    }
    await eventRef!
        .child('_players')
        .child(uid)
        .child('division')
        .set(normalized);
    notifyListeners();
  }

  Future<void> tdTogglePlayerCheckInOut(
    String playerUid,
    bool value,
    String whatToCheck,
  ) {
    if (whatToCheck == 'checkedIn') {
      checkedIn = value;
      _trackRosterMutation(
        eventService.setPlayerCheckedIn(eventRef!, playerUid, value),
      );
    } else {
      checkedOut = value;
      _trackRosterMutation(
        eventService.setPlayerCheckedOut(eventRef!, playerUid, value),
      );
    }
    // Swiss feasibility recheck triggers on roster changes
    if (eventFormat == EventFormat.cornhole &&
        pairingMode == PairingMode.swiss) {
      _pendingSwissRosterRecheck = true; // defer; snapshot will rebuild roster
    }
    return _rosterMutationFence;
  }

  String? selectedDivisionFilter;

  List<String> get _leagueDivisions =>
      _playerEnrollmentService.normalizedDivisions(_leagueDefaults?.divisions);

  bool get divisionsEnabled =>
      (activeEvent?.divisionsEnabled ?? false) && divisions.isNotEmpty;

  List<String> get divisions {
    return _playerEnrollmentService.resolveDivisions(
      leagueDivisions: _leagueDivisions,
      eventDivisions: activeEvent?.divisions,
    );
  }

  List<LeaguePlayer> get divisionFilteredPlayers {
    return _playerEnrollmentService.filterPlayersByDivision(
      players: players,
      divisionsEnabled: divisionsEnabled,
      selectedDivisionFilter: selectedDivisionFilter,
      effectiveDivisionForPlayer: effectiveDivisionForPlayer,
    );
  }

  void setDivisionFilter(String? division) {
    if (!divisionsEnabled) {
      if (selectedDivisionFilter != null) {
        selectedDivisionFilter = null;
        notifyListeners();
      }
      return;
    }
    final String? normalized = _playerEnrollmentService.normalizeDivisionValue(
      division,
    );
    if (selectedDivisionFilter == normalized) return;
    selectedDivisionFilter = normalized;
    notifyListeners();
  }

  /// [knownProfile] is the player as another event already recorded them, so
  /// a copy does not read their profile back one field at a time.
  ///
  /// [deferPlayerCountSync] leaves the league's next-event headcount alone.
  /// That sync reads the whole event node, so doing it once after a batch
  /// rather than once per player is the difference between one download and
  /// one per person.
  Future joinEvent(
    String? user,
    bool addedByAdmin,
    bool isDummy,
    int rounds, {
    String? division,
    LeaguePlayer? knownProfile,
    bool deferPlayerCountSync = false,
  }) async {
    if (user == null || user.trim().isEmpty) {
      _log('joinEvent aborted: missing user id/name');
      return;
    }
    if (eventRef == null) {
      _log('joinEvent aborted: eventRef is null');
      return;
    }
    final String uidJoining = user;
    final bool isStandaloneSingleEvent =
        _activeLeagueProv?.isStandaloneSingleEventContext == true;
    final bool playerAlreadyLoaded =
        players.any((player) => player.uid == uidJoining) ||
        (activeEvent?.players?.containsKey(uidJoining) ?? false);

    // For flex events default roundsFinished=false; otherwise keep existing rule.
    final List<bool> roundsFinishedStatus = _playerEnrollmentService
        .roundsFinishedStatus(
          rounds: rounds,
          eventType: eventType,
          roundFinished: roundFinished,
        );

    // Initial round should default to group 0; it will be updated after
    // the player joins/is assigned to a group.
    newRound.group = 0;

    final String? normalizedDivision = isDoubles
        ? null
        : _playerEnrollmentService.normalizeDivisionValue(division);
    _log(
      'joinEvent writing player uid=$uidJoining dummy=$isDummy adminAdd=$addedByAdmin standalone=$isStandaloneSingleEvent',
    );
    try {
      await eventService
          .addPlayerToEvent(
            uidJoining,
            newRound,
            isDummy,
            addedByAdmin,
            checkIn,
            eventRef!,
            rounds,
            roundsFinishedStatus,
            division: normalizedDivision,
            knownProfile: knownProfile,
          )
          .timeout(
            _eventWriteTimeout,
            onTimeout: () => throw TimeoutException(
              'Timed out while adding player to the event',
            ),
          );
      // One condition for both contexts, routed by _syncPlayerCountForContext.
      // These were separate branches, and the standalone one ignored
      // deferPlayerCountSync, so copying a field of players into a single
      // event synced the count once per player and then again for the batch.
      if (!playerAlreadyLoaded && !deferPlayerCountSync) {
        await _syncPlayerCountForContext().timeout(
          _eventWriteTimeout,
          onTimeout: () => throw TimeoutException(
            'Timed out while syncing the event player count',
          ),
        );
      }
      await _followLeagueForJoiningPlayer(
        uid: uidJoining,
        isDummy: isDummy,
        isStandaloneSingleEvent: isStandaloneSingleEvent,
      );
      _log('joinEvent completed for $uidJoining');
    } catch (error, stackTrace) {
      _log('joinEvent failed for $uidJoining: $error');
      if (kDebugMode) {
        print(stackTrace);
      }
      rethrow;
    }
    if (eventFormat == EventFormat.cornhole &&
        pairingMode == PairingMode.swiss) {
      _pendingSwissRosterRecheck =
          true; // defer until snapshot updates checkedInPlayers
    }
  }

  Future<List<Map<String, dynamic>>> listCopyPlayerSourceEvents() async {
    if (eventRef == null) return <Map<String, dynamic>>[];
    final DatabaseReference? eventsRef = eventRef!.parent;
    if (eventsRef == null) return <Map<String, dynamic>>[];
    return _playerCopyService.listCopyPlayerSourceEvents(
      eventsRef: eventsRef,
      currentEventId: activeEvent?.id ?? '',
      cached: _activeLeagueProv?.activeLeague?.events,
    );
  }

  /// A source event's roster and placements, in one read.
  Future<SourceEventField> loadSourceEventField(String sourceEventId) async {
    if (eventRef == null || sourceEventId.trim().isEmpty) {
      return SourceEventField.empty;
    }
    final DatabaseReference? eventsRef = eventRef!.parent;
    if (eventsRef == null) return SourceEventField.empty;
    return _playerCopyService.loadSourceEventField(
      eventsRef: eventsRef,
      sourceEventId: sourceEventId,
    );
  }

  /// Copies players across from [sourceEventId].
  ///
  /// [field] is the roster the caller already loaded to show the list. Passing
  /// it back saves reading the whole source event again, which is what the
  /// screen was doing on every "add all".
  /// [onProgress] is called with (done, total) as each player lands, so a
  /// long copy can say how far it has got rather than only that it is busy.
  Future<Map<String, int>> copyPlayersFromEvent({
    required String sourceEventId,
    List<String>? selectedUids,
    SourceEventField? field,
    void Function(int done, int total)? onProgress,
  }) async {
    final SourceEventField source =
        field ?? await loadSourceEventField(sourceEventId);
    final List<LeaguePlayer> sourcePlayers = source.players;
    if (sourcePlayers.isEmpty) {
      return <String, int>{'added': 0, 'skipped': 0};
    }
    final Set<String> existing = players
        .map((p) => (p.uid ?? '').trim())
        .where((e) => e.isNotEmpty)
        .toSet();
    final PlayerCopyPlan copyPlan = _playerEnrollmentService.planCopyPlayers(
      sourcePlayers: sourcePlayers,
      selectedUids: selectedUids,
      existingUids: existing,
    );
    final bool applySeeding = eventType == EventType.bracket;
    final Map<String, int> placementByUid = applySeeding
        ? source.placementByUid
        : const <String, int>{};

    final Map<String, LeaguePlayer> sourceByUid = <String, LeaguePlayer>{
      for (final LeaguePlayer p in sourcePlayers)
        if ((p.uid ?? '').trim().isNotEmpty) (p.uid ?? '').trim(): p,
    };

    int added = 0;
    int skipped = copyPlan.skipped;
    final Map<String, Object?> seedingWrites = <String, Object?>{};
    final int total = copyPlan.uidsToAdd.length;
    onProgress?.call(0, total);
    int done = 0;
    for (final String uidToCopy in copyPlan.uidsToAdd) {
      final LeaguePlayer? sourcePlayer = sourceByUid[uidToCopy];
      if (sourcePlayer == null) {
        skipped++;
        continue;
      }
      await joinEvent(
        uidToCopy,
        true,
        sourcePlayer.isDummy == true,
        rounds,
        division: sourcePlayer.division,
        // The source event already holds their name, PDGA number and country.
        knownProfile: sourcePlayer,
        deferPlayerCountSync: true,
      );
      if (applySeeding) {
        final int? placement = placementByUid[uidToCopy];
        if (placement != null && placement > 0) {
          seedingWrites['_players/$uidToCopy/seedingNumber'] = placement;
        }
      }
      added++;
      done++;
      onProgress?.call(done, total);
    }
    // One write for every placement rather than one per player: copying a
    // field of sixteen was sixteen round trips on its own.
    if (seedingWrites.isNotEmpty) {
      await eventRef!.update(seedingWrites);
    }
    // Deferred out of the loop above: once for the batch, not once each.
    //
    // Routed by context. This called the league sync unconditionally, which
    // returns immediately for a standalone single event, so copying players
    // into one never updated its count. Events went on showing whatever they
    // showed before the copy.
    if (added > 0) {
      await _syncPlayerCountForContext();
    }
    return <String, int>{'added': added, 'skipped': skipped};
  }

  Future addRoundToEvent() async {
    for (final int i in roundTimers.keys.toList()) {
      await _stopRoundTimer(i, end: true);
    }
    // Cornhole uses match trees; do NOT create per-player rounds in the DB.
    if (eventFormat == EventFormat.cornhole) {
      // Advance the round counter only (no per-player writes)
      isCreatingNewRound = true;
      notifyListeners();
      final int nextRound = rounds + 1;
      await eventService.setRounds(eventRef!, nextRound);
      rounds = nextRound;
      isCreatingNewRound = false;
      notifyListeners();
      return;
    }

    // Batch all player round creations + rounds increment via service
    isCreatingNewRound = true;
    // Ensure per-sequence arrays match current stations count for Stations format
    if (eventFormat == EventFormat.stations) {
      final int sc = _currentStationsCount();
      newRound.hitsPerSequence = List<int>.filled(sc, 0);
      newRound.puttsPerSequence = List<int>.filled(sc, 0);
    } else {
      newRound.hitsPerSequence = <int>[];
      newRound.puttsPerSequence = <int>[];
    }
    notifyListeners();

    final int createdIndex = await eventService.addRoundForAllPlayers(
      eventRef: eventRef!,
      players: players,
      baseTemplate: newRound,
      currentRounds: rounds,
    );

    final int newRoundsCount =
        createdIndex + 1; // zero-based index -> human count
    _log(
      'addRoundToEvent: createdIndex=$createdIndex -> newRoundsCount=$newRoundsCount',
    );

    // Persist rounds to the event document so the listener reflects it
    await eventService.setRounds(eventRef!, newRoundsCount);

    // Update local cache immediately (listener will confirm)
    rounds = newRoundsCount;

    // --- Flex grouping propagation: copy previous round's group to the new round ---
    if (allowsGrouping && eventType == EventType.flex) {
      final int newRoundIndex = createdIndex; // 0-based index of the new round
      final int prevIndex = newRoundIndex - 1;
      if (prevIndex >= 0) {
        for (final p in players) {
          if (p.uid == null) continue;
          final List<Round>? rs = p.rounds;
          final int? prevGroup = (rs != null && rs.length > prevIndex)
              ? rs[prevIndex].group
              : null;
          if (prevGroup != null && prevGroup > 0) {
            await eventService.joinGroup(
              eventRef: eventRef!,
              uid: p.uid!,
              roundIndex: newRoundIndex,
              groupNo: prevGroup,
              createdBy: uid,
            );
          }
        }
      }
    }

    isCreatingNewRound = false;
    _log('addRoundToEvent: completed, rounds=$rounds');
    notifyListeners();
    return;
  }

  bool displayGroupsStatus(int roundIndex) {
    return allowsGrouping
        ? currentRound == roundIndex && !finished && !areCurrentRoundFinished
        : false;
  }

  bool groupsReady(int roundIndex) {
    return _groupingCoordinatorService.groupsReady(
      checkedInPlayers: checkedInPlayers,
      roundIndex: roundIndex,
    );
  }

  /// Returns groups map for a round: { groupNo: {members, status, ...} }
  Map<int, Map<String, dynamic>> getGroupsForRound(int roundIndex) {
    final map = groupsByRound[roundIndex];
    if (map == null) return <int, Map<String, dynamic>>{};
    return map;
  }

  /// How many groups [roundIndex] has, from the group number on each
  /// player's round. Works for every event type: [getGroupsForRound] reads
  /// an index that is only built for Flex.
  int groupCountForRound(int roundIndex) {
    final Set<int> groups = <int>{};
    for (final LeaguePlayer p in players) {
      final List<Round>? rs = p.rounds;
      if (rs == null || roundIndex < 0 || roundIndex >= rs.length) continue;
      final int? g = rs[roundIndex].group;
      if (g != null && g > 0) groups.add(g);
    }
    return groups.length;
  }

  /// Returns true iff [uid] is assigned to a non-zero group.
  /// If [roundIndex] is provided, only that round is checked.
  /// Group `0`/`null` counts as not in a group.
  bool isPlayerInGroup(String uid, {int? roundIndex}) {
    if (uid.isEmpty) return false;

    // Find player safely (no fallback instance)
    LeaguePlayer? p;
    try {
      p = players.firstWhere((pl) => pl.uid == uid);
    } catch (_) {
      p = null;
    }
    final List<Round>? rs = p?.rounds;
    if (rs == null || rs.isEmpty) return false;

    if (roundIndex != null) {
      if (roundIndex < 0 || roundIndex >= rs.length) return false;
      final int? g = rs[roundIndex].group;
      return g != null && g > 0;
    }

    for (final r in rs) {
      final int? g = r.group;
      if (g != null && g > 0) return true;
    }
    return false;
  }

  /// True when groups decide who scores together in [roundIndex].
  ///
  /// See [ScoreEntryGateService.groupsActiveForRound].
  bool groupsActiveForRound(int roundIndex) {
    return _scoreEntryGateService.groupsActiveForRound(
      eventType: eventType,
      eventFormat: eventFormat,
      allowsGrouping: allowsGrouping,
      players: players,
      roundIndex: roundIndex,
    );
  }

  /// True when [playerUid] must wait for the TD to place them in a group
  /// before scores can be entered for them in [roundIndex].
  bool isWaitingForGroup(String? playerUid, int roundIndex) {
    if (playerUid == null || playerUid.isEmpty) return false;
    LeaguePlayer? player;
    for (final p in players) {
      if (p.uid == playerUid) {
        player = p;
        break;
      }
    }
    if (player == null) return false;
    return _scoreEntryGateService.isWaitingForGroup(
      eventType: eventType,
      eventFormat: eventFormat,
      allowsGrouping: allowsGrouping,
      players: players,
      player: player,
      roundIndex: roundIndex,
    );
  }

  /// The round the current player would enter scores for right now.
  int get playerScoreRoundIndex {
    final int round = eventType == EventType.flex
        ? currentPlayerRound - 1
        : currentRound - 1;
    return round < 0 ? 0 : round;
  }

  bool hasUngroupedPlayers(int roundIndex) {
    return _groupingCoordinatorService.hasUngroupedPlayers(
      allowsGrouping: allowsGrouping,
      checkedInPlayers: checkedInPlayers,
      roundIndex: roundIndex,
    );
  }

  Future<void> autoFillGroups({required int roundIndex}) async {
    if (!allowsGrouping || activeEvent == null) {
      return;
    }
    int maxGroupSize = activeEvent?.maxGroupSize ?? 5;
    if (maxGroupSize <= 0) maxGroupSize = 5;
    final bool changed = await _groupingCoordinatorService.autoFillGroups(
      eventRef: eventRef!,
      checkedInPlayers: checkedInPlayers,
      roundIndex: roundIndex,
      rounds: rounds,
      allowsGrouping: allowsGrouping,
      eventType: eventType,
      isDoubles: isDoubles,
      maxGroupSize: maxGroupSize,
    );
    if (changed) {
      notifyListeners();
    }
  }

  /// Returns the size (member count) of [groupNo] in [roundIndex].
  int groupSize(int roundIndex, int groupNo) {
    int count = 0;
    for (final p in players) {
      final rs = p.rounds;
      if (rs == null || rs.length <= roundIndex) continue;
      if ((rs[roundIndex].group ?? 0) == groupNo) count++;
    }
    return count;
  }

  /// Whether admins set an override to allow starting under min for the group.
  bool groupUnderMinOverride(int roundIndex, int groupNo) {
    // No group-level overrides without _groups meta; always false
    return false;
  }

  /// Effective minimum for a group = override || event default
  int effectiveMinForGroup(int roundIndex, int groupNo) {
    return activeEvent?.minGroupSize ?? 1;
  }

  /// Can the given player start scoring for [roundIndex] with grouping rules?
  bool canStartScoringFor({
    required String uid,
    required int roundIndex,
    required bool isAdmin,
  }) {
    if (!allowsGrouping) return true; // no groups → always allowed

    // Get player's group number from their round snapshot
    final LeaguePlayer p = players.firstWhere(
      (pl) => pl.uid == uid,
      orElse: () => LeaguePlayer(uid: uid),
    );
    final List<Round>? roundsList = p.rounds;
    final int? groupNo =
        (roundsList != null &&
            roundIndex >= 0 &&
            roundIndex < roundsList.length)
        ? roundsList[roundIndex].group
        : null;

    if (groupNo == null || groupNo == 0) return false; // not in a group yet

    final int size = groupSize(roundIndex, groupNo);
    final bool override = groupUnderMinOverride(roundIndex, groupNo);
    final int minSize = effectiveMinForGroup(roundIndex, groupNo);

    if (isAdmin) return true;
    if (override) return true;
    return size >= minSize;
  }

  bool roundOngoing(int roundIndex) {
    return eventType == EventType.flex
        ? currentRound != 0
        : currentRound == roundIndex;
  }

  bool roundFinished(int roundIndex) {
    if (eventFormat == EventFormat.cornhole) {
      final service = _cornholeService;
      if (service == null) return false;
      return service.roundFinished(
        matchesPerRound: matchesPerRound,
        roundIndex: roundIndex,
      );
    }

    if (eventType == EventType.bracket) {
      final List<CornholeMatch>? list = matchesPerRound[roundIndex];
      if (list == null || list.isEmpty) return false;
      return list.every((m) => m.finished == true);
    }

    if (checkedInPlayers.isEmpty) {
      return false;
    }

    bool hasRoundData = false;

    for (final player in checkedInPlayers) {
      final roundsList = player.rounds;
      if (roundsList == null || roundsList.length <= roundIndex) {
        // Skip players that do not have data for this round. They should not
        // block the creation of the next round.
        continue;
      }

      hasRoundData = true;

      final Round round = roundsList[roundIndex];
      if (!(round.finished ?? false)) {
        return false;
      }
    }

    return hasRoundData;
  }

  /// True once this Flex event's end time has passed. No new rounds start
  /// from then on; the event stays open until the TD finishes it.
  bool get flexWindowClosed => activeEvent?.hasEndedAt(DateTime.now()) ?? false;

  /// The current player has a Flex round under way: its clock was started.
  ///
  /// Scores stay on the phone until the round is saved, so a started clock is
  /// the only sign of a begun round the database holds. A player already on
  /// the score screen when the end passes is never sent away, so their round
  /// can still be saved either way.
  bool get playerRoundUnderWay {
    final int roundIndex = currentPlayerRound - 1;
    if (roundIndex < 0) return false;
    final LeaguePlayer? me = players
        .where((LeaguePlayer p) => p.uid == uid)
        .firstOrNull;
    final List<Round>? list = me?.rounds;
    if (list == null || list.length <= roundIndex) return false;
    final Round round = list[roundIndex];
    if (round.finished == true) return false;
    return round.timerStartedAt != null || (round.timeBankedMs ?? 0) > 0;
  }

  /// Arms [_flexEndTimer] for the event's end time, if it is still ahead.
  void _scheduleFlexEndTimer() {
    _flexEndTimer?.cancel();
    _flexEndTimer = null;
    final DateTime? end = activeEvent?.endDateTime;
    if (end == null || finished) return;
    final Duration wait = end.difference(DateTime.now());
    if (wait.isNegative) return;
    _flexEndTimer = Timer(wait + const Duration(seconds: 1), notifyListeners);
  }

  bool playerRoundFinished(int roundIndex) {
    LeaguePlayer? currentPlayer;
    try {
      currentPlayer = players.firstWhere((player) => player.uid == uid);
    } catch (e) {
      return false;
    }

    final List<Round>? roundsList = currentPlayer.rounds;
    if (roundsList == null || roundsList.length <= roundIndex) {
      return false;
    }

    return roundsList[roundIndex].finished ?? false;
  }

  bool canDeleteRound(int roundIndex) {
    if (currentRound == 0) {
      return false;
    }
    for (final player in players) {
      final List<Round>? roundsList = player.rounds;
      if (roundsList == null || roundsList.length < roundIndex) {
        return false;
      }
      final Round r = roundsList[roundIndex - 1];
      if ((r.finished ?? false) == true) {
        return false;
      }
      if ((r.putts ?? 0) > 0) {
        return false;
      }
    }
    return roundIndex == rounds && rounds != 1;
  }

  /// Why a cornhole round cannot be deleted, or null where it can.
  ///
  /// Only the last round goes, and only while nothing has been scored in it:
  /// no putts thrown, no points, and no score being edited. Byes are finished
  /// from the start, so a finished flag does not count as a score.
  String? cornholeRoundDeleteBlocker(int roundIndex) {
    if (eventFormat != EventFormat.cornhole) return 'Not a cornhole event';
    if (rounds <= 1) return 'You can\'t delete Round 1';
    if (roundIndex != rounds - 1) {
      return 'Only the last round can be deleted';
    }
    if (eventState == EventState.finished) {
      return 'Finished events can\'t be edited';
    }
    for (final CornholeMatch m in matchesPerRound[roundIndex] ?? const []) {
      bool hasEntries(Object? raw) => raw is List && raw.isNotEmpty;
      bool scored(Map<String, dynamic> side) =>
          (int.tryParse('${side['score'] ?? 0}') ?? 0) > 0 ||
          hasEntries(side['sequences']) ||
          hasEntries(side['tieBreakSequences']);
      if (scored(m.player1) || scored(m.player2) || m.editingScore == true) {
        return 'Rounds with registered scores can\'t be deleted';
      }
    }
    return null;
  }

  /// Removes the last cornhole round and its matches, stepping the current
  /// round back where it pointed at the deleted one.
  Future<void> deleteCornholeRound() async {
    final int removeIndex = rounds - 1;
    if (cornholeRoundDeleteBlocker(removeIndex) != null) return;
    await _clearRoundOnServer(removeIndex);
    await _writeRoundTimer(removeIndex, null);
    matchesPerRound.remove(removeIndex);
    if (currentRound == rounds) {
      await changeCurrentRoundState(removeIndex);
    }
    changeRoundsState(removeIndex);
    notifyListeners();
    await _followNewestRound(removeIndex);
  }

  Future deleteRoundFromEvent() async {
    if (currentRound == rounds) {
      currentRound = currentRound - 1;
      changeCurrentRoundState(currentRound);
    }
    final int removeIndex = rounds - 1;
    await _writeRoundTimer(removeIndex, null);
    rounds = removeIndex;
    changeRoundsState(rounds);
    await eventService.deleteRoundForAllPlayers(
      eventRef: eventRef!,
      players: players,
      roundIndex: removeIndex,
    );
    await _followNewestRound(removeIndex);
  }

  /// Makes sure [uid] has a round entry at [roundIndex], and every one
  /// before it. Brackets keep scores on the match, so later bracket rounds
  /// can have no player round, yet a Time clock lives there. Existing
  /// entries are checked in the database and never overwritten.
  Future<void> ensurePlayerRound(String uid, int roundIndex) async {
    if (eventRef == null || uid.isEmpty || roundIndex < 0) return;
    final DatabaseReference roundsRef = eventRef!.child('_players/$uid/rounds');
    for (int i = 0; i <= roundIndex; i++) {
      final DataSnapshot snap = await roundsRef.child('$i').get();
      if (snap.exists) continue;
      await eventService.addRoundForPlayer(
        eventRef: eventRef!,
        uid: uid,
        baseTemplate: newRound,
        index: i,
      );
    }
  }

  Future addPlayerRound(String uid) async {
    if (eventFormat == EventFormat.cornhole) {
      return; // no per-player rounds in Cornhole
    }
    final playerRoundsRef = eventRef!.child('_players/$uid/rounds');
    final playerRoundsSnapshot = await playerRoundsRef.once();
    final Object? raw = playerRoundsSnapshot.snapshot.value;
    final int nextIndex = (raw is List) ? raw.length : 0;

    await eventService.addRoundForPlayer(
      eventRef: eventRef!,
      uid: uid,
      baseTemplate: newRound,
      index: nextIndex,
    );
  }

  void storeAdditionalData() {
    if (currentRound == 0 || currentRound == rounds) {
      return;
    }

    playerAdditionalData.clear();
    for (var player in checkedInPlayers) {
      final roundsList =
          player.rounds; // may be null or shorter than currentRound
      if (roundsList == null || roundsList.isEmpty) {
        continue; // nothing to aggregate for this player yet
      }

      // Use the lesser of currentRound and the available rounds for this player
      final int upto = currentRound <= roundsList.length
          ? currentRound
          : roundsList.length;

      int totalScore = 0;
      for (int i = 0; i < upto; i++) {
        totalScore += roundsList[i].hits ?? 0;
      }

      final int? lastGroup = (upto > 0) ? roundsList[upto - 1].group : null;

      if (player.uid != null) {
        playerAdditionalData[player.uid!] = {
          'totalScore': totalScore,
          'lastRoundGroup': lastGroup,
        };
      }
    }
  }

  void initializeGroupNumbers(int roundIndex) {
    final service = GroupingService(eventRef: eventRef!);
    groupNumbers = service.initializeGroupNumbers(players, roundIndex);
    notifyListeners();
  }

  Future generateGroups(
    int totalPlayers,
    int fullGroups,
    int remainingPlayers,
    int totalGroups,
    int playersPerGroup,
    int round,
    String generatingType, {
    List<LeaguePlayer>? groupPlayers,
  }) async {
    groupNumbers = await _groupingCoordinatorService.generateGroups(
      eventRef: eventRef!,
      checkedInPlayers: checkedInPlayers,
      players: players,
      isDoubles: isDoubles,
      totalPlayers: totalPlayers,
      fullGroups: fullGroups,
      remainingPlayers: remainingPlayers,
      totalGroups: totalGroups,
      playersPerGroup: playersPerGroup,
      round: round,
      generatingType: generatingType,
      groupPlayers: groupPlayers,
    );
    notifyListeners();
  }

  Future updatePlayerGroup(String playerUid, int group, int round) async {
    final service = GroupingService(eventRef: eventRef!);
    await service.updatePlayerGroup(playerUid, group, round);
    if (isDoubles) {
      final LeaguePlayer? mate = pairMateForUid(playerUid);
      if (mate?.uid != null) {
        await service.updatePlayerGroup(mate!.uid!, group, round);
      }
    }
  }

  Future resetGroups(int round) async {
    final service = GroupingService(eventRef: eventRef!);
    await service.resetGroups(checkedInPlayers, round);
    // Drop the emptied groups too, so the setup sheet stops listing them.
    groupNumbers = [0];
    notifyListeners();
  }

  /// Join current user (or target) to a group for a round,
  /// and (for Flex + grouping) keep the same group across ALL rounds.
  Future<void> joinGroup({
    required int roundIndex,
    required int groupNo,
    String? targetUid,
  }) async {
    final String actor = targetUid ?? uid!;
    final List<String> targets = <String>[actor];
    if (isDoubles) {
      final LeaguePlayer? mate = pairMateForUid(actor);
      if (mate?.uid != null) {
        targets.add(mate!.uid!);
      }
    }

    // Join the requested round first (atomic update + group node ensured)
    for (final t in targets) {
      await eventService.joinGroup(
        eventRef: eventRef!,
        uid: t,
        roundIndex: roundIndex,
        groupNo: groupNo,
        createdBy: uid,
      );
    }

    // Persist this choice across all rounds for Flex events with grouping.
    if (allowsGrouping && eventType == EventType.flex) {
      for (int r = 0; r < rounds; r++) {
        if (r == roundIndex) continue; // this round already joined

        // Skip if already in the same group for that round:
        for (final t in targets) {
          final LeaguePlayer p = players.firstWhere(
            (pl) => pl.uid == t,
            orElse: () => LeaguePlayer(uid: t),
          );
          final List<Round>? rs = p.rounds;
          final int? existing = (rs != null && r < rs.length)
              ? rs[r].group
              : null;
          if (existing == groupNo) continue;

          await eventService.joinGroup(
            eventRef: eventRef!,
            uid: t,
            roundIndex: r,
            groupNo: groupNo,
            createdBy: uid,
          );
        }
      }
    }
  }

  /// Leave current group in [roundIndex].
  Future<void> leaveGroup({required int roundIndex, String? targetUid}) async {
    final String actor = targetUid ?? uid!;
    await eventService.leaveGroup(
      eventRef: eventRef!,
      uid: actor,
      roundIndex: roundIndex,
    );
  }

  /// Move a player between groups (admin action).
  Future<void> movePlayerBetweenGroups({
    required int roundIndex,
    required String targetUid,
    required int toGroupNo,
  }) async {
    await eventService.movePlayerBetweenGroups(
      eventRef: eventRef!,
      uid: targetUid,
      roundIndex: roundIndex,
      toGroupNo: toGroupNo,
    );
  }

  /// Admin can toggle allowing a group to start under min size.
  Future<void> setGroupUnderMinOverride({
    required int roundIndex,
    required int groupNo,
    required bool value,
  }) async {
    _log('setGroupUnderMinOverride ignored (no _groups meta)');
  }

  /// Admin can set per-group min/max overrides.
  Future<void> setGroupSizeOverrides({
    required int roundIndex,
    required int groupNo,
    int? minSize,
    int? maxSize,
  }) async {
    _log('setGroupSizeOverrides ignored (no _groups meta)');
  }

  /// Update group lifecycle status.
  Future<void> setGroupStatus({
    required int roundIndex,
    required int groupNo,
    required String status,
  }) async {
    _log('setGroupStatus ignored (no _groups meta)');
  }

  void displayGroupsToggle() {
    displayGroups = !displayGroups;
    notifyListeners();
  }

  Future unregisterFromEvent(String uid) async {
    final bool isStandalone =
        _activeLeagueProv?.isStandaloneSingleEventContext == true;
    bool shouldDecrementPlayerCount = false;
    if (isStandalone) {
      final DataSnapshot existingPlayer = await eventRef!
          .child('_players')
          .child(uid)
          .get();
      shouldDecrementPlayerCount = existingPlayer.exists;
    }
    await eventService.unregister(eventRef!.child('_players'), uid);
    if (shouldDecrementPlayerCount || !isStandalone) {
      await _syncPlayerCountForContext();
    }
    if (eventFormat == EventFormat.cornhole &&
        pairingMode == PairingMode.swiss) {
      _pendingSwissRosterRecheck =
          true; // defer recheck until roster reflects removal
    }
  }

  Future deletePlayerRound(String uid, int index) async {
    await eventService.deletePlayerRound(
      eventRef!.child('_players'),
      uid,
      index,
    );
    notifyListeners();
  }

  Future deleteEvent() async {
    // Covers both kinds of event: `_singleEventsData/{id}` for a standalone
    // event, `_leagueEventsData/{leagueId}/{id}` for a league one. Without
    // this, deleting a league event left its summary behind - a dangling row
    // nothing could open, on every list and card drawn from summaries.
    await EventSummaryMirror.removeSummary(eventRef!);
    await eventRef!.remove();
    await _refreshLeagueNextEvent();
  }

  /// Mirrors a start or finish onto the league's cached next event, so the
  /// leagues page can show Ongoing and Finished. No-op for standalone events.
  void _syncLeagueNextEventState({bool? started, bool? finished}) {
    if (_activeLeagueProv?.isStandaloneSingleEventContext == true) return;
    unawaited(
      _nextEventService.trySyncEventState(
        leagueId: _activeLeagueProv?.activeLeague?.id,
        eventId: activeEvent?.id,
        started: started,
        finished: finished,
      ),
    );
  }

  /// Keeps `_leaguesData/{leagueId}/nextEvent` in step after a league event is
  /// edited or deleted. No-op for standalone single events.
  Future<void> _refreshLeagueNextEvent() async {
    if (_activeLeagueProv?.isStandaloneSingleEventContext == true) {
      debugPrint('[nextEvent] refresh skipped: standalone single event');
      return;
    }
    await _nextEventService.tryRefreshNextEvent(
      _activeLeagueProv?.activeLeague?.id,
    );
  }

  /// Mirrors the registration count to wherever this event's count is kept.
  ///
  /// The count is one of the fields a summary carries, so it belongs on this
  /// event's summary whichever kind of event it is. A league additionally
  /// caches its next event for the leagues page, which is a separate copy and
  /// only worth touching when it points at this event.
  ///
  /// Counted once and passed on, rather than each destination reading it
  /// again.
  Future<void> _syncPlayerCountForContext() async {
    final DatabaseReference? ref = eventRef;
    if (ref == null) return;

    final int playerCount = await _readRegisteredPlayerCount();
    await EventSummaryMirror.mirrorPatch(ref, <String, Object?>{
      'playerCount': playerCount,
    });

    if (_activeLeagueProv?.isStandaloneSingleEventContext == true) return;
    await _nextEventService.trySyncPlayerCount(
      leagueId: _activeLeagueProv?.activeLeague?.id,
      eventId: activeEvent?.id,
      resolveCount: () async => playerCount,
    );
  }

  /// Registered players on the active event, counted from its roster.
  ///
  /// This used to `.get()` the whole event node, so every registration and
  /// every removal downloaded every match and score in the event in order to
  /// count the people in it. The roster alone is enough.
  ///
  /// A `.get()` below a node with an attached listener can come back holding
  /// the listened node instead, which would count the event's own fields as
  /// players, so that case is unpicked rather than trusted.
  ///
  /// `syncPlayerCounts` in Cloud Functions maintains the stored count
  /// independently and recomputes rather than increments, so it repairs drift
  /// this never sees.
  Future<int> _readRegisteredPlayerCount() async {
    final DatabaseReference? ref = eventRef;
    if (ref == null) return 0;
    final DataSnapshot snapshot = await ref.child('_players').get();
    final Object? value = snapshot.value;
    if (value is! Map) return 0;
    // The case the doc comment warns about: what came back is the event node,
    // not the roster, so take the roster out of it.
    if (value.containsKey('_players')) {
      return LeagueNextEventService.playerCountFromEventNode(value);
    }
    return value.length;
  }

  /// Patch event fields in DB. Only non-null params are written.
  ///
  /// [startingValue] is round 1's putts (StormPutt) or distance index
  /// (Cornhole); the form locks it once the event starts.
  Future editEvent({
    String? title,
    String? dateTime,
    String? endDate,
    bool clearEndDate = false,
    String? location,
    EventLocation? locationData,
    bool? clearLocationData,
    bool? checkIn,
    CheckInMode? checkInMode,
    int? maxPlayers,
    String? description,
    bool? winByTwo,
    bool? allowDraws,
    int? baskets,
    bool clearBaskets = false,
    bool? ratingEnabled,
    int? pointsToWin,
    bool? maxSetsEnabled,
    int? maxSets,
    bool? allowsGrouping,
    int? minGroupSize,
    int? maxGroupSize,
    int? startingValue,
    bool? divisionsEnabled,
    List<String>? divisions,
    String? seasonId,
    DoublesPairingMode? doublesPairingMode,
    bool? countsInAllFormats,
  }) async {
    final Map<String, Object?> patch = {};
    if (title != null) patch['title'] = title;
    if (dateTime != null) patch['date'] = dateTime;
    if (endDate != null) patch['endDate'] = endDate;
    if (clearEndDate) patch['endDate'] = null;
    if (location != null) patch['location'] = location;
    if (locationData != null) patch['locationData'] = locationData.toJson();
    if (clearLocationData == true) patch['locationData'] = null;
    if (checkIn != null) patch['checkIn'] = checkIn;
    if (checkInMode != null) {
      patch['checkInMode'] = checkInMode.name;
      patch['checkIn'] = checkInMode.requiresCheckIn;
    }
    if (maxPlayers != null) patch['limit'] = maxPlayers;
    if (description != null) patch['description'] = description;
    if (winByTwo != null) patch['winByTwo'] = winByTwo;
    if (allowDraws != null) patch['allowDraws'] = allowDraws;
    if (baskets != null) patch['baskets'] = baskets;
    if (clearBaskets) patch['baskets'] = null;
    if (ratingEnabled != null) patch['ratingEnabled'] = ratingEnabled;
    if (pointsToWin != null) patch['pointsToWin'] = pointsToWin;
    if (maxSetsEnabled != null) patch['maxSetsEnabled'] = maxSetsEnabled;
    if (maxSets != null) patch['maxSets'] = maxSets;
    if (allowsGrouping != null) patch['allowsGrouping'] = allowsGrouping;
    if (minGroupSize != null) patch['minGroupSize'] = minGroupSize;
    if (maxGroupSize != null) patch['maxGroupSize'] = maxGroupSize;
    final LeagueEvent? event = activeEvent;
    if (startingValue != null && event != null) {
      patch.addAll(
        _roundValuePatch(
          event,
          roundCount: newestRoundIndex + 1,
          changed: <int, int>{
            for (final int i in startingFormatRounds) i: startingValue,
          },
        ),
      );
    }
    if (divisionsEnabled != null) patch['divisionsEnabled'] = divisionsEnabled;
    if (divisions != null) patch['divisions'] = divisions;
    if (seasonId != null) patch['seasonId'] = seasonId;
    if (countsInAllFormats != null) {
      patch['countsInAllFormats'] = countsInAllFormats;
    }
    if (doublesPairingMode != null) {
      patch['doublesPairingMode'] = doublesPairingMode.name;
    }

    if (patch.isEmpty) return; // nothing to update
    await eventRef!.update(patch);
    final Map<String, Object?> dataPatch = EventSummaryMirror.summaryPartOf(
      patch,
    );
    await EventSummaryMirror.mirrorPatch(eventRef!, patch);
    // Only fields mirrored into the cached event can change what it should
    // show, or which event is next.
    if (dataPatch.isNotEmpty) {
      await _refreshLeagueNextEvent();
    }
  }

  /// Why the event's format and type can no longer change, or null while
  /// they still can.
  ///
  /// Registered players stay as they are in every format, so only a score
  /// locks the choice; a started event can still change.
  /// [changeFormatAndType] checks the bracket matches on the server as well.
  String? get formatChangeLockReason {
    // A started event can still change until the first score: the draw is
    // redone for the new setup, and nothing played is lost.
    if (hasScores || bracketScoresEntered) {
      return 'Locked: scores have been entered for this event.';
    }
    return null;
  }

  /// Switches the event to [format] and [type] before anything is played.
  ///
  /// Settings that belong only to the old format are reset: the StormPutt
  /// putt count, the Stations layout and the cornhole distance. A bracket or
  /// cornhole draw made for the old setup is removed, since it was drawn for
  /// a game the event no longer plays. The event is then opened again so the
  /// timers and listeners that depend on format and type match the new ones.
  ///
  /// Throws [StateError] when a score exists or the pair is one the app does
  /// not run. A started event with no scores can still change.
  Future<void> changeFormatAndType({
    required EventFormat format,
    required EventType type,
    required BuildContext context,
    PlayerMode? mode,
  }) async {
    final DatabaseReference? ref = eventRef;
    if (ref == null) return;
    if (format == EventFormat.cornhole && type == EventType.flex) {
      throw StateError('Cornhole cannot be combined with Flex.');
    }

    final EventFormat oldFormat = eventFormat;
    final EventType oldType = eventType;
    final PlayerMode oldMode = playerMode;
    final PlayerMode newMode = mode ?? oldMode;
    if (format == oldFormat && type == oldType && newMode == oldMode) return;
    // Singles has no teams: they are taken apart in the same write.
    final bool dropTeams =
        oldMode == PlayerMode.doubles && newMode == PlayerMode.singles;

    final Map<String, Object?> patch = <String, Object?>{
      'format': format.name,
      'type': type.name,
      'playerMode': newMode.name,
      'stormPuttPutts': format == EventFormat.stormputt
          ? (activeEvent?.stormPuttPutts == 18 ? 18 : 36)
          : null,
      // Per-round formats belong to the old format.
      'roundFormats': null,
      'formatConfig': format == EventFormat.stations
          ? (oldFormat == EventFormat.stations
                ? (activeEvent?.formatConfig ??
                          FormatConfig.starter(name: 'Stations'))
                      .toJson()
                : FormatConfig.starter(name: 'Stations').toJson())
          : null,
      // 99 is "no distance": putting formats do not use one, and a cornhole
      // event needs the admin to pick one before saving.
      if (format != oldFormat) 'dstIndex': 99,
      // A draw belongs to the game it was drawn for.
      'bracket': null,
      'matches': null,
      bracketStatsSavedField: null,
    };
    if (type == EventType.flex) {
      // Flex has no common start, so nobody checks in.
      patch['checkInMode'] = CheckInMode.none.name;
      patch['checkIn'] = false;
    }
    if (doublesPairingMode == DoublesPairingMode.float &&
        !floatingTeamsAllowed(format: format, type: type)) {
      patch['doublesPairingMode'] = DoublesPairingMode.manual.name;
    }

    // Guard and write the whole change atomically. A score, bracket update,
    // or event start racing this transaction makes Firebase rerun the checks
    // against the new value instead of letting this patch overwrite it.
    String? rejection;
    final TransactionResult transaction = await ref.runTransaction((raw) {
      rejection = null;
      if (raw is! Map) {
        rejection = 'The event could not be read.';
        return Transaction.abort();
      }
      final Map<String, dynamic> data = convertKeysToStrings(
        Map<dynamic, dynamic>.from(raw),
      );
      if (eventPlayersHaveEnteredScores(data['_players']) ||
          _bracketScoresEnteredInRawMatches(data['matches'])) {
        rejection = 'Scores have been entered for this event.';
        return Transaction.abort();
      }

      final String? serverFormat = data['format']?.toString().toLowerCase();
      final EventFormat? parsedServerFormat = serverFormat == null
          ? null
          : switch (serverFormat) {
              'cornhole' => EventFormat.cornhole,
              'stations' => EventFormat.stations,
              _ => EventFormat.stormputt,
            };
      final String? serverType = data['type']?.toString();
      final EventType? parsedServerType = serverType == null
          ? null
          : parseEventType(serverType);
      final String? serverMode = data['playerMode']?.toString();
      final PlayerMode serverPlayerMode =
          serverMode?.toLowerCase() == PlayerMode.doubles.name
          ? PlayerMode.doubles
          : PlayerMode.singles;
      if ((parsedServerFormat != null && parsedServerFormat != oldFormat) ||
          (parsedServerType != null && parsedServerType != oldType) ||
          serverPlayerMode != oldMode) {
        rejection =
            'The event changed on another device. Reopen and try again.';
        return Transaction.abort();
      }

      for (final MapEntry<String, Object?> entry in patch.entries) {
        if (entry.value == null) {
          data.remove(entry.key);
        } else {
          data[entry.key] = entry.value;
        }
      }
      final dynamic players = data['_players'];
      if (players is Map) {
        for (final dynamic player in players.values) {
          if (player is! Map) continue;
          // The draw is removed above, so its links on each player go too,
          // and so do wins: with no score entered, the only wins are byes
          // from that draw.
          player.remove('matches');
          player.remove('wins');
          if (dropTeams) player.remove('pairId');
        }
      }
      if (dropTeams) data.remove('_pairs');
      return Transaction.success(data);
    }, applyLocally: false);
    if (!transaction.committed) {
      throw StateError(rejection ?? 'The event could not be changed.');
    }

    await EventSummaryMirror.mirrorPatch(ref, patch);
    await _refreshLeagueNextEvent();

    final DataSnapshot fresh = await ref.get();
    if (!fresh.exists || fresh.value is! Map || !context.mounted) return;
    final LeagueEvent reloaded = LeagueEvent.fromJson(
      Map<String, dynamic>.from(fresh.value as Map),
    );
    reloaded.id = activeEvent?.id ?? ref.key;
    await _activateEvent(
      event: reloaded,
      context: context,
      resolvedEventRef: ref,
    );
  }

  /// Saves [playersToSave]'s scores for [roundIndex]. This runs for a whole
  /// round (the TD's Save) but also for one group or one finished match, so
  /// the round timer only ends once nobody is left playing the round.
  ///
  /// [agreedDns] holds the uids the TD agreed to mark as DNS. Anyone else
  /// found without scores is left unsaved and reported back. Null means no
  /// such check.
  Future<RoundSaveResult> finishAndSaveRoundsForPlayers(
    List<LeaguePlayer> playersToSave,
    BuildContext context,
    int roundIndex, {
    Set<String>? agreedDns,
  }) async {
    // Decided before saving: the save itself reaches local state only
    // through the listener, so roundFinished can lag behind it.
    final bool endsRound = _saveEndsRound(playersToSave, roundIndex);
    final RoundSaveResult result = await _saveRoundsForPlayers(
      playersToSave,
      context,
      roundIndex,
      agreedDns,
    );
    if (!result.isComplete) return result;
    if (endsRound || roundFinished(roundIndex)) {
      await _stopRoundTimer(roundIndex, end: true);
    }
    return result;
  }

  /// Whether saving [saving] leaves no one still playing [roundIndex]: every
  /// checked-in player with data for the round is saved already or is in
  /// this save. Match-based formats are left to [roundFinished].
  bool _saveEndsRound(List<LeaguePlayer> saving, int roundIndex) {
    if (eventFormat == EventFormat.cornhole || eventType == EventType.bracket) {
      return false;
    }
    final Set<String> uids = {
      for (final p in saving)
        if (p.uid != null) p.uid!,
    };
    bool hasRoundData = false;
    for (final player in checkedInPlayers) {
      final List<Round>? roundsList = player.rounds;
      if (roundsList == null || roundsList.length <= roundIndex) continue;
      hasRoundData = true;
      if (roundsList[roundIndex].finished ?? false) continue;
      if (!uids.contains(player.uid)) return false;
    }
    return hasRoundData;
  }

  Future<RoundSaveResult> _saveRoundsForPlayers(
    List<LeaguePlayer> playersToSave,
    BuildContext context,
    int roundIndex,
    Set<String>? agreedDns,
  ) async {
    if (eventFormat == EventFormat.cornhole) {
      // Delegate Cornhole save logic to service
      isSaving = true;
      saveProgress = 0.0;
      _log(
        'finishAndSaveRoundsForPlayers: (Cornhole) round=$roundIndex targets=${playersToSave.length}',
      );
      notifyListeners();

      final Set<String> targets = {
        for (final p in playersToSave)
          if (p.uid != null) p.uid!,
      };
      final List<String> names = <String>[
        for (final LeaguePlayer p in playersToSave)
          p.displayName ?? 'Unknown player',
      ];

      try {
        final service = CornholeResultsService(
          eventRef: eventRef!,
          dstIndex: dstIndexForRound(roundIndex),
          logger: (m) => _log(m),
        );

        // As stored: the last score may not have reached this phone's copy.
        final DataSnapshot stored = await eventRef!
            .child('matches/$roundIndex')
            .get()
            .timeout(_roundSaveTimeout);
        final List<CornholeMatch> roundMatches = List<CornholeMatch>.from(
          CornholeMatchService(eventRef: eventRef!).parseMatches(
                <String, Object?>{'$roundIndex': stored.value},
              )[roundIndex] ??
              const [],
        );
        if (!context.mounted) return RoundSaveResult(notSaved: names);

        final List<String> notSaved = await service.saveRound(
          matches: roundMatches,
          targetUids: targets,
          roundIndex: roundIndex,
          context: context,
          ratingEnabled: activeEvent?.ratingEnabled ?? false,
          onProgress: (p) {
            saveProgress = p;
            notifyListeners();
          },
        );
        return RoundSaveResult(notSaved: notSaved);
      } catch (e, st) {
        _log('finishAndSaveRoundsForPlayers (Cornhole) ERROR: $e');
        if (kDebugMode) {
          print(st);
        }
        return RoundSaveResult(notSaved: names);
      } finally {
        isSaving = false;
        saveProgress = 0.0;
        _log('finishAndSaveRoundsForPlayers (Cornhole) complete');
        notifyListeners();
      }
    }

    if (eventType == EventType.bracket) {
      final List<String> notSaved = await _saveBracketMatchResults(
        playersToSave: playersToSave,
        roundIndex: roundIndex,
      );
      return RoundSaveResult(notSaved: notSaved);
    }

    return _savePuttRounds(playersToSave, roundIndex, agreedDns);
  }

  /// How long a save waits for the database before the user is told it was
  /// not confirmed. The save itself may still land later, which is safe: it
  /// always works on the round as stored at that moment, and gives up if
  /// another event has been opened since.
  static const Duration _roundSaveTimeout = Duration(seconds: 15);

  /// Saves Stormputt and Stations rounds.
  Future<RoundSaveResult> _savePuttRounds(
    List<LeaguePlayer> playersToSave,
    int roundIndex,
    Set<String>? agreedDns,
  ) async {
    final List<String> notSaved = <String>[];
    final List<String> withoutScores = <String>[];
    isSaving = true;
    saveProgress = 0.0;
    notifyListeners();
    final double progressIncrement = playersToSave.isEmpty
        ? 0
        : 100.0 / playersToSave.length;
    try {
      await Future.wait(<Future<void>>[
        for (final LeaguePlayer player in playersToSave)
          if (player.uid?.isNotEmpty ?? false)
            () async {
              try {
                final bool handled = await _savePuttRound(
                  player,
                  roundIndex,
                  allowDns: agreedDns?.contains(player.uid) ?? true,
                ).timeout(_roundSaveTimeout);
                if (!handled) {
                  withoutScores.add(player.displayName ?? 'Unknown player');
                }
              } catch (error) {
                _log('round $roundIndex not saved for ${player.uid}: $error');
                notSaved.add(player.displayName ?? 'Unknown player');
              }
              saveProgress += progressIncrement;
              notifyListeners();
            }(),
      ]);
    } finally {
      isSaving = false;
      saveProgress = 0.0;
      notifyListeners();
    }
    return RoundSaveResult(notSaved: notSaved, withoutScores: withoutScores);
  }

  /// Holds the key a saved round still has to be put in the player's
  /// statistics under, next to the round's `finished`.
  static const String _savingKeyField = 'savingKey';

  /// Saves one player's round from what the database holds, never from this
  /// phone's copy, which may be older than the scores it would replace.
  ///
  /// The round is finished first, with the key its statistics will get. The
  /// key goes away in the same write as the statistics, so a save that
  /// stopped half way is picked up by the next one, and only counts once.
  ///
  /// False when the round was left alone because it has no scores and
  /// [allowDns] is off.
  Future<bool> _savePuttRound(
    LeaguePlayer player,
    int roundIndex, {
    required bool allowDns,
  }) async {
    final bool isStations = eventFormat == EventFormat.stations;
    final DatabaseReference ref = eventRef!;
    final int session = _eventSession;
    final DatabaseReference eventRound = ref.child(
      '_players/${player.uid}/rounds/$roundIndex',
    );
    final String newKey = ref.root.child('_dgputt2/${player.uid}').push().key!;
    String statsKey = newKey;
    RoundSavePlan? plan;
    _PlayerStatsRound? stats;
    Object? planError;
    final TransactionResult result = await eventRound.runTransaction((
      Object? stored,
    ) {
      plan = null;
      stats = null;
      planError = null;
      if (session != _eventSession) {
        planError = 'another event was opened before the save landed';
        return Transaction.abort();
      }
      // Null can just mean "not loaded here yet". Handing it back makes
      // the database answer with the real round and run this again.
      if (stored == null) return Transaction.success(null);
      if (stored is! Map) return Transaction.abort();
      final Map<String, Object?> node = <String, Object?>{
        for (final MapEntry<Object?, Object?> e in stored.entries)
          e.key.toString(): e.value,
      };
      final String? pendingKey = node[_savingKeyField]?.toString();
      final bool onlyStatsLeft =
          pendingKey != null && (Round.fromJson(node).finished ?? false);
      statsKey = pendingKey ?? newKey;
      try {
        plan = planRoundSave(
          onlyStatsLeft ? <String, Object?>{...node, 'finished': false} : node,
          stationCount: isStations
              ? inRound(roundIndex, _currentStationsCount)
              : null,
          keepExtraStations: isTargetRound,
          requiredPutts: inRound(roundIndex, () => totalPuttsRequired),
          pointsFor: (List<int> hits, List<int>? masks) =>
              _pointsInRound(roundIndex, hits, masks),
          // Target and HORSE rounds end on their own station, not after
          // a fixed number of putts.
          isComplete: isTargetRound
              ? (Round round) => isRoundComplete(
                  round,
                  owner: player,
                  roundIndex: roundIndex,
                )
              : null,
          roundTimeMs: isTimedRound ? roundTimeMs : null,
        );
        final RoundSavePlan? p = plan;
        // Worked out here, while the event's format is still at hand.
        if (p != null && !p.dns && !p.dnf && !(player.isDummy ?? false)) {
          stats = isStations
              ? _statsRoundFor(player, p, roundIndex)
              : inRound(roundIndex, () => _stormputtStatsRound(player.uid!, p));
        }
      } catch (error) {
        plan = null;
        planError = error;
      }
      final RoundSavePlan? planned = plan;
      if (planned == null || (planned.dns && !allowDns)) {
        return Transaction.abort();
      }
      return Transaction.success(<String, Object?>{
        ...onlyStatsLeft ? node : planned.data,
        _savingKeyField: stats == null ? null : statsKey,
      });
    }, applyLocally: false);

    if (planError != null) throw StateError('$planError');
    final RoundSavePlan? saved = plan;
    // Nothing to save: no such round, or it is saved already.
    if (saved == null) return true;
    if (saved.dns && !allowDns) return false;
    if (!result.committed) throw StateError('The save was not committed.');

    final _PlayerStatsRound? statsRound = stats;
    if (statsRound == null) return true;
    final DatabaseReference personal = ref.root.child(
      '_dgputt2/${player.uid}/$statsKey',
    );
    final DatabaseReference marker = eventRound.child(_savingKeyField);
    try {
      await _writeStatsRound(
        statsRound,
        key: statsKey,
        event: ref,
        marker: marker,
        markerValue: null,
      );
    } catch (_) {
      // Turned down because another phone saved it first is fine.
      if (!(await personal.get()).exists) rethrow;
      await marker.remove();
    }
    return true;
  }

  /// Puts [round] in the player's statistics under [key], in one write with
  /// the [marker] that says so. The rules turn down a second round under the
  /// same key, so it can't be counted twice.
  Future<void> _writeStatsRound(
    _PlayerStatsRound round, {
    required String key,
    required DatabaseReference event,
    required DatabaseReference marker,
    required Object? markerValue,
  }) async {
    final Map<String, Object?> data = <String, Object?>{
      ...ScoreService().buildRoundData(round.round, DateTime.now()),
      'eventPath': event.path,
      StationsStatsRound.detailsField: ?round.stations,
    };
    await event.root.update(<String, Object?>{
      marker.path: markerValue,
      '_dgputt2/${round.uid}/$key': data,
      '_dgputt2/_rounds/$key': <String, Object?>{...data, 'user': round.uid},
    });
  }

  /// What a Stormputt round is called in the statistics, for the round in
  /// scope (see [inRound]).
  String get _stormputtGame =>
      totalPuttsRequired == 18 ? 'stormputt18' : 'stormputt';

  List<String> _statsTags(StationsStatsRound stats) => <String>[
    'League',
    if (stats.incomplete) StationsStatsRound.incompleteTag,
  ];

  /// [player]'s saved Stations round for their personal statistics, or null
  /// when the round's format doesn't save there.
  _PlayerStatsRound? _statsRoundFor(
    LeaguePlayer player,
    RoundSavePlan saved,
    int roundIndex,
  ) => inRound(roundIndex, () {
    final FormatConfig? cfg = formatConfigForRound(roundIndex);
    if (cfg == null || !cfg.savesToStats) return null;
    final Round round = Round.fromJson(Map<String, dynamic>.from(saved.data));
    final StationsStatsRound? stats = StationsStatsRound.from(
      cfg: cfg,
      round: round,
      roundIndex: roundIndex,
      progress: targetProgressFor(round, owner: player, roundIndex: roundIndex),
      timeMs: isTimedRound ? roundTimeMs(round) : null,
      // Doubles share the lives and the target; each player's own putts
      // still count.
      teamResult: isDoubles && (cfg.isHorse || cfg.isTargetRound),
    );
    return stats == null ? null : _stationsStatsRound(player.uid!, stats);
  });

  _PlayerStatsRound _stationsStatsRound(String uid, StationsStatsRound stats) =>
      (
        uid: uid,
        round: Round(
          game: stats.game,
          dst: '',
          score: stats.score,
          hits: stats.hits,
          putts: stats.putts,
          hitsPerDst: stats.hitsPerDst,
          puttsPerDst: stats.puttsPerDst,
          tags: _statsTags(stats),
        ),
        stations: stats.details,
      );

  /// A saved Stormputt round, or null when there are no hits to count.
  _PlayerStatsRound? _stormputtStatsRound(String uid, RoundSavePlan saved) =>
      saved.hits <= 0
      ? null
      : (
          uid: uid,
          round: Round(
            game: _stormputtGame,
            dst: '',
            score: saved.hits,
            hits: saved.hits,
            putts: saved.putts,
            hitsPerDst: saved.round.hitsPerDst ?? const <int>[],
            puttsPerDst: saved.round.puttsPerDst ?? const <int>[],
            tags: const <String>['League'],
          ),
          stations: null,
        );

  /// Statistics rounds of the players in a decided bracket match, empty when
  /// the round's format doesn't save there.
  List<_PlayerStatsRound> _bracketStatsRoundsFor(
    Map<String, dynamic> side1,
    Map<String, dynamic> side2,
    int roundIndex,
  ) => inRound(roundIndex, () {
    if (eventFormat == EventFormat.stormputt) {
      return <_PlayerStatsRound>[
        for (final StormputtStatsRound r in _bracketStatsRounds.forStormputt(
          side1: side1,
          side2: side2,
          doubles: isDoubles,
          puttsPerStation: requiredPuttsPerStation,
        ))
          (
            uid: r.uid,
            round: Round(
              game: _stormputtGame,
              dst: '',
              score: r.hits,
              hits: r.hits,
              putts: r.putts,
              hitsPerDst: r.hitsPerDst,
              puttsPerDst: r.puttsPerDst,
              tags: const <String>['League'],
            ),
            stations: null,
          ),
      ];
    }
    final FormatConfig? cfg = formatConfigForRound(roundIndex);
    if (eventFormat != EventFormat.stations ||
        cfg == null ||
        !cfg.savesToStats) {
      return const <_PlayerStatsRound>[];
    }
    final List<BracketStatsRound> rounds = _bracketStatsRounds.forMatch(
      cfg: cfg,
      side1: side1,
      side2: side2,
      doubles: isDoubles,
      roundIndex: roundIndex,
      timeFor: _matchTimeFor(cfg, roundIndex),
      clockMsFor: (String uid) {
        final Round? round = _roundOfUid(uid, roundIndex);
        return round == null ? 0 : roundTimeMs(round);
      },
    );
    return <_PlayerStatsRound>[
      for (final BracketStatsRound r in rounds)
        _stationsStatsRound(r.uid, r.stats),
    ];
  });

  /// Puts a bracket match's [rounds] on the players' profiles, each only
  /// once: a match can be confirmed again, on this phone or another.
  ///
  /// Returns the names of the players it couldn't be confirmed for.
  Future<List<String>> _saveBracketStatsRounds(
    List<_PlayerStatsRound> rounds, {
    required DatabaseReference event,
    required List<LeaguePlayer> eventPlayers,
    required int roundIndex,
    required String matchId,
  }) async {
    final List<String> notSaved = <String>[];
    await Future.wait(<Future<void>>[
      for (final _PlayerStatsRound r in rounds)
        () async {
          LeaguePlayer? player;
          for (final LeaguePlayer p in eventPlayers) {
            if (p.uid == r.uid) player = p;
          }
          if (player == null || (player.isDummy ?? false)) return;
          try {
            await _saveBracketStatsRound(
              r,
              event: event,
              marker: event.child(
                '$bracketStatsSavedField/$roundIndex/$matchId/${r.uid}',
              ),
            ).timeout(_roundSaveTimeout);
          } catch (error) {
            _log('match $matchId not in statistics for ${r.uid}: $error');
            notSaved.add(player.displayName ?? 'Unknown player');
          }
        }(),
    ]);
    return notSaved;
  }

  /// The marker first holds the key the round will be stored under, then
  /// turns true in the same write as the round. A save that stops half way is
  /// picked up by the next confirm, under the same key, and the rules turn
  /// down a second round there.
  Future<void> _saveBracketStatsRound(
    _PlayerStatsRound round, {
    required DatabaseReference event,
    required DatabaseReference marker,
  }) async {
    final DatabaseReference root = event.root;
    final String newKey = root.child('_dgputt2/${round.uid}').push().key!;
    final TransactionResult claim = await marker.runTransaction(
      (Object? saved) => saved == true
          ? Transaction.abort()
          : Transaction.success(saved ?? newKey),
      applyLocally: false,
    );
    // Already in the statistics.
    if (!claim.committed) return;
    final String key = claim.snapshot.value.toString();
    try {
      await _writeStatsRound(
        round,
        key: key,
        event: event,
        marker: marker,
        markerValue: true,
      );
    } catch (_) {
      // Turned down because another phone saved it first is fine.
      if ((await marker.get()).value != true) rethrow;
    }
  }

  /// Set on a confirmed match that isn't in all players' statistics yet.
  static const String _statsPendingField = 'statsPending';

  /// Saves the match [playersToSave] played. Returns the names of players
  /// whose personal statistics couldn't be saved.
  Future<List<String>> _saveBracketMatchResults({
    required List<LeaguePlayer> playersToSave,
    required int roundIndex,
  }) async {
    if (eventRef == null) return const <String>[];
    if (playersToSave.isEmpty) return const <String>[];

    final Set<String> targetUids = {
      for (final p in playersToSave)
        if (p.uid != null && p.uid!.isNotEmpty) p.uid!,
    };
    if (targetUids.isEmpty) return const <String>[];

    final List<CornholeMatch> roundMatches = List<CornholeMatch>.from(
      matchesPerRound[roundIndex] ?? const <CornholeMatch>[],
    );
    if (roundMatches.isEmpty) return const <String>[];

    final String forcedMatchId = adminRegisterScoreView
        ? adminRegisterScoreMatchId.trim()
        : '';
    final selected = _bracketMatchResolutionService.selectTargetMatch(
      roundMatches: roundMatches,
      targetUids: targetUids,
      forcedMatchId: forcedMatchId,
      sideHasUid: (side, id) =>
          _bracketScoreService.sideHasUid(side: side, uid: id),
    );
    final CornholeMatch? targetMatch = selected.match;
    if (targetMatch == null ||
        (forcedMatchId.isEmpty && selected.overlap <= 0)) {
      return const <String>[];
    }

    final String matchId = targetMatch.id?.toString() ?? '';
    if (matchId.isEmpty) return const <String>[];

    final DatabaseReference event = eventRef!;
    final List<LeaguePlayer> eventPlayers = List<LeaguePlayer>.of(players);
    final List<String> nobodySaved = <String>[
      for (final LeaguePlayer p in playersToSave)
        p.displayName ?? 'Unknown player',
    ];

    // Decided from the match as stored, never from this phone's copy: the
    // other side's last score may not have arrived here yet.
    Map<String, dynamic> side1 = const <String, dynamic>{};
    Map<String, dynamic> side2 = const <String, dynamic>{};
    List<_PlayerStatsRound> statsRounds = const <_PlayerStatsRound>[];
    String winnerId = '';
    Object? planError;
    final TransactionResult result;
    try {
      result = await event
          .child('matches/$roundIndex/$matchId')
          .runTransaction((Object? stored) {
            winnerId = '';
            planError = null;
            // Null can just mean "not loaded here yet". Handing it back makes
            // the database answer with the real match and run this again.
            if (stored == null) return Transaction.success(null);
            try {
              final Map<String, dynamic> match = convertKeysToStrings(
                stored as Map,
              );
              side1 = _bracketSide(match['player1']);
              side2 = _bracketSide(match['player2']);
              // Someone else got there first: their result stands.
              if (match['finished'] == true) {
                final String? winner = BracketProgressionPlanner.winnerUidOf(
                  match,
                );
                if (winner != null) {
                  winnerId = winner;
                  statsRounds = _bracketStatsRoundsFor(
                    side1,
                    side2,
                    roundIndex,
                  );
                  return Transaction.success(match);
                }
              }
              final _BracketMatchState state = _bracketMatchState(
                side1,
                side2,
                roundIndex: roundIndex,
              );
              if (state.winnerId.isEmpty) return Transaction.abort();
              winnerId = state.winnerId;
              // Worked out here, while the event's format and the players'
              // own rounds are still at hand.
              statsRounds = _bracketStatsRoundsFor(side1, side2, roundIndex);
              return Transaction.success(<String, dynamic>{
                ..._bracketMatchNode(
                  match,
                  side1,
                  side2,
                  state,
                  confirmed: true,
                ),
                // Taken away again once they are saved.
                if (statsRounds.isNotEmpty) _statsPendingField: true,
              });
            } catch (error) {
              planError = error;
              return Transaction.abort();
            }
          }, applyLocally: false)
          .timeout(_roundSaveTimeout);
    } catch (error) {
      _log('bracket match $matchId not confirmed: $error');
      return nobodySaved;
    }
    if (planError != null || !result.committed || winnerId.isEmpty) {
      _log('bracket match $matchId not confirmed: ${planError ?? 'undecided'}');
      await _reloadBracketMatches(event);
      return nobodySaved;
    }

    // First, as nothing else on the way can make up for it if it's missed.
    final List<String> notSaved = await _saveBracketStatsRounds(
      statsRounds,
      event: event,
      eventPlayers: eventPlayers,
      roundIndex: roundIndex,
      matchId: matchId,
    );

    Future<void> moveOn() async {
      await event.update(<String, Object?>{
        ..._bracketPersistenceService.buildRoundCleanupUpdates(
          roundIndex: roundIndex,
          side1: side1,
          side2: side2,
        ),
        if (notSaved.isEmpty)
          'matches/$roundIndex/$matchId/$_statsPendingField': null,
      });
      await _propagateBracketWinnerToNextMatch(
        roundIndex: roundIndex,
        matchId: matchId,
        winnerId: winnerId,
        side1: side1,
        side2: side2,
      );
      await syncBracketProgressionFromMatches();
    }

    try {
      await moveOn().timeout(_roundSaveTimeout);
    } catch (error) {
      // Confirming again is safe, and does what is left.
      _log('winner of match $matchId not moved on: $error');
      return nobodySaved;
    }
    return notSaved;
  }

  Future<void> _propagateBracketWinnerToNextMatch({
    required int roundIndex,
    required String matchId,
    required String winnerId,
    required Map<String, dynamic> side1,
    required Map<String, dynamic> side2,
  }) async {
    if (eventRef == null || winnerId.isEmpty) return;
    final Map<String, dynamic> winnerSide =
        (side1['uid']?.toString() ?? '') == winnerId ? side1 : side2;
    final String winnerName =
        winnerSide['displayName']?.toString().trim().isNotEmpty == true
        ? winnerSide['displayName'].toString().trim()
        : _displayNameForUid(<String, dynamic>{}, winnerId);
    final List<Map<String, dynamic>> winnerMembers = <Map<String, dynamic>>[];
    final dynamic membersRaw = winnerSide['members'];
    if (membersRaw is List) {
      for (final dynamic member in membersRaw) {
        if (member is! Map) continue;
        final String muid = member['uid']?.toString() ?? '';
        final String mname = member['displayName']?.toString() ?? '';
        winnerMembers.add(<String, dynamic>{
          'uid': muid,
          'displayName': mname,
          'sequences': <int>[],
        });
      }
    }

    final service = BracketWinnerPropagationService(
      eventRef: eventRef!,
      logger: (m) => _log('[BracketProp] $m'),
    );
    final String currentMatchKey =
        await service.resolveRoundMatchKey(
          roundIndex: roundIndex,
          matchId: matchId,
        ) ??
        matchId;
    await service.propagateWinnerToNextMatch(
      roundIndex: roundIndex,
      currentMatchKey: currentMatchKey,
      currentMatchId: matchId,
      currentShortId: null,
      winnerUid: winnerId,
      winnerName: winnerName,
      winnerMembers: winnerMembers,
    );
  }

  /// [raw] as a match side that can be changed without touching the stored
  /// one.
  Map<String, dynamic> _bracketSide(Object? raw) =>
      raw is Map ? convertKeysToStrings(raw) : <String, dynamic>{};

  /// The match to store: [match] with its sides and result replaced.
  ///
  /// Until it is [confirmed] a decided match stays open, so a mistyped last
  /// putt can be corrected before anyone goes through.
  Map<String, dynamic> _bracketMatchNode(
    Map<String, dynamic> match,
    Map<String, dynamic> side1,
    Map<String, dynamic> side2,
    _BracketMatchState state, {
    required bool confirmed,
  }) {
    final String winnerId = confirmed ? state.winnerId : '';
    final String uid1 = side1['uid']?.toString() ?? '';
    final String uid2 = side2['uid']?.toString() ?? '';
    return <String, dynamic>{
      ...match,
      'player1': <String, dynamic>{
        ...side1,
        'winner': winnerId.isNotEmpty && winnerId == uid1,
      },
      'player2': <String, dynamic>{
        ...side2,
        'winner': winnerId.isNotEmpty && winnerId == uid2,
      },
      'scoreA': state.scoreA,
      'scoreB': state.scoreB,
      'started': state.started,
      'finished': winnerId.isNotEmpty,
      'status': _bracketMatchResolutionService.statusForWinner(
        winnerId: winnerId,
        uid1: uid1,
        uid2: uid2,
      ),
      'winnerId': winnerId.isEmpty ? null : winnerId,
    };
  }

  /// Fetches the matches again after a write was turned down, so the screen
  /// shows what is stored rather than the score that was refused.
  Future<void> _reloadBracketMatches(DatabaseReference event) async {
    try {
      final DataSnapshot snapshot = await event
          .child('matches')
          .get()
          .timeout(_roundSaveTimeout);
      final CornholeMatchService? service = _cornholeService;
      if (service == null || !identical(event, eventRef)) return;
      matchesPerRound = service.parseMatches(snapshot.value);
      notifyListeners();
    } catch (error) {
      _log('bracket matches not reloaded: $error');
    }
  }

  Future<void> updateBracketMatchDraftForPlayer({
    required String uid,
    required Round round,
    required int roundIndex,
  }) async {
    if (eventRef == null) return;
    if (eventType != EventType.bracket || eventFormat == EventFormat.cornhole) {
      return;
    }
    if (uid.isEmpty) return;

    final LeaguePlayer? player = () {
      for (final p in players) {
        if (p.uid == uid) return p;
      }
      return null;
    }();
    final String? pairId = player?.pairId;
    final bool doublesSide = isDoubles;

    final List<CornholeMatch> roundMatches = List<CornholeMatch>.from(
      matchesPerRound[roundIndex] ?? const <CornholeMatch>[],
    );
    CornholeMatch? targetMatch;
    String sideKey = '';
    final String forcedMatchId = adminRegisterScoreView
        ? adminRegisterScoreMatchId.trim()
        : '';
    for (final CornholeMatch match in roundMatches) {
      if (forcedMatchId.isNotEmpty &&
          (match.id?.toString().trim() ?? '') != forcedMatchId) {
        continue;
      }
      if (_bracketScoreService.sideHasUid(
        side: match.player1,
        uid: uid,
        pairId: pairId,
      )) {
        targetMatch = match;
        sideKey = 'player1';
        break;
      }
      if (_bracketScoreService.sideHasUid(
        side: match.player2,
        uid: uid,
        pairId: pairId,
      )) {
        targetMatch = match;
        sideKey = 'player2';
        break;
      }
    }
    if (targetMatch == null || sideKey.isEmpty) return;

    final String matchId = targetMatch.id?.toString() ?? '';
    if (matchId.isEmpty) return;

    List<int> seq = List<int>.from(
      (round.hitsPerSequence ?? const <int>[]).cast<int>(),
    );
    List<int> puttsSeq = List<int>.from(
      (round.puttsPerSequence ?? const <int>[]).cast<int>(),
    );
    List<int> tieBreakSeq = List<int>.from(
      (round.tieBreakHitsPerSequence ?? const <int>[]).cast<int>(),
    );
    List<int> tieBreakPutts = List<int>.from(
      (round.tieBreakPuttsPerSequence ?? const <int>[]).cast<int>(),
    );
    final normalizedMain = _bracketScoreService.normalizeScoreLists(
      seq,
      puttsSeq,
    );
    seq = normalizedMain.seq;
    puttsSeq = normalizedMain.putts;
    final normalizedTieBreak = _bracketScoreService.normalizeScoreLists(
      tieBreakSeq,
      tieBreakPutts,
    );
    tieBreakSeq = normalizedTieBreak.seq;
    tieBreakPutts = normalizedTieBreak.putts;
    final List<int>? madeMasks = round.madePerSequence;
    final int score =
        _pointsInRound(roundIndex, seq, madeMasks) +
        _tieBreakInRound(roundIndex, tieBreakSeq);

    /// This player's scores on their side as stored, partner's included.
    Map<String, dynamic> withScores(Map<String, dynamic> existingSide) {
      final String sideUid = existingSide['uid']?.toString() ?? uid;
      final String displayName =
          player?.displayName ??
          existingSide['displayName']?.toString() ??
          sideUid;

      List<Map<String, dynamic>> members =
          ((existingSide['members'] as List?) ?? const <dynamic>[])
              .whereType<Map>()
              .map((m) => Map<String, dynamic>.from(m))
              .toList();

      members = _bracketScoreService.upsertMemberScore(
        members: members,
        doublesSide: doublesSide,
        sideUid: sideUid,
        uid: uid,
        displayName: displayName,
        seq: seq,
        puttsSeq: puttsSeq,
        tieBreakSeq: tieBreakSeq,
        tieBreakPutts: tieBreakPutts,
        score: score,
        madeMasks: madeMasks,
      );

      final List<int> sideSeq = doublesSide
          ? _bracketScoreService.sumMemberLists(members, 'sequences')
          : seq;
      final List<int> sidePutts = doublesSide
          ? _bracketScoreService.sumMemberLists(members, 'puttsPerSequence')
          : puttsSeq;
      final List<int> sideTieBreakSeq = doublesSide
          ? _bracketScoreService.sumMemberLists(members, 'tieBreakSequences')
          : tieBreakSeq;
      final List<int> sideTieBreakPutts = doublesSide
          ? _bracketScoreService.sumMemberLists(
              members,
              'tieBreakPuttsPerSequence',
            )
          : tieBreakPutts;
      final int sideScore =
          inRound(
            roundIndex,
            () => _sideRegulationPoints(
              doublesSide: doublesSide,
              members: members,
              sideSeq: sideSeq,
              singlesMasks: madeMasks,
            ),
          ) +
          _tieBreakInRound(roundIndex, sideTieBreakSeq);

      return <String, dynamic>{
        ...existingSide,
        'uid': sideUid,
        'displayName': existingSide['displayName']?.toString() ?? displayName,
        'sequences': sideSeq,
        'puttsPerSequence': sidePutts,
        'tieBreakSequences': sideTieBreakSeq,
        'tieBreakPuttsPerSequence': sideTieBreakPutts,
        if (!doublesSide && madeMasks != null) 'madePerSequence': madeMasks,
        'score': sideScore,
        'winner': false,
        'members': members,
      };
    }

    final DatabaseReference event = eventRef!;
    final bool asAdmin = adminRegisterScoreView;
    Map<String, dynamic> side1 = const <String, dynamic>{};
    Map<String, dynamic> side2 = const <String, dynamic>{};
    String winnerId = '';
    Object? planError;
    // Only this player's scores change; everything else stays as stored, so
    // two phones scoring the same match can't overwrite each other.
    final TransactionResult result = await event
        .child('matches/$roundIndex/$matchId')
        .runTransaction((Object? stored) {
          winnerId = '';
          planError = null;
          // Null can just mean "not loaded here yet". Handing it back makes
          // the database answer with the real match and run this again.
          if (stored == null) return Transaction.success(null);
          try {
            final Map<String, dynamic> match = convertKeysToStrings(
              stored as Map,
            );
            // Confirmed: from then on only the TD can correct it.
            final bool confirmed = match['finished'] == true;
            if (confirmed && !asAdmin) return Transaction.abort();
            side1 = _bracketSide(match['player1']);
            side2 = _bracketSide(match['player2']);
            if (sideKey == 'player1') {
              side1 = withScores(side1);
            } else {
              side2 = withScores(side2);
            }
            final _BracketMatchState state = _bracketMatchState(
              side1,
              side2,
              roundIndex: roundIndex,
              currentUid: uid,
              current: round,
            );
            if (confirmed) winnerId = state.winnerId;
            return Transaction.success(
              _bracketMatchNode(
                match,
                side1,
                side2,
                state,
                confirmed: confirmed,
              ),
            );
          } catch (error) {
            planError = error;
            return Transaction.abort();
          }
        }, applyLocally: false);

    if (!result.committed) {
      await _reloadBracketMatches(event);
      if (planError != null) throw StateError('$planError');
      return;
    }
    if (!result.snapshot.exists) {
      throw StateError('match $matchId is no longer in the event');
    }
    // The TD corrected a confirmed match: the right winner goes through.
    if (winnerId.isNotEmpty) {
      await _propagateBracketWinnerToNextMatch(
        roundIndex: roundIndex,
        matchId: matchId,
        winnerId: winnerId,
        side1: side1,
        side2: side2,
      );
    }
    await syncBracketProgressionFromMatches();
  }

  /// Where a match between [side1] and [side2] stands. Under a match rule
  /// the sides get the scores the rule gives them.
  _BracketMatchState _bracketMatchState(
    Map<String, dynamic> side1,
    Map<String, dynamic> side2, {
    required int roundIndex,
    String? currentUid,
    Round? current,
  }) {
    // Target score, HORSE, Survival and Time: the match rule decides, and
    // its side scores replace the points (a tie still goes to tie-breaks).
    final BracketMatchRuleResult? rule = bracketMatchRuleResult(
      side1,
      side2,
      roundIndex: roundIndex,
      currentUid: currentUid,
      current: current,
    );
    if (rule != null) {
      side1['score'] = rule.scoreA;
      side2['score'] = rule.scoreB;
    }

    // This round's format: stations may change between rounds.
    final List<int> roundPutts = inRound(
      roundIndex,
      () => requiredPuttsPerStation,
    );
    final List<int> roundWeights = inRound(roundIndex, () => stationWeights);
    int roundPoints(List<int> hits, [List<int>? masks]) =>
        _pointsInRound(roundIndex, hits, masks);
    int roundTieBreak(List<int> hits) => _tieBreakInRound(roundIndex, hits);

    bool tieBreakDecided() {
      return _bracketScoreService.tieBreakDecided(
        side1: side1,
        side2: side2,
        requiredPuttsPerStation: roundPutts,
        stationWeights: roundWeights,
        weightedStationsScore: roundPoints,
        tieBreakStationsScore: roundTieBreak,
      );
    }

    final int scoreA = int.tryParse('${side1['score'] ?? 0}') ?? 0;
    final int scoreB = int.tryParse('${side2['score'] ?? 0}') ?? 0;
    final String uid1 = side1['uid']?.toString() ?? '';
    final String uid2 = side2['uid']?.toString() ?? '';
    final bool regCompleteA = _bracketScoreService.regulationComplete(
      side: side1,
      requiredPuttsPerStation: roundPutts,
    );
    final bool regCompleteB = _bracketScoreService.regulationComplete(
      side: side2,
      requiredPuttsPerStation: roundPutts,
    );
    final bool bye = uid1 == 'BYE' || uid2 == 'BYE';
    final bool bothSidesComplete = rule != null
        ? (bye || rule.finished)
        : regCompleteA &&
              regCompleteB &&
              ((uid1 == 'BYE' || uid2 == 'BYE')
                  ? true
                  : (_bracketScoreService.regulationScoreOf(
                              side: side1,
                              weightedStationsScore: roundPoints,
                            ) !=
                            _bracketScoreService.regulationScoreOf(
                              side: side2,
                              weightedStationsScore: roundPoints,
                            ) ||
                        tieBreakDecided()));
    final bool isStarted =
        _bracketScoreService.sideHasAnyProgress(side1) ||
        _bracketScoreService.sideHasAnyProgress(side2);
    final bool isTie =
        uid1 != 'BYE' && uid2 != 'BYE' && bothSidesComplete && scoreA == scoreB;
    final bool isFinished = bothSidesComplete && !isTie;

    String winnerId = '';
    if (isFinished) {
      if (uid1 == 'BYE' && uid2.isNotEmpty && uid2 != 'BYE') {
        winnerId = uid2;
      } else if (uid2 == 'BYE' && uid1.isNotEmpty && uid1 != 'BYE') {
        winnerId = uid1;
      } else if (scoreA > scoreB) {
        winnerId = uid1;
      } else if (scoreB > scoreA) {
        winnerId = uid2;
      }
    }
    return (
      scoreA: scoreA,
      scoreB: scoreB,
      started: isStarted,
      winnerId: winnerId,
    );
  }

  // --- Cornhole-specific helpers ---

  /// Persist pairing mode choice (Swiss/Round Robin/Floating teams) to the DB.
  Future<void> setPairingMode(PairingMode mode) async {
    pairingMode = mode;
    final String v = switch (mode) {
      PairingMode.roundRobin => 'round_robin',
      PairingMode.float => 'float',
      PairingMode.swiss => 'swiss',
    };
    await eventRef!.update({'pairingMode': v});
    _log('notify after setPairingMode -> $v');
    notifyListeners();
  }

  CornholeMatch? getActiveMatchForPlayer(String uid, int roundNumber) {
    final service = _cornholeService;
    if (service == null) return null;
    return service.activeMatchForPlayer(
      matchesPerRound: matchesPerRound,
      uid: uid,
      roundNumber: roundNumber,
    );
  }

  /// True if [playerUid] has a BYE in round [roundIndex] (0-based).
  bool playerHasWalkoverInRound(int roundIndex, String playerUid) {
    final service = _cornholeService;
    if (service == null) return false;
    return service.hasWalkover(
      matchesPerRound: matchesPerRound,
      roundIndex: roundIndex,
      playerUid: playerUid,
    );
  }

  /// Convenience check for the signed-in user's BYE in [roundIndex].
  bool currentUserHasWalkoverInRound(int roundIndex) {
    final String? me = uid;
    if (me == null) return false;
    final service = _cornholeService;
    if (service == null) return false;
    return service.hasWalkover(
      matchesPerRound: matchesPerRound,
      roundIndex: roundIndex,
      playerUid: me,
    );
  }

  /// True once the current user's match in [roundIndex] is confirmed.
  bool currentUserBracketMatchFinished(int roundIndex) {
    if (eventType != EventType.bracket) return false;
    final String? me = uid;
    if (me == null || me.isEmpty) return false;
    final List<CornholeMatch> list =
        matchesPerRound[roundIndex] ?? const <CornholeMatch>[];
    return _bracketStateService.currentUserMatchFinished(
      roundMatches: list,
      uid: me,
      pairId: pairIdForUid(me),
    );
  }

  bool currentUserEliminatedFromBracket() {
    if (eventType != EventType.bracket) return false;
    final String? me = uid;
    if (me == null || me.isEmpty) return false;
    return _bracketStateService.currentUserEliminated(
      matchesPerRound: matchesPerRound,
      currentRound: currentRound,
      eventFinished: finished,
      eventOngoing: ongoing,
      uid: me,
      pairId: pairIdForUid(me),
    );
  }

  void applyLocalBracketRoundDraft({
    required String uid,
    required int roundIndex,
    required Round round,
    required int totalHits,
    required int totalPutts,
  }) {
    if (eventType != EventType.bracket || eventFormat == EventFormat.cornhole) {
      return;
    }

    void applyToList(List<LeaguePlayer> list) {
      for (final LeaguePlayer player in list) {
        if (player.uid != uid) continue;
        final List<Round>? roundsList = player.rounds;
        if (roundsList == null ||
            roundIndex < 0 ||
            roundIndex >= roundsList.length) {
          return;
        }
        final Round target = roundsList[roundIndex];
        target.hitsPerDst = List<int>.from(
          (round.hitsPerDst ?? const <int>[]).cast<int>(),
        );
        target.puttsPerDst = List<int>.from(
          (round.puttsPerDst ?? const <int>[]).cast<int>(),
        );
        target.hitsPerSequence = List<int>.from(
          (round.hitsPerSequence ?? const <int>[]).cast<int>(),
        );
        target.puttsPerSequence = List<int>.from(
          (round.puttsPerSequence ?? const <int>[]).cast<int>(),
        );
        target.tieBreakHitsPerSequence = List<int>.from(
          (round.tieBreakHitsPerSequence ?? const <int>[]).cast<int>(),
        );
        target.tieBreakPuttsPerSequence = List<int>.from(
          (round.tieBreakPuttsPerSequence ?? const <int>[]).cast<int>(),
        );
        if (round.madePerSequence != null) {
          target.madePerSequence = List<int>.from(round.madePerSequence!);
        }
        target.hits = totalHits;
        target.putts = totalPutts;
        target.score = totalHits;
      }
    }

    applyToList(players);
    applyToList(checkedInPlayers);

    final LeaguePlayer? player = () {
      for (final p in players) {
        if (p.uid == uid) return p;
      }
      return null;
    }();
    final String? pairId = player?.pairId;
    final bool doublesSide = isDoubles;

    final List<CornholeMatch>? list = matchesPerRound[roundIndex];
    if (list != null) {
      for (final CornholeMatch match in list) {
        final bool isPlayer1 = _bracketScoreService.sideHasUid(
          side: match.player1,
          uid: uid,
          pairId: pairId,
        );
        final bool isPlayer2 =
            !isPlayer1 &&
            _bracketScoreService.sideHasUid(
              side: match.player2,
              uid: uid,
              pairId: pairId,
            );
        if (!isPlayer1 && !isPlayer2) continue;

        final Map<String, dynamic> target = isPlayer1
            ? match.player1
            : match.player2;
        final List<int> memberSeq = List<int>.from(
          (round.hitsPerSequence ?? const <int>[]).cast<int>(),
        );
        final List<int> memberPutts = List<int>.from(
          (round.puttsPerSequence ?? const <int>[]).cast<int>(),
        );
        final List<int> memberTieBreakSeq = List<int>.from(
          (round.tieBreakHitsPerSequence ?? const <int>[]).cast<int>(),
        );
        final List<int> memberTieBreakPutts = List<int>.from(
          (round.tieBreakPuttsPerSequence ?? const <int>[]).cast<int>(),
        );

        List<Map<String, dynamic>> members =
            ((target['members'] as List?) ?? const <dynamic>[])
                .whereType<Map>()
                .map((m) => Map<String, dynamic>.from(m))
                .toList();

        members = _bracketScoreService.upsertMemberScore(
          members: members,
          doublesSide: doublesSide,
          sideUid: uid,
          uid: uid,
          displayName:
              player?.displayName ?? target['displayName']?.toString() ?? uid,
          seq: memberSeq,
          puttsSeq: memberPutts,
          tieBreakSeq: memberTieBreakSeq,
          tieBreakPutts: memberTieBreakPutts,
          score: totalHits,
          madeMasks: round.madePerSequence,
        );

        final List<int> sideSeq = doublesSide
            ? _bracketScoreService.sumMemberLists(members, 'sequences')
            : memberSeq;
        final List<int> sidePutts = doublesSide
            ? _bracketScoreService.sumMemberLists(members, 'puttsPerSequence')
            : memberPutts;
        final List<int> sideTieBreakSeq = doublesSide
            ? _bracketScoreService.sumMemberLists(members, 'tieBreakSequences')
            : memberTieBreakSeq;
        final List<int> sideTieBreakPutts = doublesSide
            ? _bracketScoreService.sumMemberLists(
                members,
                'tieBreakPuttsPerSequence',
              )
            : memberTieBreakPutts;
        final int sideScore =
            _sideRegulationPoints(
              doublesSide: doublesSide,
              members: members,
              sideSeq: sideSeq,
              singlesMasks: round.madePerSequence,
            ) +
            tieBreakStationsScore(sideTieBreakSeq);

        target['sequences'] = sideSeq;
        target['puttsPerSequence'] = sidePutts;
        target['tieBreakSequences'] = sideTieBreakSeq;
        target['tieBreakPuttsPerSequence'] = sideTieBreakPutts;
        if (!doublesSide && round.madePerSequence != null) {
          target['madePerSequence'] = round.madePerSequence;
        }
        target['score'] = sideScore;
        target['winner'] = false;
        target['members'] = members;

        final int score1 = int.tryParse('${match.player1['score'] ?? 0}') ?? 0;
        final int score2 = int.tryParse('${match.player2['score'] ?? 0}') ?? 0;
        match.started =
            score1 > 0 ||
            score2 > 0 ||
            ((match.player1['puttsPerSequence'] as List?)?.isNotEmpty ??
                false) ||
            ((match.player2['puttsPerSequence'] as List?)?.isNotEmpty ??
                false) ||
            ((match.player1['tieBreakPuttsPerSequence'] as List?)?.isNotEmpty ??
                false) ||
            ((match.player2['tieBreakPuttsPerSequence'] as List?)?.isNotEmpty ??
                false);
        break;
      }
    }
    notifyListeners();
  }

  Future<void> _clearRoundOnServer(int roundNumber) async {
    final service = _cornholeService;
    if (service == null) return;
    final List<LeaguePlayer> allValidPlayers = players
        .where((p) {
          final String? id = p.uid?.trim();
          return id != null &&
              id.isNotEmpty &&
              id.toLowerCase() != 'null' &&
              id.toLowerCase() != 'undefined';
        })
        .toList(growable: false);
    await service.clearRoundOnServer(
      roundNumber: roundNumber,
      checkedInPlayers: allValidPlayers,
    );
  }

  /// Pulls latest roster/pairs/matches directly from the server before
  /// generating Cornhole matches so setup always uses current check-in/team state.
  Future<void> _refreshPairingStateFromServer() async {
    if (eventRef == null) return;
    final DatabaseEvent event = await eventRef!.once();
    final Object? raw = event.snapshot.value;
    if (raw is! Map) return;

    final Map<String, dynamic> eventData = Map<String, dynamic>.from(raw);
    final PairingStateSnapshot snapshot = _cornholeMatchSetupService
        .parsePairingStateFromEventData(
          eventData: eventData,
          currentCheckIn: checkIn,
          cornholeService: _cornholeService,
        );

    checkIn = snapshot.checkIn;
    pairNames = snapshot.pairNames;
    pairDivisions = snapshot.pairDivisions;
    players
      ..clear()
      ..addAll(snapshot.players);
    checkedInPlayers = snapshot.checkedInPlayers;
    _rebuildGroupsIndexFromPlayers();
    matchesPerRound = snapshot.matchesPerRound;
  }

  bool _isValidPairId(String? pairId) {
    return _cornholeMatchSetupService.isValidPairId(pairId);
  }

  Future<void> generateMatchesForRound(
    int roundNumber, {
    bool allowRematches = false,
  }) async {
    if (eventFormat != EventFormat.cornhole) {
      return; // only Cornhole uses match generation here
    }
    await _rosterMutationFence;
    await _refreshPairingStateFromServer();
    final List<LeaguePlayer> activeRoster = _cornholeMatchSetupService
        .activeRosterForMatchSetup(players);
    checkedInPlayers = activeRoster;
    final bool isDoublesCornhole =
        isDoubles && eventFormat == EventFormat.cornhole;
    _log(
      'generateMatchesForRound($roundNumber) start - mode=$pairingMode, active=${activeRoster.length}',
    );
    await _clearRoundOnServer(roundNumber);

    if (isFloatingTeams) {
      await _generateFloatingTeamsRound(roundNumber, activeRoster);
      return;
    }

    Map<String, List<LeaguePlayer>>? teamMembers;
    List<LeaguePlayer> pairingRoster = activeRoster;

    if (isDoublesCornhole) {
      final doublesData = _cornholeMatchSetupService.buildDoublesPairingRoster(
        players: players,
        teamLabelForMembers: teamLabelForMembers,
      );
      teamMembers = doublesData.teamMembers;
      pairingRoster = doublesData.teamRoster;
    }

    final result = await _cornholePairingOrchestratorService.generateForRound(
      eventRef: eventRef!,
      roundNumber: roundNumber,
      useRoundRobin: pairingMode == PairingMode.roundRobin,
      useSwiss: pairingMode == PairingMode.swiss,
      activeRoster: pairingRoster,
      matchesPerRound: matchesPerRound,
      rrEpochStartRound: rrEpochStartRound,
      rrEpochSize: rrEpochSize,
      rrSeatOrder: rrSeatOrder,
      teamMembers: teamMembers,
      allowRematches: allowRematches,
    );
    rrEpochStartRound = result.rrEpochStartRound;
    rrEpochSize = result.rrEpochSize;
    rrSeatOrder = result.rrSeatOrder;

    if (result.generatedRoundRobin) {
      _log('generateRRMatchesForRound($roundNumber) RR done (service)');
      return;
    }

    if (pairingMode == PairingMode.swiss) {
      if (result.swissNoMoreRounds) {
        swissNoMoreRounds = true;
        changeEventFinishedState(EventState.finished);
        notifyListeners();
        return;
      }
      swissNoMoreRounds = false;
      if (result.generatedSwiss) {
        _log('generateSwissMatchesForRound($roundNumber) Swiss done (service)');
      }
      _scheduleSwissFeasibilityRecheck(force: true);
      return;
    }
  }

  /// Draws this round's teams and its matches in one step.
  ///
  /// Floating teams have no setup step of their own, so creating the round is
  /// what forms the teams. Clearing the round first is what releases a redrawn
  /// round's partnerships back into the pool: the history is read off the
  /// matches that remain.
  Future<void> _generateFloatingTeamsRound(
    int roundNumber,
    List<LeaguePlayer> activeRoster,
  ) async {
    if (pairingMode != PairingMode.float) {
      await setPairingMode(PairingMode.float);
    }

    final FloatingTeamsService service = FloatingTeamsService(
      eventRef: eventRef!,
      players: players,
    );
    final FloatingTeamsDraw draw = await service.generateRound(
      roundNumber: roundNumber,
      availablePlayers: activeRoster,
      matchesPerRound: matchesPerRound,
    );
    _log(
      'generateMatchesForRound($roundNumber) floating teams done - '
      'teams=${draw.teams.length}, cycleReset=${draw.cycleReset}',
    );
    swissNoMoreRounds = false;
    notifyListeners();
  }

  /// The Swiss round that "allow rematches" would create, for the TD to look
  /// at before choosing it. Null outside Swiss cornhole. The planner is
  /// deterministic, so this is the round [generateMatchesForRound] writes
  /// with `allowRematches` while nothing else changes in between.
  SwissRematchPreview? previewSwissRematchRound(int roundNumber) {
    if (eventFormat != EventFormat.cornhole ||
        pairingMode != PairingMode.swiss ||
        eventRef == null) {
      return null;
    }
    List<LeaguePlayer> roster = _cornholeMatchSetupService
        .activeRosterForMatchSetup(players);
    List<LeaguePlayer> allPlayers = players;
    Map<String, List<LeaguePlayer>>? teamMembers;
    if (isDoubles) {
      final doublesData = _cornholeMatchSetupService.buildDoublesPairingRoster(
        players: players,
        teamLabelForMembers: teamLabelForMembers,
      );
      roster = doublesData.teamRoster;
      allPlayers = doublesData.teamRoster;
      teamMembers = doublesData.teamMembers;
    }
    final plan = SwissPairingService(
      eventRef: eventRef!,
      players: allPlayers,
      checkedInPlayers: roster,
      matchesPerRound: matchesPerRound,
      teamMembers: teamMembers,
    ).planRematchRound(roundNumber);
    String nameOf(String uid) {
      for (final p in allPlayers) {
        if (p.uid == uid) return p.displayName ?? uid;
      }
      return uid;
    }

    return SwissRematchPreview(
      matches: [
        for (final p in plan.pairs)
          SwissRematchPreviewMatch(
            nameA: nameOf(p.a),
            nameB: nameOf(p.b),
            lastMetRound: p.lastMetRound,
          ),
      ],
      byeName: plan.byeUid == null ? null : nameOf(plan.byeUid!),
    );
  }

  void _scheduleSwissFeasibilityRecheck({bool force = false}) {
    List<LeaguePlayer> effectivePlayers = players;
    List<LeaguePlayer> effectiveCheckedIn = checkedInPlayers;

    if (eventFormat == EventFormat.cornhole && isDoubles) {
      final doublesData = _cornholeMatchSetupService.buildDoublesPairingRoster(
        players: players,
        teamLabelForMembers: teamLabelForMembers,
      );
      effectivePlayers = doublesData.teamRoster;
      effectiveCheckedIn = doublesData.teamRoster;
    }

    _swissCtrl.scheduleRecheck(
      force: force,
      eventFormat: eventFormat,
      isSwiss: pairingMode == PairingMode.swiss,
      rounds: rounds,
      checkedInPlayers: effectiveCheckedIn,
      eventRef: eventRef!,
      players: effectivePlayers,
      matchesPerRound: matchesPerRound,
      onChange: notifyListeners,
    );
  }

  Future stopListeningToEventChanges() async {
    _log('stopListeningToEventChanges called');
    _listenerRetryTimer?.cancel();
    _listenerRetries = 0;
    try {
      await _eventSubscription?.cancel();
      await _bracketMatchesSubscription?.cancel();
      _bracketMatchesSubscription = null;
      _lastEventMetaSignature = null;
      _log('listener cancelled');
      _timerService.cancelTimers();
      _flexEndTimer?.cancel();
      _flexEndTimer = null;
      _stopAutoCheckIn();
      if (kDebugMode) {
        print('eventSubscription canceled');
      }
    } catch (e) {
      if (kDebugMode) {
        print('An error occured while canceling the eventSubscription: $e');
      }
    }
  }

  @override
  void dispose() {
    _log('dispose called');
    _listenerRetryTimer?.cancel();
    _timerService.cancelTimers();
    _flexEndTimer?.cancel();
    _stopAutoCheckIn();
    _eventSubscription?.cancel();
    _bracketMatchesSubscription?.cancel();
    _lastEventMetaSignature = null;
    _swissCtrl.dispose();
    _log('dispose finished');
    super.dispose();
  }
}
