import 'dart:async';
import 'dart:math' as math;

import 'package:dgputt/components/error_snackbar.dart';
import 'package:dgputt/components/games/cornhole/bouncy_score.dart';
import 'package:dgputt/components/games/cornhole/side_progress_frame.dart';
import 'package:dgputt/components/games/score_buttons.dart';
import 'package:dgputt/models/cornhole_models.dart';
import 'package:dgputt/models/league_models.dart';
import 'package:dgputt/models/match_rating_audit.dart';
import 'package:dgputt/models/round.dart';
import 'package:dgputt/providers/league_event_provider.dart';
import 'package:dgputt/providers/setting_provider.dart';
import 'package:dgputt/screens/compete/matches/match_format_registry.dart';
import 'package:dgputt/screens/compete/matches/new_match_screen.dart';
import 'package:dgputt/screens/compete/matches/standalone_match_result_flow.dart';
import 'package:dgputt/screens/compete/matches/widgets/compete_match_result_screen.dart';
import 'package:dgputt/services/compete/match_challenge_service.dart';
import 'package:dgputt/services/compete/standalone_match_finalizer.dart';
import 'package:dgputt/services/data/save_round.dart';
import 'package:dgputt/services/compete/compete_match_service.dart';
import 'package:dgputt/services/compete/rating/player_rating_config.dart';
import 'package:dgputt/services/compete/rating/player_rating_engine.dart';
import 'package:dgputt/services/league/bracket_winner_propagation_service.dart';
import 'package:dgputt/services/league/cornhole_match_end_service.dart';
import 'package:dgputt/services/league/cornhole_score_sheet.dart';
import 'package:dgputt/services/league/round_save_result.dart';
import 'package:dgputt/screens/league/views/event/cornhole/components/league_set_card.dart';
import 'package:dgputt/utils/map_utils.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:dgputt/design_system/app_button.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/design_system/horizontal_gap.dart';

class CornholeRegisterScore extends StatefulWidget {
  final CornholeMatch? match;
  final int? roundIndex;
  final bool isAdminOverride;
  final bool standaloneMode;
  final int? standaloneDistanceIndex;
  final int? standalonePointsToWin;
  final DatabaseReference? standaloneMatchRef;
  final String? standaloneChallengeId;
  final bool standaloneHandicap;
  final int? standalonePlayer1DistanceIndex;
  final int? standalonePlayer2DistanceIndex;

  const CornholeRegisterScore({
    super.key,
    this.match,
    this.roundIndex,
    this.isAdminOverride = false,
    this.standaloneMode = false,
    this.standaloneDistanceIndex,
    this.standalonePointsToWin,
    this.standaloneMatchRef,
    this.standaloneChallengeId,
    this.standaloneHandicap = false,
    this.standalonePlayer1DistanceIndex,
    this.standalonePlayer2DistanceIndex,
  });

  @override
  State<CornholeRegisterScore> createState() => _CornholeRegisterScoreState();
}

/// What [_CornholeRegisterScoreState._checkMatchOver] returns for a draw.
const String _drawKey = 'draw';

class _CornholeSetState {
  _CornholeSetState({
    required this.starterKey,
    this.player1Hits,
    this.player2Hits,
  });

  String starterKey;
  int? player1Hits;
  int? player2Hits;

  bool get isEmpty => player1Hits == null && player2Hits == null;

  bool get isComplete => player1Hits != null && player2Hits != null;

  String? winnerKey(int Function(int) pointsFn) {
    if (!isComplete) return null;
    final p1Points = pointsFn(player1Hits!);
    final p2Points = pointsFn(player2Hits!);
    if (p1Points == p2Points) return null;
    return p1Points > p2Points ? 'player1' : 'player2';
  }
}

class _RatingPreviewRow extends StatelessWidget {
  const _RatingPreviewRow({required this.player});

  final CompeteMatchPlayerResult player;

  @override
  Widget build(BuildContext context) {
    final CompeteMatchPlayerRatingChange? change = player.ratingChange;
    final int delta = change?.delta ?? 0;
    final String deltaLabel = delta > 0 ? '+$delta' : '$delta';
    final Color deltaColor = delta >= 0
        ? context.appColors.success
        : context.appColors.error;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          Expanded(
            child: AppText.bodySmall(
              player.displayName,
              fontWeight: FontWeight.bold,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          const HorizontalGap.tiny(),
          if (change == null)
            Flexible(
              child: AppText.label(
                'Rating unavailable',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            )
          else ...[
            AppText.label('${change.oldRating} -> ${change.newRating}'),
            const HorizontalGap.tiny(),
            AppText.bodySmall(deltaLabel, color: deltaColor),
          ],
        ],
      ),
    );
  }
}

class _CornholeRegisterScoreState extends State<CornholeRegisterScore> {
  List<String?> dst = [];
  CornholeMatch? activeMatch;
  final List<_CornholeSetState> _sets = [];

  /// The sets as the database last had them. What differs on screen was
  /// changed on this phone.
  CornholeScoreSheet _storedSheet = const CornholeScoreSheet(
    <int?>[],
    <int?>[],
  );
  bool isLoading = false;
  bool matchFinished = false;
  bool get _isAdmin => widget.isAdminOverride || _ep.adminRegisterScoreView;
  int player1Score = 0;
  int player2Score = 0;
  String uid = FirebaseAuth.instance.currentUser!.uid;
  String playerName = '';
  String opponentName = '';
  String player1Name = '';
  String player2Name = '';
  String playerKey = '';
  String opponentKey = '';
  int maxPoints = 11;
  int selectedSequenceIndex = 0;
  String selectedPlayerKey = '';
  int gameInit = 1;
  String winnerKey = '';
  int? _updatingSetIndex;
  String? _updatingPlayerKey;
  bool _isMatchDataInitialized = false;
  // Handicap: per-player distances read from Firebase ground truth.
  // Initialised from widget params; overwritten whenever the live snapshot arrives.
  bool _isHandicapFromData = false;
  int? _p1DistanceIdx;
  int? _p2DistanceIdx;
  int _currentSetPage = 0;
  double? _setCardHeight; // measured total height (card + margins)
  String _defaultStarter = 'player1';
  int? _pendingDeleteIndex; // used to animate a delete before removing
  StreamSubscription<DatabaseEvent>? _matchSubscription;
  int? _matchRoundIndex;
  String? _subscribedMatchDbKey;
  String? _loadedMatchId;
  String? _activeMatchDbKey;
  int? _activeMatchDbKeyRound;
  String? _activeMatchDbKeyId;
  String? _activeMatchDbKeyShortId;
  bool _skipAutoAdvanceOnce = false;

  /// Finish was pressed here. Stays set: a save that timed out may still land,
  /// and this phone then has statistics left to save.
  bool _finishPressed = false;

  /// Another phone saved the match while it was open here, so there is nothing
  /// left to do but leave.
  bool _confirmedElsewhere = false;
  final StandaloneMatchResultFlowController _standaloneResultFlow =
      StandaloneMatchResultFlowController();
  bool _isHandlingStandaloneFinish = false;
  Future<CompeteMatchResultData>? _leagueRatingPreviewFuture;
  String? _leagueRatingPreviewKey;
  List<Map<String, dynamic>> _team1Members = const [];
  List<Map<String, dynamic>> _team2Members = const [];
  int _teamMemberCount = 1;
  int _startingMemberOffset = 0;
  bool _teamAssignmentBlocked = false;
  static const bool _bracketPropDebug = false;

  int get _finishedGameInit => 2;

  /// How long a save waits for the database before the player is told. It may
  /// still land later, which is safe: it works on the match as stored then.
  static const Duration _saveTimeout = Duration(seconds: 15);

  void _updateStandaloneResultFlowState(VoidCallback fn) {
    if (!mounted) return;
    setState(fn);
  }

  void _bp(String message) {
    if (!_bracketPropDebug || !kDebugMode) return;
    // ignore: avoid_print
    print('[BracketProp] $message');
  }

  /// A standalone match is not part of any event, but this screen still reads
  /// the shared event provider, which keeps the last event's state after it
  /// is left. Doubles and the roster belong to the event only.
  bool get _isDoubles => !widget.standaloneMode && _ep.isDoubles;
  List<LeaguePlayer> get _eventPlayers =>
      widget.standaloneMode ? const <LeaguePlayer>[] : _ep.players;

  bool get _isDoublesMatch => _isDoubles && _teamMemberCount > 1;
  bool get _isSoloVsTeamMatch =>
      _isDoubles &&
      _team1Members.isNotEmpty &&
      _team2Members.isNotEmpty &&
      (_team1Members.length <= 1 || _team2Members.length <= 1);

  int _memberIndexForSet(int setIndex, {int? memberCount}) {
    final int count = math.max(1, memberCount ?? _teamMemberCount);
    if (count <= 1) return 0;
    return (setIndex + _startingMemberOffset) % count;
  }

  Map<String, LeaguePlayer> get _uidToPlayerMap => {
    for (final p in _eventPlayers)
      if (p.uid != null) p.uid!: p,
  };

  BracketWinnerPropagationService? get _bracketPropService {
    final ref = _ep.eventRef;
    if (ref == null) return null;
    return BracketWinnerPropagationService(
      eventRef: ref,
      logger: (msg) => _bp(msg),
    );
  }

  // Cached provider reference (we still use Consumer to rebuild UI on changes)
  late LeagueEventProvider _ep;

  DatabaseReference? get _standaloneMatchRef => widget.standaloneMatchRef;

  StandaloneMatchFinalizer? get _standaloneFinalizer {
    final DatabaseReference? matchRef = _standaloneMatchRef;
    if (matchRef == null) {
      return null;
    }
    return StandaloneMatchFinalizer(
      db: FirebaseDatabase.instance.ref(),
      matchRef: matchRef,
      delegate: StandaloneMatchFinalizationDelegate(
        persistCurrentState: _updateMatchInFirebase,
        buildRoundSaveUpdates: _buildStandaloneCornholeRoundSaveUpdates,
        buildRatingRequest: _buildStandaloneCornholeRatingRequest,
        buildIndexData: _buildStandaloneCornholeIndexData,
        buildCompletionUpdates: _buildStandaloneCornholeCompletionUpdates,
        hasDefinedTerminalOutcome: _standaloneHasDefinedTerminalOutcome,
        roundsSavedForAllPlayers: _standaloneSavedRoundsForAllPlayers,
        resolveChallengeId: _resolveStandaloneChallengeId,
      ),
    );
  }

  bool _ensureTeamAssignedOrExit() {
    final bool requiresTeam = _isDoubles && !_isAdmin;
    if (!requiresTeam) return true;
    final bool assigned = _ep.pairIdForUid(uid) != null;
    if (assigned) return true;
    if (_teamAssignmentBlocked) return false;
    _teamAssignmentBlocked = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('You need a team assignment before entering score.'),
        ),
      );
      Navigator.of(context).maybePop();
    });
    return false;
  }

  final PageController _setsController = PageController(viewportFraction: 0.78);
  final GlobalKey _setProbeKey = GlobalKey(); // to measure an offstage card

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Seed handicap state from widget params (may be overwritten by Firebase snapshot).
    if (!_isMatchDataInitialized) {
      _isHandicapFromData = widget.standaloneHandicap;
      _p1DistanceIdx = widget.standalonePlayer1DistanceIndex;
      _p2DistanceIdx = widget.standalonePlayer2DistanceIndex;
    }
    SettingsProvider settings = Provider.of<SettingsProvider>(
      context,
      listen: false,
    );
    dst = settings.dst;

    _ep = Provider.of<LeagueEventProvider>(context);
    if (!_ensureTeamAssignedOrExit()) {
      return;
    }
    final int roundIndex = _matchRoundIndex ?? _resolveRoundIndex();
    final CornholeMatch? resolvedMatch =
        widget.match ?? _ep.getActiveMatchForPlayer(uid, roundIndex + 1);

    if (resolvedMatch != null) {
      final bool matchChanged = resolvedMatch.id != _loadedMatchId;
      activeMatch = resolvedMatch;
      if (!_isMatchDataInitialized || matchChanged) {
        _initializeMatchData();
        _loadedMatchId = resolvedMatch.id;
        _activeMatchDbKey = null;
        _activeMatchDbKeyRound = null;
        _activeMatchDbKeyId = null;
        _activeMatchDbKeyShortId = null;
      }
      unawaited(_subscribeToMatchUpdates(roundIndex));
    }
    _measureSetCardHeight();
  }

  void _initializeMatchData({
    bool preserveSelection = false,
    bool skipAutoAdvance = false,
  }) {
    final CornholeMatch? match = activeMatch;
    if (match == null) return;

    final int prevSelectedIndex = selectedSequenceIndex;
    final String prevSelectedPlayer = selectedPlayerKey;
    bool autoAdvanceAfterUpdate = false;

    final bool finishedFlag = match.finished ?? false;
    final bool editingScore = match.editingScore == true;
    final bool localFinished = finishedFlag && !editingScore && !_isAdmin;
    setState(() {
      _assignPlayerIdentities(match);
      _storedSheet = _sheetOf(match.player1, match.player2);
      _sets
        ..clear()
        ..addAll(
          _buildSets(_storedSheet, addNext: !localFinished && !editingScore),
        );

      player1Score = _parseScore(match.player1['score']);
      player2Score = _parseScore(match.player2['score']);
      final String? winner = editingScore ? null : _checkMatchOver();
      matchFinished = localFinished || winner != null || _confirmedElsewhere;
      gameInit = matchFinished ? _finishedGameInit : 1;
      winnerKey = winner ?? '';

      if (matchFinished) {
        while (_sets.length > 1 && _sets.last.isEmpty) {
          _sets.removeLast();
        }
      }

      _refreshStarters();

      if (matchFinished) {
        selectedSequenceIndex = _sets.isEmpty ? 0 : _sets.length - 1;
        selectedPlayerKey = '';
      } else if (editingScore) {
        selectedSequenceIndex = _lastCompletedSetIndex().clamp(
          0,
          _sets.length - 1,
        );
        _setActivePlayerForIndex(selectedSequenceIndex);
      } else if (preserveSelection &&
          prevSelectedIndex >= 0 &&
          prevSelectedIndex < _sets.length) {
        selectedSequenceIndex = prevSelectedIndex;
        selectedPlayerKey = prevSelectedPlayer;
        if (!_canEditSelectedPlayerForSet(
          index: selectedSequenceIndex,
          playerKey: selectedPlayerKey,
        )) {
          _setActivePlayerForIndex(selectedSequenceIndex);
        }
        final _CornholeSetState selectedSet = _sets[selectedSequenceIndex];
        if (selectedSet.isComplete && !matchFinished) {
          final int beforeAdvanceIndex = selectedSequenceIndex;
          _selectNextEditableSpot();
          if (selectedSequenceIndex != beforeAdvanceIndex) {
            autoAdvanceAfterUpdate = true;
          }
        }
      } else {
        _selectNextEditableSpot();
      }

      _isMatchDataInitialized = true;
    });

    _queueStandaloneResultPreviewIfNeeded();

    if (!preserveSelection) {
      _jumpToSelectedSet();
    } else if (autoAdvanceAfterUpdate) {
      if (skipAutoAdvance) {
        return;
      }
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _moveToSetPage(
          selectedSequenceIndex,
          duration: const Duration(milliseconds: 350),
        );
      });
    }
  }

  void _assignPlayerIdentities(CornholeMatch match) {
    final String player1Uid = match.player1['uid']?.toString() ?? '';
    final String player2Uid = match.player2['uid']?.toString() ?? '';

    final String raw1 = match.player1['displayName'] ?? '';
    final String raw2 = match.player2['displayName'] ?? '';
    player1Name = _displayNameForUid(player1Uid, raw1);
    player2Name = _displayNameForUid(player2Uid, raw2);
    if (_isDoubles) {
      match.player1['displayName'] = player1Name;
      match.player2['displayName'] = player2Name;
    }

    _team1Members = _normalizeMembers(match.player1);
    _team2Members = _normalizeMembers(match.player2);
    final int maxTeamSize = _team1Members.isEmpty || _team2Members.isEmpty
        ? 1
        : math.max(_team1Members.length, _team2Members.length);
    _teamMemberCount = math.max(1, maxTeamSize);
    _startingMemberOffset = _computeStartingMemberOffset(match);

    if (player1Uid == uid || _teamHasMember(match.player1, uid)) {
      playerName = player1Name;
      opponentName = player2Name;
      playerKey = 'player1';
      opponentKey = 'player2';
    } else if (player2Uid == uid || _teamHasMember(match.player2, uid)) {
      playerName = player2Name;
      opponentName = player1Name;
      playerKey = 'player2';
      opponentKey = 'player1';
    } else {
      playerName = player1Name;
      opponentName = player2Name;
      playerKey = 'player1';
      opponentKey = 'player2';
    }
  }

  String _displayNameForUid(String uid, String fallback) {
    if (!_isDoubles || uid.isEmpty || uid == 'BYE') return fallback;
    final match = _eventPlayers.where((p) => p.uid == uid);
    if (match.isEmpty) return fallback;
    return _ep.pairLabelForPlayer(match.first);
  }

  List<Map<String, dynamic>> _normalizeMembers(Map<String, dynamic> team) {
    final raw = team['members'];
    if (raw is! List) return const [];
    return raw
        .whereType<Map>()
        .map((m) => Map<String, dynamic>.from(m))
        .toList();
  }

  bool _teamHasMember(Map<String, dynamic> team, String uid) {
    final members = _normalizeMembers(team);
    for (final m in members) {
      if (m['uid']?.toString() == uid) return true;
    }
    return false;
  }

  String _memberDisplayName(Map<String, dynamic> member) {
    final String? uid = member['uid']?.toString();
    final String? raw = member['displayName']?.toString();
    if (uid == null) return raw ?? '';
    if (raw != null && raw.isNotEmpty) return raw;
    final match = _eventPlayers.where((p) => p.uid == uid);
    if (match.isEmpty) return uid;
    return match.first.displayName ?? uid;
  }

  int _stableSeedHash(String seed) {
    int hash = 0;
    for (final code in seed.codeUnits) {
      hash = (hash * 31 + code) & 0x7fffffff;
    }
    return hash;
  }

  int _computeStartingMemberOffset(CornholeMatch match) {
    if (!_isDoubles || _teamMemberCount <= 1) return 0;
    final int count = math.max(1, _teamMemberCount);

    final int? storedOffset = match.startingMemberOffset;
    if (storedOffset != null) {
      return storedOffset % count;
    }

    final String seed = [
      match.id ?? '',
      match.player1['uid']?.toString() ?? '',
      match.player2['uid']?.toString() ?? '',
    ].join('|');
    return _stableSeedHash(seed) % count;
  }

  /// The sets in a match's two sides.
  CornholeScoreSheet _sheetOf(
    Map<String, dynamic> player1,
    Map<String, dynamic> player2,
  ) => CornholeScoreSheet.fromMatch(
    player1: player1,
    player2: player2,
    doubles: _isDoubles,
    startingOffset: _startingMemberOffset,
  );

  CornholeScoreSheet get _sheetOnScreen => CornholeScoreSheet(
    <int?>[for (final set in _sets) set.player1Hits],
    <int?>[for (final set in _sets) set.player2Hits],
  );

  /// [_refreshStarters] then works out who starts each set.
  List<_CornholeSetState> _buildSets(
    CornholeScoreSheet sheet, {
    required bool addNext,
  }) {
    _defaultStarter =
        activeMatch?.starterUid != null &&
            activeMatch!.starterUid == activeMatch!.player2['uid']?.toString()
        ? 'player2'
        : 'player1';
    final List<_CornholeSetState> sets = <_CornholeSetState>[
      for (int i = 0; i < sheet.length; i++)
        _CornholeSetState(
          starterKey: _defaultStarter,
          player1Hits: sheet.hits('player1', i),
          player2Hits: sheet.hits('player2', i),
        ),
    ];
    if (sets.isEmpty || (addNext && sets.last.isComplete)) {
      sets.add(_CornholeSetState(starterKey: _defaultStarter));
    }
    return sets;
  }

  int _parseScore(dynamic raw) {
    if (raw is num) return raw.toInt();
    if (raw is String) return int.tryParse(raw) ?? 0;
    return 0;
  }

  void _jumpToSelectedSet({bool animated = false}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final target = selectedSequenceIndex.clamp(0, _sets.length - 1);
      _moveToSetPage(target, animated: animated);
    });
  }

  void _moveToSetPage(
    int target, {
    bool animated = true,
    Duration duration = const Duration(milliseconds: 300),
  }) {
    if (!_setsController.hasClients) return;
    if (_sets.isEmpty) return;

    final int maxIndex = _sets.length - 1;
    final int clampedTarget = target.clamp(0, maxIndex);
    final double currentPage =
        _setsController.page ?? _currentSetPage.toDouble();
    final double distance = (currentPage - clampedTarget).abs();

    if (!animated || distance > 1.05) {
      _setsController.jumpToPage(clampedTarget);
    } else {
      _setsController.animateToPage(
        clampedTarget,
        duration: duration,
        curve: Curves.easeOut,
      );
    }
  }

  int _resolveRoundIndex() {
    final int? provided = widget.roundIndex;
    if (provided != null && provided >= 0) return provided;
    final int inferred = _ep.currentRound - 1;
    return inferred >= 0 ? inferred : 0;
  }

  int _currentMatchRoundIndex() {
    final int? stored = _matchRoundIndex;
    if (stored != null && stored >= 0) return stored;
    return _resolveRoundIndex();
  }

  void _queueStandaloneResultPreviewIfNeeded() {
    _standaloneResultFlow.queuePreviewIfNeeded(
      state: this,
      canOpenPreview:
          widget.standaloneMode &&
          matchFinished &&
          !(activeMatch?.finished ?? false),
      isFinishing: _isHandlingStandaloneFinish,
      openPreview: _openStandaloneResultPreview,
    );
  }

  Future<void> _subscribeToMatchUpdates(int roundIndex) async {
    if (widget.standaloneMode && _standaloneMatchRef != null) {
      if (_matchSubscription != null) return;
      _matchSubscription = _standaloneMatchRef!.onValue.listen((event) {
        final data = event.snapshot.value;
        if (data == null || data is! Map) {
          if (mounted) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (!mounted) return;
              Navigator.of(context).maybePop();
            });
          }
          return;
        }
        final Map<dynamic, dynamic> map = Map<dynamic, dynamic>.from(data);
        if ((map['status'] ?? '').toString() == 'cancelled') {
          if (mounted) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (!mounted) return;
              Navigator.of(context).maybePop();
            });
          }
          return;
        }
        map['id'] ??= activeMatch?.id;
        map['shortId'] ??= activeMatch?.shortId;
        final CornholeMatch updatedMatch = CornholeMatch.fromJson(map);
        final bool finished = updatedMatch.finished ?? false;
        if (!finished) {
          _standaloneResultFlow.didAutoOpenFinalizedResult = false;
        }
        if (!mounted) return;
        activeMatch = updatedMatch;
        // Pull per-player distances from the live snapshot.
        // For standard matches both values are equal; for handicap they differ.
        _isHandicapFromData = map['handicap'] == true;
        _p1DistanceIdx =
            (map['player1DistanceIndex'] as num?)?.toInt() ?? _p1DistanceIdx;
        _p2DistanceIdx =
            (map['player2DistanceIndex'] as num?)?.toInt() ?? _p2DistanceIdx;
        final bool skipAutoAdvance = _skipAutoAdvanceOnce;
        _skipAutoAdvanceOnce = false;
        _initializeMatchData(
          preserveSelection: true,
          skipAutoAdvance: skipAutoAdvance,
        );
        if (finished &&
            mounted &&
            !_standaloneResultFlow.didAutoOpenFinalizedResult &&
            !_isHandlingStandaloneFinish) {
          _standaloneResultFlow.didAutoOpenFinalizedResult = true;
          final CompeteMatchResultData fallbackResult =
              CompeteMatchResultData.fromMatchMap(raw: map);
          WidgetsBinding.instance.addPostFrameCallback((_) async {
            if (!mounted) return;
            await _openStandaloneFinalizedResult(
              fallbackResult: fallbackResult,
            );
          });
          return;
        }
        final bool hasTerminalOutcome = _standaloneHasDefinedTerminalOutcome(
          raw: map,
        );
        _standaloneResultFlow.resetForNonTerminalOutcome(
          state: this,
          hasTerminalOutcome: hasTerminalOutcome,
        );
      });
      return;
    }

    final DatabaseReference? ref = _ep.eventRef;
    final String? matchId = activeMatch?.id;
    if (ref == null || matchId == null) return;

    final String matchKey = await _effectiveMatchDbKey(roundIndex);
    if (matchKey.isEmpty) return;

    if (_matchRoundIndex == roundIndex &&
        _subscribedMatchDbKey == matchKey &&
        _matchSubscription != null) {
      return;
    }

    await _matchSubscription?.cancel();
    _matchRoundIndex = roundIndex;
    _subscribedMatchDbKey = matchKey;
    _matchSubscription = ref
        .child('matches')
        .child('$roundIndex')
        .child(matchKey)
        .onValue
        .listen((event) {
          final data = event.snapshot.value;
          if (data == null || data is! Map) {
            return;
          }
          final Map<dynamic, dynamic> map = Map<dynamic, dynamic>.from(data);
          map['id'] ??= matchId;
          map['shortId'] ??= activeMatch?.shortId;
          final CornholeMatch updatedMatch = CornholeMatch.fromJson(map);
          if (!mounted) return;
          _confirmedElsewhere =
              updatedMatch.confirmed &&
              (_confirmedElsewhere ||
                  (!_finishPressed && !(activeMatch?.confirmed ?? false)));
          activeMatch = updatedMatch;
          final bool skipAutoAdvance = _skipAutoAdvanceOnce;
          _skipAutoAdvanceOnce = false;
          _initializeMatchData(
            preserveSelection: true,
            skipAutoAdvance: skipAutoAdvance,
          );
        });
  }

  void _selectNextEditableSpot() {
    if (_sets.isEmpty) {
      _sets.add(_CornholeSetState(starterKey: _defaultStarter));
    }

    for (int i = 0; i < _sets.length; i++) {
      final set = _sets[i];
      if (!set.isComplete) {
        selectedSequenceIndex = i;
        _setActivePlayerForIndex(i);
        return;
      }
    }

    final String starter = _starterForSetIndex(_sets.length);
    final newSet = _CornholeSetState(starterKey: starter);
    _sets.add(newSet);
    selectedSequenceIndex = _sets.length - 1;
    _setActivePlayerForIndex(selectedSequenceIndex);
  }

  void _setActivePlayerForIndex(int index) {
    if (matchFinished) {
      selectedPlayerKey = '';
      return;
    }
    if (index < 0 || index >= _sets.length) return;

    final _CornholeSetState set = _sets[index];
    if (set.player1Hits == null && set.player2Hits == null) {
      selectedPlayerKey = set.starterKey;
    } else if (set.player1Hits == null) {
      selectedPlayerKey = 'player1';
    } else if (set.player2Hits == null) {
      selectedPlayerKey = 'player2';
    } else {
      selectedPlayerKey = set.starterKey;
    }
  }

  bool _canEditSelectedPlayerForSet({
    required int index,
    required String playerKey,
  }) {
    if (matchFinished || index < 0 || index >= _sets.length) {
      return false;
    }

    final _CornholeSetState set = _sets[index];
    switch (playerKey) {
      case 'player1':
        return set.player1Hits == null;
      case 'player2':
        return set.player2Hits == null;
      default:
        return false;
    }
  }

  void _ensureTrailingEditableSet(String starterKey) {
    if (_sets.isEmpty) {
      _sets.add(_CornholeSetState(starterKey: starterKey));
      return;
    }

    final bool lastComplete = _sets.last.isComplete;
    if (lastComplete) {
      _sets.add(_CornholeSetState(starterKey: starterKey));
    } else {
      _sets.last.starterKey = starterKey;
    }
  }

  void _onInkwellTap(int index, String key) {
    setState(() {
      selectedSequenceIndex = index;
      selectedPlayerKey = key;
    });
    _moveToSetPage(index);
  }

  void _measureSetCardHeight() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final ctx = _setProbeKey.currentContext;
      if (ctx == null) return;
      final size = ctx.size;
      if (size == null) return;
      // LeagueSetCard has vertical margin 8 + 8; include that so PageView fits exactly.
      final measured = size.height + 16;
      if (_setCardHeight != measured) {
        if (!mounted) return;
        setState(() => _setCardHeight = measured);
      }
    });
  }

  Future<void> _enterScore(int score) async {
    if (isLoading || _confirmedElsewhere) return;

    final String player = selectedPlayerKey;
    final int index = selectedSequenceIndex;

    if (player.isEmpty) {
      return;
    }

    if (index < 0 || index >= _sets.length) {
      return;
    }

    final _CornholeSetState set = _sets[index];
    final int? previousValue = player == 'player1'
        ? set.player1Hits
        : set.player2Hits;

    if (previousValue == score) {
      return;
    }

    setState(() {
      _standaloneResultFlow.suppressAutoPreview = false;
      isLoading = true;
      _updatingSetIndex = index;
      _updatingPlayerKey = player;
    });

    if (player == 'player1') {
      set.player1Hits = score;
    } else {
      set.player2Hits = score;
    }

    _calculateScores();
    _refreshStarters();
    final String? winner = _checkMatchOver();
    setState(() {
      if (winner != null) {
        matchFinished = true;
        gameInit = _finishedGameInit;
        winnerKey = winner;
      } else {
        matchFinished = false;
        gameInit = 1;
        winnerKey = '';
      }
    });

    final String opponentKey = player == 'player1' ? 'player2' : 'player1';
    final int? opponentHits = opponentKey == 'player1'
        ? set.player1Hits
        : set.player2Hits;

    if (opponentHits == null && !matchFinished) {
      setState(() {
        selectedSequenceIndex = index;
        selectedPlayerKey = opponentKey;
      });
    } else if (set.isComplete) {
      final String starterForNext = _starterForSetIndex(index + 1);
      if (!matchFinished) {
        setState(() {
          _ensureTrailingEditableSet(starterForNext);
          _refreshStarters();
          selectedSequenceIndex = math.min(index + 1, _sets.length - 1);
          selectedPlayerKey = _sets[selectedSequenceIndex].starterKey;
        });
      }
    }

    _skipAutoAdvanceOnce = true;
    await _updateMatchInFirebase();

    if (!mounted) return;
    setState(() {
      isLoading = false;
      _updatingSetIndex = null;
      _updatingPlayerKey = null;
    });

    if (!matchFinished && set.isComplete) {
      final nextIndex = math.min(index + 1, _sets.length - 1);
      Future.delayed(const Duration(milliseconds: 100), () {
        if (!mounted) return;
        _moveToSetPage(nextIndex, duration: const Duration(milliseconds: 350));
      });
    }
  }

  void _calculateScores() {
    final CornholeScoreSheet sheet = _sheetOnScreen;
    player1Score = sheet.score('player1');
    player2Score = sheet.score('player2');
  }

  int _getPoints(int hits) => CornholeScoreSheet.pointsFor(hits);

  bool _canResolveWinnerAfter(int completedSets) {
    if (!_isDoublesMatch || _isSoloVsTeamMatch) return true;
    return completedSets > 0 &&
        completedSets % math.max(1, _teamMemberCount) == 0;
  }

  int? _configuredMaxSets() {
    final event = _ep.activeEvent;
    if (event == null) return null;
    if (event.maxSetsEnabled != true) return null;
    final int? raw = event.maxSets;
    if (raw == null || raw <= 0) return null;
    final int minAllowed = (maxPoints / 3).ceil();
    return raw < minAllowed ? minAllowed : raw;
  }

  /// Whether this match may end level: only in an event that allows draws,
  /// never in a standalone match.
  bool get _drawsAllowed =>
      !widget.standaloneMode && (_ep.activeEvent?.drawsAllowed ?? false);

  /// 'player1' or 'player2' for the winner, [_drawKey] for a draw, or null
  /// while the match goes on.
  String? _checkMatchOver() =>
      _resultOf(_sheetOnScreen, suddenDeath: activeMatch?.suddenDeath == true);

  String? _resultOf(CornholeScoreSheet sheet, {required bool suddenDeath}) {
    if (sheet.hasHalfSet) return null;

    // In doubles, do not determine match winner until every active teammate
    // has thrown the same number of sets (e.g. 2v2 => resolve after 2, 4, 6...).
    if (!_canResolveWinnerAfter(sheet.completedSets)) return null;

    final CornholeMatchEnd? end = CornholeMatchEndService.resolve(
      player1Score: sheet.score('player1'),
      player2Score: sheet.score('player2'),
      pointsToWin: maxPoints,
      winByTwo: _ep.activeEvent?.winByTwo ?? false,
      suddenDeath: suddenDeath,
      drawsAllowed: _drawsAllowed,
      maxSets: _configuredMaxSets(),
      completedSets: sheet.completedSets,
    );
    return switch (end) {
      CornholeMatchEnd.player1 => 'player1',
      CornholeMatchEnd.player2 => 'player2',
      CornholeMatchEnd.draw => _drawKey,
      null => null,
    };
  }

  /// What a match stores for [sheet], keyed by path below the match.
  Map<String, dynamic> _scoreUpdates(
    CornholeScoreSheet sheet, {
    required String? result,
    required Map<String, dynamic> player1,
    required Map<String, dynamic> player2,
    required bool suddenDeath,
    required bool editingScore,
    required bool finished,
  }) {
    final Map<String, dynamic> updates = <String, dynamic>{
      'startingMemberOffset': _startingMemberOffset,
      'suddenDeath': suddenDeath,
      'draw': !editingScore && result == _drawKey,
      'editingScore': editingScore,
      'finished': finished,
      'started': true,
    };
    for (final (String key, Map<String, dynamic> side, Map<String, dynamic> opp)
        in [('player1', player1, player2), ('player2', player2, player1)]) {
      updates['$key/sequences'] = sheet.sequence(key);
      updates['$key/score'] = sheet.score(key);
      updates['$key/winner'] =
          !editingScore && (opp['uid'] == 'BYE' || result == key);
      if (!_isDoublesMatch) continue;
      final List<Map<String, dynamic>> members = _normalizeMembers(side);
      updates['$key/members'] = <Map<String, dynamic>>[
        for (int i = 0; i < members.length; i++)
          <String, dynamic>{
            ...members[i],
            'sequences': sheet.memberSequence(
              key,
              i,
              members: members.length,
              teamSize: _teamMemberCount,
              startingOffset: _startingMemberOffset,
            ),
          },
      ];
    }
    return updates;
  }

  /// [match] with [updates] from [_scoreUpdates] made.
  static Map<String, dynamic> _withUpdates(
    Map<String, dynamic> match,
    Map<String, dynamic> updates,
  ) {
    final Map<String, dynamic> out = <String, dynamic>{...match};
    updates.forEach((String path, dynamic value) {
      final List<String> keys = path.split('/');
      if (keys.length == 1) {
        out[path] = value;
        return;
      }
      out[keys.first] = <String, dynamic>{
        ..._sideMap(out[keys.first]),
        keys.last: value,
      };
    });
    return out;
  }

  static Map<String, dynamic> _sideMap(Object? raw) =>
      raw is Map ? convertKeysToStrings(raw) : <String, dynamic>{};

  void _showUndecided() {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: AppText.bodySmall(
          _drawsAllowed
              ? 'Match can only be finished with a winner or a draw.'
              : 'Match can only be finished when a winning result is defined.',
        ),
      ),
    );
  }

  Future<bool> _updateMatchInFirebase({
    bool finished = false,
    bool editingScore = false,
    String? standaloneStatusOverride,
    bool syncLocalState = true,
  }) async {
    // Taken before anything is awaited: a score arriving from another phone
    // rebuilds the sets on screen.
    final CornholeScoreSheet before = _storedSheet;
    final CornholeScoreSheet now = _sheetOnScreen;
    final bool knownConfirmed = activeMatch?.confirmed ?? false;
    final int roundIndex = _currentMatchRoundIndex();
    final String currentMatchId = activeMatch?.id?.toString() ?? '';
    final String? currentShortId = activeMatch?.shortId?.toString();
    _bp(
      'context eventId=${_ep.activeEvent?.id ?? ''} '
      'eventRefPath=${_ep.eventRef?.path ?? ''}',
    );
    final String currentMatchKey = await _effectiveMatchDbKey(roundIndex);
    _bp(
      'updateMatch start '
      'round=$roundIndex id=$currentMatchId shortId=$currentShortId key=$currentMatchKey '
      'finishedArg=$finished matchFinished=$matchFinished score=$player1Score-$player2Score',
    );
    if (currentMatchKey.isEmpty) {
      if (finished && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: AppText.bodySmall('The match could not be found.')),
        );
      }
      return false;
    }
    final String? resolvedWinner = editingScore
        ? null
        : _resultOf(now, suddenDeath: activeMatch?.suddenDeath == true);
    if (widget.standaloneMode && finished && resolvedWinner == null) {
      _showUndecided();
      return false;
    }
    final String uid1 = activeMatch?.player1['uid']?.toString() ?? '';
    final String uid2 = activeMatch?.player2['uid']?.toString() ?? '';
    final String name1 =
        activeMatch?.player1['displayName']?.toString() ?? player1Name;
    final String name2 =
        activeMatch?.player2['displayName']?.toString() ?? player2Name;
    final bool persistedFinished = widget.standaloneMode
        ? (finished && !editingScore)
        : (matchFinished || finished);
    final String persistedStatus =
        standaloneStatusOverride ?? (persistedFinished ? 'finished' : 'active');

    Map<String, dynamic> updates = _scoreUpdates(
      now,
      result: resolvedWinner,
      player1: activeMatch?.player1 ?? const <String, dynamic>{},
      player2: activeMatch?.player2 ?? const <String, dynamic>{},
      suddenDeath: activeMatch?.suddenDeath ?? false,
      editingScore: editingScore,
      finished: persistedFinished,
    );

    void syncActiveMatch() {
      if (!syncLocalState || !mounted) return;
      setState(() {
        for (final (String key, Map<String, dynamic> side) in [
          ('player1', activeMatch!.player1),
          ('player2', activeMatch!.player2),
        ]) {
          for (final String field in const ['sequences', 'score', 'winner']) {
            side[field] = updates['$key/$field'];
          }
          if (updates['$key/members'] != null) {
            side['members'] = updates['$key/members'];
          }
        }
        activeMatch!.startingMemberOffset = _startingMemberOffset;
        activeMatch!.suddenDeath = updates['suddenDeath'] == true;
        activeMatch!.draw = updates['draw'] == true;
        activeMatch!.editingScore = editingScore;
        activeMatch!.finished = updates['finished'] == true;
        activeMatch!.confirmed = finished && !widget.standaloneMode;
        activeMatch!.started = true;
      });
    }

    if (widget.standaloneMode && _standaloneMatchRef != null) {
      final Map<String, dynamic> standaloneUpdates = {
        ...updates,
        'type': 'cornhole',
        'context': 'standalone',
        'distanceIndex': _sharedDistanceIndex,
        'player1DistanceIndex': _p1DistanceIdx ?? _sharedDistanceIndex,
        'player2DistanceIndex': _p2DistanceIdx ?? _sharedDistanceIndex,
        if (_isHandicapFromData) 'handicap': true,
        'pointsToWin': maxPoints,
        'updatedAt': ServerValue.timestamp,
        'status': persistedStatus,
      };
      await _standaloneMatchRef!.update(standaloneUpdates);
      await CompeteMatchService.upsertByUserForUsers(
        db: FirebaseDatabase.instance.ref(),
        matchId: currentMatchId,
        challengeId: widget.standaloneChallengeId ?? '',
        type: 'cornhole',
        status: persistedStatus,
        challengerUid: uid1,
        challengerName: name1,
        opponentUid: uid2,
        opponentName: name2,
        started: true,
        finished: persistedFinished,
        player1Score: player1Score,
        player2Score: player2Score,
        winnerName: resolvedWinner == null
            ? null
            : (resolvedWinner == 'player1' ? name1 : name2),
        distanceIndex:
            widget.standaloneDistanceIndex ?? _ep.activeEvent?.dstIndex ?? 0,
        player1DistanceIndex: _p1DistanceIdx ?? _sharedDistanceIndex,
        player2DistanceIndex: _p2DistanceIdx ?? _sharedDistanceIndex,
        handicap: _isHandicapFromData ? true : null,
      );
      syncActiveMatch();
      return true;
    }

    if (_ep.eventRef == null) {
      syncActiveMatch();
      return true;
    }

    try {
      // The other side may be scoring on another phone, so this phone's
      // changes go into the match as stored, and that decides the result.
      Map<String, dynamic> saved = const <String, dynamic>{};
      bool undecided = false;
      bool alreadyConfirmed = false;
      Object? planError;
      final TransactionResult result = await _ep.eventRef!
          .child('matches')
          .child('$roundIndex')
          .child(currentMatchKey)
          .runTransaction((Object? stored) {
            undecided = false;
            alreadyConfirmed = false;
            planError = null;
            saved = const <String, dynamic>{};
            // Null can just mean "not loaded here yet". Handing it back makes
            // the database answer with the real match and run this again.
            if (stored == null) return Transaction.success(null);
            try {
              final Map<String, dynamic> match = _sideMap(stored);
              // Another phone saved the match, and this one had not heard.
              if (!knownConfirmed &&
                  match['finished'] == true &&
                  match['confirmed'] == true) {
                alreadyConfirmed = true;
                return Transaction.abort();
              }
              final Map<String, dynamic> side1 = _sideMap(match['player1']);
              final Map<String, dynamic> side2 = _sideMap(match['player2']);
              final CornholeScoreSheet sheet = CornholeScoreSheet.merge(
                stored: _sheetOf(side1, side2),
                before: before,
                now: now,
              );
              final bool suddenDeath = match['suddenDeath'] == true;
              final String? outcome = editingScore
                  ? null
                  : _resultOf(sheet, suddenDeath: suddenDeath);
              if (finished && outcome == null) {
                undecided = true;
                return Transaction.abort();
              }
              updates = _scoreUpdates(
                sheet,
                result: outcome,
                player1: side1,
                player2: side2,
                suddenDeath: suddenDeath,
                editingScore: editingScore,
                finished: outcome != null,
              );
              saved = _withUpdates(match, updates);
              if (finished) {
                saved['confirmed'] = true;
              } else {
                saved.remove('confirmed');
              }
              return Transaction.success(saved);
            } catch (error) {
              planError = error;
              return Transaction.abort();
            }
          }, applyLocally: false)
          .timeout(_saveTimeout);
      // The result stands. Finish carries on to the statistics, which only
      // adds what is missing.
      if (alreadyConfirmed) return finished;
      if (undecided) {
        _showUndecided();
        return false;
      }
      if (planError != null || !result.committed || saved.isEmpty) {
        throw StateError('${planError ?? 'the match was not found'}');
      }
      // This phone's changes are stored, so the next save must not count them
      // again. If the new match has arrived already, that is what counts.
      if (identical(_storedSheet, before)) _storedSheet = now;

      final Map<String, dynamic> winner =
          <Map<String, dynamic>>[
            _sideMap(saved['player1']),
            _sideMap(saved['player2']),
          ].firstWhere(
            (Map<String, dynamic> side) => side['winner'] == true,
            orElse: () => const <String, dynamic>{},
          );
      final String winnerUid = winner['uid']?.toString() ?? '';

      if (saved['finished'] == true && winnerUid.isNotEmpty) {
        try {
          await _propagateWinnerToNextMatch(
            roundIndex: roundIndex,
            currentMatchKey: currentMatchKey,
            currentMatchId: currentMatchId,
            currentShortId: currentShortId,
            winnerUid: winnerUid,
            winnerName: winner['displayName']?.toString() ?? '',
            winnerMembers: _normalizeWinnerMembers(winner['members']),
          ).timeout(_saveTimeout);
        } catch (e) {
          // The match itself is saved. Every phone following the event moves
          // winners on, and Finish does it again.
          _bp('winner not moved on: $e');
        }
      }

      syncActiveMatch();
      return true;
    } catch (e) {
      _bp('updateMatch error: $e');
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Failed to update match: $e')));
      }
      return false;
    }
  }

  Future<void> _setSuddenDeath(bool enabled) async {
    final int roundIndex = _currentMatchRoundIndex();
    final String? matchId = activeMatch?.id;
    if (matchId == null) return;
    if (widget.standaloneMode && _standaloneMatchRef != null) {
      await _standaloneMatchRef!.update({
        'suddenDeath': enabled,
        'updatedAt': ServerValue.timestamp,
      });
      setState(() {
        activeMatch?.suddenDeath = enabled;
      });
      return;
    }

    if (_ep.eventRef == null) {
      setState(() {
        activeMatch?.suddenDeath = enabled;
      });
      return;
    }

    try {
      final String matchKey = await _effectiveMatchDbKey(roundIndex);
      if (matchKey.isEmpty) return;
      await _ep.eventRef!
          .child('matches')
          .child('$roundIndex')
          .child(matchKey)
          .update({'suddenDeath': enabled});
      setState(() {
        activeMatch?.suddenDeath = enabled;
      });
    } catch (_) {}
  }

  Future<String> _effectiveMatchDbKey(int roundIndex) async {
    final String matchId = activeMatch?.id?.toString() ?? '';
    final String shortId = activeMatch?.shortId?.toString() ?? '';
    if (matchId.isEmpty) return '';
    if (_activeMatchDbKey != null &&
        _activeMatchDbKey!.isNotEmpty &&
        _activeMatchDbKeyRound == roundIndex &&
        _activeMatchDbKeyId == matchId &&
        _activeMatchDbKeyShortId == shortId) {
      return _activeMatchDbKey!;
    }
    final String resolved =
        (await _resolveRoundMatchKey(
          roundIndex: roundIndex,
          matchId: matchId,
          shortId: shortId,
        )) ??
        matchId;
    _activeMatchDbKey = resolved;
    _activeMatchDbKeyRound = roundIndex;
    _activeMatchDbKeyId = matchId;
    _activeMatchDbKeyShortId = shortId;
    return resolved;
  }

  int _totalHitsForPlayer(String playerKey) {
    int total = 0;
    for (final set in _sets) {
      final int? hits = playerKey == 'player1'
          ? set.player1Hits
          : set.player2Hits;
      if (hits != null) total += hits;
    }
    return total;
  }

  int _totalAttemptsForPlayer(String playerKey) {
    int attempts = 0;
    for (final set in _sets) {
      final int? hits = playerKey == 'player1'
          ? set.player1Hits
          : set.player2Hits;
      if (hits != null) attempts += 2;
    }
    return attempts;
  }

  List<Map<String, dynamic>> _normalizeWinnerMembers(dynamic raw) {
    if (raw is! List) return const <Map<String, dynamic>>[];
    final List<Map<String, dynamic>> out = [];
    for (final m in raw) {
      if (m is! Map) continue;
      out.add(<String, dynamic>{
        'uid': m['uid']?.toString() ?? '',
        'displayName': m['displayName']?.toString() ?? '',
      });
    }
    return out;
  }

  Future<String?> _resolveRoundMatchKey({
    required int roundIndex,
    required String matchId,
    String? shortId,
  }) async {
    final svc = _bracketPropService;
    if (svc == null) return null;
    return svc.resolveRoundMatchKey(
      roundIndex: roundIndex,
      matchId: matchId,
      shortId: shortId,
    );
  }

  Future<void> _propagateWinnerToNextMatch({
    required int roundIndex,
    required String currentMatchKey,
    required String currentMatchId,
    required String? currentShortId,
    required String winnerUid,
    required String winnerName,
    required List<Map<String, dynamic>> winnerMembers,
  }) async {
    final svc = _bracketPropService;
    if (svc == null) return;
    await svc.propagateWinnerToNextMatch(
      roundIndex: roundIndex,
      currentMatchKey: currentMatchKey,
      currentMatchId: currentMatchId,
      currentShortId: currentShortId,
      winnerUid: winnerUid,
      winnerName: winnerName,
      winnerMembers: winnerMembers,
    );
  }

  Widget _playerHitSummary({required int hits, required int attempts}) {
    if (attempts <= 0) {
      return Text(
        'Hits: -',
        style: context.appText.bodySmall.copyWith(
          color: context.gameColors.jyly,
        ),
        textAlign: TextAlign.center,
      );
    }
    final int pct = ((hits / attempts) * 100).round();
    return Text(
      '$pct% hits ($hits/$attempts)',
      style: context.appText.bodySmall.copyWith(color: context.gameColors.jyly),
      textAlign: TextAlign.center,
    );
  }

  /// Saves after a score was taken back. Input waits for it, so scores reach
  /// the database in the order they were entered.
  Future<void> _saveTakenBack() async {
    // A standalone match has no time limit on saving, so nothing waits there.
    if (widget.standaloneMode) {
      await _updateMatchInFirebase();
      return;
    }
    setState(() => isLoading = true);
    await _updateMatchInFirebase();
    if (mounted) setState(() => isLoading = false);
  }

  /// Once a match is saved, only the TD can change it.
  bool get _canGoBack =>
      widget.standaloneMode || _isAdmin || !(activeMatch?.confirmed ?? false);

  void _goBack() {
    if (isLoading || _confirmedElsewhere || !_canGoBack) return;
    if (gameInit == _finishedGameInit) {
      _revertFinishedMatch();
    } else {
      _clearActivePlayersScore();
    }
  }

  void _revertFinishedMatch() {
    if (_sets.isEmpty) return;

    final int lastCompletedIndex = _lastCompletedSetIndex();
    setState(() {
      gameInit = 1;
      matchFinished = false;
      winnerKey = '';
      activeMatch!.finished = false;
      activeMatch!.editingScore = false;
      _updatingSetIndex = null;
      _updatingPlayerKey = null;

      final int targetIndex = lastCompletedIndex >= 0 ? lastCompletedIndex : 0;
      if (targetIndex >= _sets.length) {
        _sets.add(_CornholeSetState(starterKey: _defaultStarter));
      }
      final _CornholeSetState targetSet = _sets[targetIndex];
      targetSet.player1Hits = null;
      targetSet.player2Hits = null;
      selectedSequenceIndex = targetIndex;
      selectedPlayerKey = targetSet.starterKey;
      _calculateScores();
      _normalizeSets();
      _refreshStarters();
      _clampSelection();
      _setActivePlayerForIndex(selectedSequenceIndex);
    });

    unawaited(_saveTakenBack());

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _moveToSetPage(selectedSequenceIndex);
    });
  }

  void _resumeEditingFinishedMatch() {
    if (_sets.isEmpty) return;

    final int targetIndex = _lastCompletedSetIndex().clamp(0, _sets.length - 1);

    setState(() {
      gameInit = 1;
      matchFinished = false;
      winnerKey = '';
      activeMatch!.finished = false;
      activeMatch!.editingScore = true;
      activeMatch!.player1['winner'] = false;
      activeMatch!.player2['winner'] = false;
      _updatingSetIndex = null;
      _updatingPlayerKey = null;
      selectedSequenceIndex = targetIndex;
      _setActivePlayerForIndex(selectedSequenceIndex);
    });

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _moveToSetPage(selectedSequenceIndex);
    });
  }

  void _clearActivePlayersScore() {
    if (selectedPlayerKey.isEmpty) return;
    if (selectedSequenceIndex < 0 || selectedSequenceIndex >= _sets.length) {
      return;
    }

    final _CornholeSetState set = _sets[selectedSequenceIndex];
    final bool hadValue = selectedPlayerKey == 'player1'
        ? set.player1Hits != null
        : set.player2Hits != null;

    if (!hadValue) return;

    setState(() {
      _updatingSetIndex = null;
      _updatingPlayerKey = null;
      if (selectedPlayerKey == 'player1') {
        set.player1Hits = null;
      } else {
        set.player2Hits = null;
      }
      matchFinished = false;
      gameInit = 1;
      winnerKey = '';
      activeMatch!.finished = false;
      activeMatch!.editingScore = false;
      _calculateScores();
      _normalizeSets();
      _refreshStarters();
      _clampSelection();
      _setActivePlayerForIndex(selectedSequenceIndex);
    });

    unawaited(_saveTakenBack());

    _jumpToSelectedSet(animated: true);
  }

  void _normalizeSets() {
    if (_sets.isEmpty) {
      _sets.add(_CornholeSetState(starterKey: _defaultStarter));
      return;
    }

    final int firstIncomplete = _sets.indexWhere((set) => !set.isComplete);

    if (firstIncomplete == -1) {
      if (!matchFinished && _sets.isNotEmpty && _sets.last.isComplete) {
        final String starter = _starterForSetIndex(_sets.length);
        _ensureTrailingEditableSet(starter);
      }
    } else {
      int lastToKeep = _sets.length - 1;
      while (lastToKeep > firstIncomplete && _sets[lastToKeep].isEmpty) {
        lastToKeep--;
      }
      if (lastToKeep < _sets.length - 1) {
        _sets.removeRange(lastToKeep + 1, _sets.length);
      }
    }

    if (_sets.isEmpty) {
      _sets.add(_CornholeSetState(starterKey: _defaultStarter));
    }
  }

  void _normalizeSetsAfterDelete() {
    if (_sets.isEmpty) {
      _sets.add(_CornholeSetState(starterKey: _defaultStarter));
      return;
    }

    // Trim only trailing empty sets; DO NOT append a new one.
    while (_sets.length > 1 && _sets.last.isEmpty) {
      _sets.removeLast();
    }
  }

  void _refreshStarters() {
    if (_sets.isEmpty) return;
    for (int i = 0; i < _sets.length; i++) {
      _sets[i].starterKey = _starterForSetIndex(i);
    }
  }

  String _starterForSetIndex(int setIndex) {
    if (setIndex <= 0) return _defaultStarter;
    if (setIndex - 1 >= _sets.length) {
      return _sets.isNotEmpty ? _sets.last.starterKey : _defaultStarter;
    }

    final bool rollingTwoSetRule = _isDoublesMatch && !_isSoloVsTeamMatch;
    if (!rollingTwoSetRule) {
      final _CornholeSetState prev = _sets[setIndex - 1];
      return prev.winnerKey(_getPoints) ?? prev.starterKey;
    }

    // Keep starter constant within each 2-set block:
    // (set 1,2), (set 3,4), (set 5,6), ...
    if (setIndex.isOdd) {
      return _sets[setIndex - 1].starterKey;
    }

    final String previousStarter = _sets[setIndex - 1].starterKey;
    final int from = math.max(0, setIndex - 2);
    int p1 = 0;
    int p2 = 0;
    for (int i = from; i < setIndex; i++) {
      final _CornholeSetState s = _sets[i];
      if (s.player1Hits != null) p1 += _getPoints(s.player1Hits!);
      if (s.player2Hits != null) p2 += _getPoints(s.player2Hits!);
    }
    if (p1 > p2) return 'player1';
    if (p2 > p1) return 'player2';
    return previousStarter;
  }

  void _clampSelection() {
    if (_sets.isEmpty) {
      _sets.add(_CornholeSetState(starterKey: _defaultStarter));
      selectedSequenceIndex = 0;
      selectedPlayerKey = _sets.first.starterKey;
      return;
    }

    if (selectedSequenceIndex >= _sets.length) {
      selectedSequenceIndex = _sets.length - 1;
    }
    if (selectedSequenceIndex < 0) {
      selectedSequenceIndex = 0;
    }

    if (selectedPlayerKey.isEmpty) {
      selectedPlayerKey = _sets[selectedSequenceIndex].starterKey;
    }
  }

  int _lastCompletedSetIndex() {
    for (int i = _sets.length - 1; i >= 0; i--) {
      if (_sets[i].isComplete) return i;
    }
    return -1;
  }

  bool _isSetUpdating(int index, String playerKey) {
    return isLoading &&
        _updatingSetIndex == index &&
        _updatingPlayerKey == playerKey;
  }

  String _nameForSetSide(String playerKey, int setIndex) {
    if (!_isDoublesMatch) {
      return playerKey == 'player1' ? player1Name : player2Name;
    }
    final int memberIndex = _memberIndexForSet(
      setIndex,
      memberCount: _teamMemberCount,
    );
    final List<Map<String, dynamic>> members = playerKey == 'player1'
        ? _team1Members
        : _team2Members;
    if (memberIndex < members.length) {
      return _memberDisplayName(members[memberIndex]);
    }
    if (members.isNotEmpty) {
      return _memberDisplayName(members.first);
    }
    return playerKey == 'player1' ? player1Name : player2Name;
  }

  Future<void> _awardMatchOutcome(String? winnerKey) async {
    if (activeMatch == null || isLoading) return;
    setState(() {
      isLoading = true;
    });
    final int roundIndex = _currentMatchRoundIndex();

    // The side starts over, but doubles keep their teammates: they go through
    // to the next match together.
    Map<String, dynamic> sideWithoutScore(
      Map<String, dynamic> side, {
      required bool winner,
    }) {
      final List<Map<String, dynamic>> members = _normalizeMembers(side);
      return <String, dynamic>{
        'displayName': side['displayName'],
        'uid': side['uid'],
        'sequences': <dynamic>[],
        'score': 0,
        'winner': winner,
        if (members.isNotEmpty)
          'members': <Map<String, dynamic>>[
            for (final Map<String, dynamic> m in members)
              <String, dynamic>{...m, 'sequences': <dynamic>[]},
          ],
      };
    }

    final Map<String, dynamic> updates = {
      'player1': sideWithoutScore(
        activeMatch!.player1,
        winner: winnerKey == 'player1' || activeMatch!.player2['uid'] == 'BYE',
      ),
      'player2': sideWithoutScore(
        activeMatch!.player2,
        winner: winnerKey == 'player2' || activeMatch!.player1['uid'] == 'BYE',
      ),
      'finished': true,
      'started': true,
      'draw': false,
    };

    if (widget.standaloneMode && _standaloneMatchRef != null) {
      final DatabaseReference db = FirebaseDatabase.instance.ref();
      final String matchId = _standaloneMatchId();
      final String challengerUid =
          activeMatch!.player1['uid']?.toString() ?? '';
      final String opponentUid = activeMatch!.player2['uid']?.toString() ?? '';
      final String challengerName =
          activeMatch!.player1['displayName']?.toString() ?? player1Name;
      final String opponentName =
          activeMatch!.player2['displayName']?.toString() ?? player2Name;
      final String challengeId = widget.standaloneChallengeId ?? '';
      final int distanceIndex =
          widget.standaloneDistanceIndex ?? _ep.activeEvent?.dstIndex ?? 0;
      final int player1DistanceIndex = _p1DistanceIdx ?? distanceIndex;
      final int player2DistanceIndex = _p2DistanceIdx ?? distanceIndex;
      final bool rated =
          (await _standaloneMatchRef!.child('rated').get()).value == true;

      try {
        if (winnerKey == null) {
          final Map<String, dynamic> removeUpdates = <String, dynamic>{
            if (matchId.isNotEmpty) '_competeMatches/matches/$matchId': null,
            ...CompeteMatchService.buildRemoveMatchesDataUpdates(
              matchId: matchId,
              challengerUid: challengerUid,
              opponentUid: opponentUid,
            ),
            if (challengeId.isNotEmpty) '_matchChallenges/$challengeId': null,
            ...MatchChallengeService.buildRemoveOpenChallengeUpdates(
              challengerUid: challengerUid,
              opponentUid: opponentUid,
            ),
          };
          await db.update(removeUpdates);
          if (!mounted) return;
          Navigator.of(context).maybePop();
          return;
        }

        final String winnerName = winnerKey == 'player1'
            ? challengerName
            : opponentName;
        final Map<String, Object?> terminalUpdates = <String, Object?>{
          '${_standaloneMatchRef!.path}/player1': updates['player1'],
          '${_standaloneMatchRef!.path}/player2': updates['player2'],
          '${_standaloneMatchRef!.path}/finished': true,
          '${_standaloneMatchRef!.path}/started': true,
          '${_standaloneMatchRef!.path}/type': 'cornhole',
          '${_standaloneMatchRef!.path}/context': 'standalone',
          '${_standaloneMatchRef!.path}/updatedAt': ServerValue.timestamp,
          '${_standaloneMatchRef!.path}/status': 'finished',
          ...CompeteMatchService.buildUpsertMatchesDataUpdates(
            matchId: matchId,
            challengeId: challengeId,
            type: 'cornhole',
            status: 'finished',
            challengerUid: challengerUid,
            challengerName: challengerName,
            opponentUid: opponentUid,
            opponentName: opponentName,
            started: true,
            finished: true,
            player1Score: 0,
            player2Score: 0,
            winnerName: winnerName,
            distanceIndex: distanceIndex,
            player1DistanceIndex: player1DistanceIndex,
            player2DistanceIndex: player2DistanceIndex,
            rated: rated,
          ),
          ...MatchChallengeService.buildRemoveOpenChallengeUpdates(
            challengerUid: challengerUid,
            opponentUid: opponentUid,
          ),
        };
        if (challengeId.isNotEmpty) {
          terminalUpdates['_matchChallenges/$challengeId'] = null;
        }
        await db.update(terminalUpdates);

        if (!mounted) return;
        setState(() {
          activeMatch!.player1 = updates['player1'] as Map<String, dynamic>;
          activeMatch!.player2 = updates['player2'] as Map<String, dynamic>;
          activeMatch!.finished = true;
          activeMatch!.draw = false;
          activeMatch!.editingScore = false;
          activeMatch!.started = true;
          player1Score = 0;
          player2Score = 0;
          matchFinished = true;
          gameInit = _finishedGameInit;
        });
        return;
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: AppText.bodySmall('Failed to update match: $e')),
          );
        }
      } finally {
        if (mounted) {
          setState(() {
            isLoading = false;
          });
        }
      }
      return;
    }

    if (_ep.eventRef == null) {
      setState(() {
        activeMatch!.player1 = updates['player1'] as Map<String, dynamic>;
        activeMatch!.player2 = updates['player2'] as Map<String, dynamic>;
        activeMatch!.finished = true;
        activeMatch!.draw = false;
        activeMatch!.editingScore = false;
        activeMatch!.started = true;
        player1Score = 0;
        player2Score = 0;
        matchFinished = true;
        gameInit = _finishedGameInit;
      });
      setState(() {
        isLoading = false;
      });
      return;
    }

    try {
      final String matchKey = await _effectiveMatchDbKey(roundIndex);
      if (matchKey.isEmpty) return;
      await _ep.eventRef!
          .child('matches')
          .child('$roundIndex')
          .child(matchKey)
          .update(updates);
      await _ep.syncBracketProgressionFromMatches();

      setState(() {
        activeMatch!.player1 = updates['player1'] as Map<String, dynamic>;
        activeMatch!.player2 = updates['player2'] as Map<String, dynamic>;
        activeMatch!.finished = true;
        activeMatch!.draw = false;
        activeMatch!.editingScore = false;
        activeMatch!.started = true;
        player1Score = 0;
        player2Score = 0;
        matchFinished = true;
        gameInit = _finishedGameInit;
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Failed to update match: $e')));
      }
    } finally {
      if (mounted) {
        setState(() {
          isLoading = false;
        });
      }
    }
  }

  bool _isStandaloneRealPlayer(String? uid) {
    if (uid == null || uid.isEmpty) return false;
    if (uid == 'BYE') return false;
    if (uid.startsWith('dummy_')) return false;
    return true;
  }

  Future<Map<dynamic, dynamic>> _loadStandaloneMatchRaw() async {
    return _standaloneFinalizer?.loadMatchRaw() ?? <dynamic, dynamic>{};
  }

  String _standaloneMatchId({Map<dynamic, dynamic>? raw}) {
    final String resolvedId = _standaloneFinalizer?.matchId(raw: raw) ?? '';
    if (resolvedId.isNotEmpty) return resolvedId;
    final String activeId = activeMatch?.id?.toString() ?? '';
    if (activeId.isNotEmpty) {
      return activeId;
    }
    return _standaloneMatchRef?.key ?? '';
  }

  bool _standaloneSavedRoundsForAllPlayers(Map<dynamic, dynamic> raw) {
    final Map<dynamic, dynamic> savedUsers = raw['roundsSavedUsers'] is Map
        ? Map<dynamic, dynamic>.from(raw['roundsSavedUsers'] as Map)
        : <dynamic, dynamic>{};
    final Map<dynamic, dynamic> player1 = raw['player1'] is Map
        ? Map<dynamic, dynamic>.from(raw['player1'] as Map)
        : <dynamic, dynamic>{};
    final Map<dynamic, dynamic> player2 = raw['player2'] is Map
        ? Map<dynamic, dynamic>.from(raw['player2'] as Map)
        : <dynamic, dynamic>{};
    final List<String> realPlayers = <String>[
      (player1['uid'] ?? '').toString(),
      (player2['uid'] ?? '').toString(),
    ].where(_isStandaloneRealPlayer).toList();
    if (realPlayers.isEmpty) {
      return true;
    }
    return realPlayers.every((uid) => savedUsers[uid] == true);
  }

  bool _standaloneHasDefinedTerminalOutcome({Map<dynamic, dynamic>? raw}) {
    if (raw?['editingScore'] == true || activeMatch?.editingScore == true) {
      return false;
    }
    if ((raw?['status'] ?? '').toString() == 'cancelled') {
      return true;
    }

    final String? resolvedWinner = _checkMatchOver();
    return resolvedWinner != null && resolvedWinner.isNotEmpty;
  }

  Future<CompeteMatchResultData?> _loadStandaloneResolvedResult({
    Map<dynamic, dynamic>? fallbackRaw,
  }) async {
    if (_standaloneMatchRef == null) {
      return null;
    }
    final CompeteMatchResultData? result =
        await CompeteMatchResultData.loadFromMatchRef(
          matchRef: _standaloneMatchRef!,
          initialDelay: Duration.zero,
        );
    if (result != null) {
      return result;
    }
    if (fallbackRaw != null && fallbackRaw.isNotEmpty) {
      return CompeteMatchResultData.fromMatchMap(raw: fallbackRaw);
    }
    return null;
  }

  String _standaloneRoundStorageKey({
    required String matchId,
    required String uid,
  }) => 'standalone_${matchId}_$uid';

  String _standaloneCountRoundStorageKey({
    required String matchId,
    required String uid,
  }) => 'standalone_count_${matchId}_$uid';

  Round? _buildStandaloneCornholeRoundFromPlayerRaw({
    required Map<dynamic, dynamic> playerRaw,
    required Map<dynamic, dynamic> opponentRaw,
    required bool isRatedMatch,
    required int distanceIndex,
    required DateTime playedAt,
    bool isHandicap = false,
  }) {
    final String uid = (playerRaw['uid'] ?? '').toString();
    if (!_isStandaloneRealPlayer(uid)) {
      return null;
    }

    final List<int> hitsPerSequence =
        ((playerRaw['sequences'] as List?) ?? const <dynamic>[])
            .map((e) => (e as num?)?.toInt() ?? 0)
            .toList();
    if (hitsPerSequence.isEmpty) {
      return null;
    }

    final int totalHits = hitsPerSequence.fold<int>(0, (a, b) => a + b);
    final int totalPutts = hitsPerSequence.length * 2;
    final List<int> puttsPerSequence = List<int>.filled(
      hitsPerSequence.length,
      2,
    );
    final List<int> hitsPerDst = List<int>.filled(12, 0);
    final List<int> puttsPerDst = List<int>.filled(12, 0);
    final int clampedDistanceIndex = distanceIndex.clamp(0, 11);
    hitsPerDst[clampedDistanceIndex] = totalHits;
    puttsPerDst[clampedDistanceIndex] = totalPutts;

    final int myScore = (playerRaw['score'] as num?)?.toInt() ?? 0;
    final int opponentScore = (opponentRaw['score'] as num?)?.toInt() ?? 0;

    return Round(
      uid: uid,
      date: playedAt,
      game: 'Cornhole9',
      dst: clampedDistanceIndex.toString(),
      score: myScore,
      opponentScore: opponentScore,
      putts: totalPutts,
      hits: totalHits,
      misses: totalPutts - totalHits,
      percentHits: totalPutts == 0 ? 0 : (totalHits / totalPutts) * 100,
      hitsPerDst: hitsPerDst,
      puttsPerDst: puttsPerDst,
      hitsPerSequence: hitsPerSequence,
      puttsPerSequence: puttsPerSequence,
      tags: <String>[isHandicap ? 'Cornhole HC match' : 'Cornhole match'],
      rated: isRatedMatch,
      win: myScore > opponentScore,
    );
  }

  Future<Map<String, Object?>> _buildStandaloneCornholeRoundSaveUpdates({
    required Map<dynamic, dynamic> raw,
    required String matchId,
    required DateTime playedAt,
  }) async {
    if (_standaloneMatchRef == null) {
      return <String, Object?>{};
    }

    final Map<dynamic, dynamic> player1 = raw['player1'] is Map
        ? Map<dynamic, dynamic>.from(raw['player1'] as Map)
        : <dynamic, dynamic>{};
    final Map<dynamic, dynamic> player2 = raw['player2'] is Map
        ? Map<dynamic, dynamic>.from(raw['player2'] as Map)
        : <dynamic, dynamic>{};
    final Map<dynamic, dynamic> savedUsers = raw['roundsSavedUsers'] is Map
        ? Map<dynamic, dynamic>.from(raw['roundsSavedUsers'] as Map)
        : <dynamic, dynamic>{};
    final bool isRatedMatch = raw['rated'] == true;
    final bool isHandicap = raw['handicap'] == true;
    final int sharedDistanceIndex =
        (raw['distanceIndex'] as num?)?.toInt() ??
        widget.standaloneDistanceIndex ??
        0;
    final int p1DistanceIndex =
        (raw['player1DistanceIndex'] as num?)?.toInt() ?? sharedDistanceIndex;
    final int p2DistanceIndex =
        (raw['player2DistanceIndex'] as num?)?.toInt() ?? sharedDistanceIndex;
    final ScoreService scoreService = ScoreService();
    final String matchPath = _standaloneMatchRef!.path;
    final Map<String, Object?> updates = <String, Object?>{};

    void appendRoundUpdate(
      Map<dynamic, dynamic> playerRaw,
      Map<dynamic, dynamic> opponentRaw,
      int distanceIndex,
    ) {
      final String playerUid = (playerRaw['uid'] ?? '').toString();
      if (!_isStandaloneRealPlayer(playerUid) ||
          savedUsers[playerUid] == true) {
        return;
      }

      final Round? round = _buildStandaloneCornholeRoundFromPlayerRaw(
        playerRaw: playerRaw,
        opponentRaw: opponentRaw,
        isRatedMatch: isRatedMatch,
        distanceIndex: distanceIndex,
        playedAt: playedAt,
        isHandicap: isHandicap,
      );
      if (round == null) {
        return;
      }

      final Map<String, dynamic> roundData = scoreService.buildRoundData(
        round,
        playedAt,
      );
      final String roundKey = _standaloneRoundStorageKey(
        matchId: matchId,
        uid: playerUid,
      );
      final String countKey = _standaloneCountRoundStorageKey(
        matchId: matchId,
        uid: playerUid,
      );
      updates['_dgputt2/$playerUid/$roundKey'] = <String, Object?>{
        ...roundData,
        'matchId': matchId,
        'source': 'standalone_cornhole',
      };
      updates['_dgputt2/_rounds/$countKey'] = <String, Object?>{
        ...roundData,
        'user': playerUid,
        'matchId': matchId,
        'source': 'standalone_cornhole',
      };
      updates['$matchPath/roundsSavedUsers/$playerUid'] = true;
      updates['$matchPath/roundsSavedAtUsers/$playerUid'] =
          ServerValue.timestamp;
    }

    appendRoundUpdate(player1, player2, p1DistanceIndex);
    appendRoundUpdate(player2, player1, p2DistanceIndex);

    return updates;
  }

  Future<StandaloneMatchRatingRequest?> _buildStandaloneCornholeRatingRequest({
    required Map<dynamic, dynamic> raw,
    required String matchId,
  }) async {
    if (raw['rated'] != true) {
      return null;
    }

    Map<dynamic, dynamic> player1 = raw['player1'] is Map
        ? Map<dynamic, dynamic>.from(raw['player1'] as Map)
        : <dynamic, dynamic>{};
    Map<dynamic, dynamic> player2 = raw['player2'] is Map
        ? Map<dynamic, dynamic>.from(raw['player2'] as Map)
        : <dynamic, dynamic>{};
    final String player1Uid = (player1['uid'] ?? '').toString();
    final String player2Uid = (player2['uid'] ?? '').toString();
    if (!_isStandaloneRealPlayer(player1Uid) ||
        !_isStandaloneRealPlayer(player2Uid)) {
      return null;
    }

    List<dynamic> sequences = (player1['sequences'] as List?) ?? const [];
    final bool snapshotLooksEmpty =
        ((player1['score'] as num?)?.toInt() ?? 0) == 0 &&
        ((player2['score'] as num?)?.toInt() ?? 0) == 0 &&
        sequences.isEmpty &&
        activeMatch != null;
    if (snapshotLooksEmpty) {
      player1 = Map<dynamic, dynamic>.from(activeMatch!.player1);
      player2 = Map<dynamic, dynamic>.from(activeMatch!.player2);
      sequences = (player1['sequences'] as List?) ?? const [];
    }

    final int score1 = (player1['score'] as num?)?.toInt() ?? 0;
    final int score2 = (player2['score'] as num?)?.toInt() ?? 0;
    final MatchOutcome outcomeForA = score1 == score2
        ? MatchOutcome.draw
        : (score1 > score2 ? MatchOutcome.win : MatchOutcome.loss);

    if (matchId.isEmpty) {
      if (kDebugMode) {
        debugPrint(
          'CornholeRegisterScore: Skipping rating update because matchId is empty.',
        );
      }
      return null;
    }

    return StandaloneMatchRatingRequest(
      playerAId: player1Uid,
      playerBId: player2Uid,
      outcomeForA: outcomeForA,
      putts: PlayerRatingConfig.ratingPuttsCornhole,
      avgDistanceMeters: _standaloneCornholeDistanceMeters(raw: raw),
    );
  }

  String _resolveStandaloneChallengeId(Map<dynamic, dynamic> raw) {
    return widget.standaloneChallengeId ??
        (raw['challengeId'] ?? '').toString();
  }

  StandaloneMatchFinalizationIndexData _buildStandaloneCornholeIndexData({
    required Map<dynamic, dynamic> raw,
    required MatchRatingAudit? audit,
  }) {
    final Map<dynamic, dynamic> player1 = raw['player1'] is Map
        ? Map<dynamic, dynamic>.from(raw['player1'] as Map)
        : <dynamic, dynamic>{};
    final Map<dynamic, dynamic> player2 = raw['player2'] is Map
        ? Map<dynamic, dynamic>.from(raw['player2'] as Map)
        : <dynamic, dynamic>{};
    final String player1Uid = (player1['uid'] ?? '').toString();
    final String player2Uid = (player2['uid'] ?? '').toString();
    final String player1Name = (player1['displayName'] ?? '').toString();
    final String player2Name = (player2['displayName'] ?? '').toString();
    final int score1 = (player1['score'] as num?)?.toInt() ?? 0;
    final int score2 = (player2['score'] as num?)?.toInt() ?? 0;
    final int distanceIndex =
        (raw['distanceIndex'] as num?)?.toInt() ??
        widget.standaloneDistanceIndex ??
        0;
    final int player1DistanceIndex =
        (raw['player1DistanceIndex'] as num?)?.toInt() ?? distanceIndex;
    final int player2DistanceIndex =
        (raw['player2DistanceIndex'] as num?)?.toInt() ?? distanceIndex;
    final String? winnerName = score1 == score2
        ? null
        : (score1 > score2 ? player1Name : player2Name);
    return StandaloneMatchFinalizationIndexData(
      type: 'cornhole',
      challengerUid: player1Uid,
      challengerName: player1Name,
      opponentUid: player2Uid,
      opponentName: player2Name,
      started: true,
      finished: true,
      player1Score: score1,
      player2Score: score2,
      winnerName: winnerName,
      distanceIndex: distanceIndex,
      player1DistanceIndex: player1DistanceIndex,
      player2DistanceIndex: player2DistanceIndex,
      rated: raw['rated'] == true,
      handicap: raw['handicap'] == true ? true : null,
    );
  }

  Map<String, Object?> _buildStandaloneCornholeCompletionUpdates({
    required Map<dynamic, dynamic> raw,
    required StandaloneMatchFinalizationIndexData indexData,
    required MatchRatingAudit? audit,
  }) {
    if (_standaloneMatchRef == null) {
      return <String, Object?>{};
    }
    return <String, Object?>{
      '${_standaloneMatchRef!.path}/finished': true,
      '${_standaloneMatchRef!.path}/started': true,
      '${_standaloneMatchRef!.path}/status': 'finished',
      '${_standaloneMatchRef!.path}/updatedAt': ServerValue.timestamp,
      '${_standaloneMatchRef!.path}/winnerName': indexData.winnerName,
    };
  }

  Future<CompeteMatchResultData?> _ensureStandaloneMatchFinalized({
    required bool persistCurrentState,
  }) async {
    final StandaloneMatchFinalizer? finalizer = _standaloneFinalizer;
    if (!widget.standaloneMode || finalizer == null) {
      return null;
    }

    final Map<dynamic, dynamic>? finalizedRaw = await finalizer.ensureFinalized(
      persistCurrentState: persistCurrentState,
    );
    if (finalizedRaw != null && mounted) {
      setState(() {
        activeMatch?.finished = true;
        activeMatch?.editingScore = false;
        activeMatch?.started = true;
        matchFinished = true;
        gameInit = _finishedGameInit;
      });
    }
    return _loadStandaloneResolvedResult(fallbackRaw: finalizedRaw);
  }

  Future<void> _openStandaloneFinalizedResult({
    required CompeteMatchResultData fallbackResult,
  }) async {
    final DatabaseReference? matchRef = _standaloneMatchRef;
    if (!mounted || matchRef == null) return;

    final CompeteMatchResultAction? action = await _standaloneResultFlow
        .openFinalizedResult(
          state: this,
          finalizeMatch: () =>
              _ensureStandaloneMatchFinalized(persistCurrentState: false),
          openResultScreen: (resolvedFallback) => openCompeteMatchResultScreen(
            context: context,
            matchRef: matchRef,
            fallbackResult: resolvedFallback,
          ),
          fallbackResult: fallbackResult,
        );

    if (action == null) {
      _standaloneResultFlow.didAutoOpenFinalizedResult = false;
      return;
    }
    await _handleStandaloneResultAction(action);
  }

  Future<CompeteMatchResultData> _buildStandaloneResultPreview() async {
    final DataSnapshot snapshot = await _standaloneMatchRef!.get();
    final Map<dynamic, dynamic> raw = snapshot.value is Map
        ? Map<dynamic, dynamic>.from(snapshot.value! as Map)
        : <dynamic, dynamic>{};
    final Map<dynamic, dynamic> player1Raw = raw['player1'] is Map
        ? Map<dynamic, dynamic>.from(raw['player1'] as Map)
        : <dynamic, dynamic>{};
    final Map<dynamic, dynamic> player2Raw = raw['player2'] is Map
        ? Map<dynamic, dynamic>.from(raw['player2'] as Map)
        : <dynamic, dynamic>{};
    final String player1Uid =
        activeMatch?.player1['uid']?.toString() ??
        (player1Raw['uid'] ?? '').toString();
    final String player2Uid =
        activeMatch?.player2['uid']?.toString() ??
        (player2Raw['uid'] ?? '').toString();
    final String player1DisplayName =
        activeMatch?.player1['displayName']?.toString() ??
        (player1Raw['displayName'] ?? player1Name).toString();
    final String player2DisplayName =
        activeMatch?.player2['displayName']?.toString() ??
        (player2Raw['displayName'] ?? player2Name).toString();
    final bool isRated = raw['rated'] == true;
    final MatchOutcome outcomeForA = player1Score == player2Score
        ? MatchOutcome.draw
        : (player1Score > player2Score ? MatchOutcome.win : MatchOutcome.loss);

    return buildCompeteMatchPreviewResult(
      db: FirebaseDatabase.instance.ref(),
      gameLabel: 'Cornhole',
      player1Uid: player1Uid,
      player1Name: player1DisplayName,
      player1Score: player1Score,
      player2Uid: player2Uid,
      player2Name: player2DisplayName,
      player2Score: player2Score,
      isRated: isRated,
      outcomeForPlayer1: outcomeForA,
      putts: PlayerRatingConfig.ratingPuttsCornhole,
      avgDistanceMeters: _standaloneCornholeDistanceMeters(raw: raw),
      distanceIndex: _sharedDistanceIndex,
    );
  }

  Future<void> _openStandaloneResultPreview() async {
    final CompeteMatchResultAction? action = await _standaloneResultFlow
        .openPreview(
          state: this,
          updateState: _updateStandaloneResultFlowState,
          canOpenPreview:
              widget.standaloneMode &&
              _standaloneMatchRef != null &&
              matchFinished &&
              !(activeMatch?.finished ?? false),
          buildPreview: _buildStandaloneResultPreview,
          onCompleteMatch: _saveStandaloneMatchAndLoadResult,
          loadErrorMessage: 'Unable to load the match summary.',
        );

    if (action != null) {
      await _handleStandaloneResultAction(action);
    }
  }

  Future<void> _handleStandaloneResultAction(
    CompeteMatchResultAction action,
  ) async {
    if (!mounted) return;

    switch (action) {
      case CompeteMatchResultAction.editScore:
        final StandaloneMatchFinalizer? finalizer = _standaloneFinalizer;
        if (widget.standaloneMode && finalizer != null) {
          final Map<dynamic, dynamic> raw = await finalizer.loadMatchRaw();
          if (finalizer.finalizationComplete(raw) ||
              finalizer.finalizationStatus(raw) == 'completed' ||
              raw['finished'] == true) {
            _standaloneResultFlow.didAutoOpenFinalizedResult = true;
            await _openStandaloneFinalizedResult(
              fallbackResult: CompeteMatchResultData.fromMatchMap(raw: raw),
            );
            return;
          }
        }
        _standaloneResultFlow.suppressAutoPreview = true;
        _resumeEditingFinishedMatch();
        await _updateMatchInFirebase(editingScore: true, syncLocalState: false);
        return;
      case CompeteMatchResultAction.done:
        Navigator.of(context).maybePop();
        return;
      case CompeteMatchResultAction.newMatch:
        final NewMatchPrefill prefill = await _buildNewMatchPrefill();
        if (!mounted) return;
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(builder: (_) => NewMatchScreen(prefill: prefill)),
        );
        return;
      case CompeteMatchResultAction.playAgain:
        await _startStandaloneReplayMatch();
        return;
    }
  }

  /// Carries this match's setup into the new match screen.
  ///
  /// [_standaloneReplayPlayers] already reports the sides from the viewer's
  /// point of view, so the viewer is the challenger here and the factory's own
  /// swap is a no-op.
  Future<NewMatchPrefill> _buildNewMatchPrefill() async {
    final players = _standaloneReplayPlayers();
    final DataSnapshot? ratedSnapshot =
        widget.standaloneMode && _standaloneMatchRef != null
        ? await _standaloneMatchRef!.child('rated').get()
        : null;
    final int distanceIndex =
        widget.standaloneDistanceIndex ?? _ep.activeEvent?.dstIndex ?? 0;

    return NewMatchPrefill.fromViewer(
      formatType: MatchFormatRegistry.cornhole,
      settingMode: MatchSettingMode.of(
        isHandicap: _isHandicapFromData,
        isRated: ratedSnapshot?.value == true,
      ),
      viewerUid: players.challengerUid,
      player1Uid: players.challengerUid,
      player1Name: players.challengerName,
      player2Uid: players.opponentUid,
      player2Name: players.opponentName,
      distanceIndex: distanceIndex,
      player1DistanceIndex: _distanceIndexForReplayUid(
        players.challengerUid,
        fallbackDistanceIndex: distanceIndex,
      ),
      player2DistanceIndex: _distanceIndexForReplayUid(
        players.opponentUid,
        fallbackDistanceIndex: distanceIndex,
      ),
    );
  }

  ({
    String challengerUid,
    String challengerName,
    String opponentUid,
    String opponentName,
  })
  _standaloneReplayPlayers() {
    final String currentUid = uid;
    final String activePlayer1Uid =
        activeMatch?.player1['uid']?.toString() ?? '';
    final String activePlayer2Uid =
        activeMatch?.player2['uid']?.toString() ?? '';
    final String activePlayer1Name =
        activeMatch?.player1['displayName']?.toString() ?? player1Name;
    final String activePlayer2Name =
        activeMatch?.player2['displayName']?.toString() ?? player2Name;

    if (currentUid.isNotEmpty && currentUid == activePlayer2Uid) {
      return (
        challengerUid: activePlayer2Uid,
        challengerName: activePlayer2Name,
        opponentUid: activePlayer1Uid,
        opponentName: activePlayer1Name,
      );
    }
    return (
      challengerUid: activePlayer1Uid,
      challengerName: activePlayer1Name,
      opponentUid: activePlayer2Uid,
      opponentName: activePlayer2Name,
    );
  }

  Future<void> _startStandaloneReplayMatch() async {
    final ({
      String challengerUid,
      String challengerName,
      String opponentUid,
      String opponentName,
    })
    players = _standaloneReplayPlayers();
    if (players.challengerUid.isEmpty || players.opponentUid.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: AppText.bodySmall('Unable to start replay match.')),
      );
      return;
    }

    final DataSnapshot? ratedSnapshot =
        widget.standaloneMode && _standaloneMatchRef != null
        ? await _standaloneMatchRef!.child('rated').get()
        : null;
    final bool isRated = ratedSnapshot?.value == true;

    final DatabaseReference matchRef = FirebaseDatabase.instance
        .ref('_competeMatches/matches')
        .push();
    final String matchId =
        matchRef.key ?? DateTime.now().millisecondsSinceEpoch.toString();
    final String starterUid = math.Random().nextBool()
        ? players.challengerUid
        : players.opponentUid;
    final int distanceIndex =
        widget.standaloneDistanceIndex ?? _ep.activeEvent?.dstIndex ?? 0;
    final int replayPlayer1DistanceIndex = _distanceIndexForReplayUid(
      players.challengerUid,
      fallbackDistanceIndex: distanceIndex,
    );
    final int replayPlayer2DistanceIndex = _distanceIndexForReplayUid(
      players.opponentUid,
      fallbackDistanceIndex: distanceIndex,
    );
    final int pointsToWin = widget.standalonePointsToWin ?? maxPoints;

    final Map<String, dynamic> matchPayload = {
      'id': matchId,
      'shortId': matchId,
      'type': 'cornhole',
      'context': 'standalone',
      'createdBy': players.challengerUid,
      'createdAt': ServerValue.timestamp,
      'updatedAt': ServerValue.timestamp,
      'status': 'active',
      'rated': isRated,
      'starterUid': starterUid,
      'distanceIndex': distanceIndex,
      'player1DistanceIndex': replayPlayer1DistanceIndex,
      'player2DistanceIndex': replayPlayer2DistanceIndex,
      'pointsToWin': pointsToWin,
      if (_isHandicapFromData) 'handicap': true,
      'started': true,
      'finished': false,
      'player1': {
        'uid': players.challengerUid,
        'displayName': players.challengerName,
        'sequences': <dynamic>[],
        'score': 0,
        'winner': false,
      },
      'player2': {
        'uid': players.opponentUid,
        'displayName': players.opponentName,
        'sequences': <dynamic>[],
        'score': 0,
        'winner': false,
      },
    };

    await matchRef.set(matchPayload);
    await CompeteMatchService.upsertMatchesDataForUsers(
      db: FirebaseDatabase.instance.ref(),
      matchId: matchId,
      challengeId: '',
      type: 'cornhole',
      status: 'active',
      challengerUid: players.challengerUid,
      challengerName: players.challengerName,
      opponentUid: players.opponentUid,
      opponentName: players.opponentName,
      started: true,
      finished: false,
      player1Score: 0,
      player2Score: 0,
      distanceIndex: distanceIndex,
      player1DistanceIndex: replayPlayer1DistanceIndex,
      player2DistanceIndex: replayPlayer2DistanceIndex,
      rated: isRated,
      handicap: _isHandicapFromData ? true : null,
    );

    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => CornholeRegisterScore(
          match: CornholeMatch.fromJson(matchPayload),
          roundIndex: 0,
          standaloneMode: true,
          standaloneMatchRef: matchRef,
          standaloneDistanceIndex: distanceIndex,
          standalonePointsToWin: pointsToWin,
          standaloneHandicap: _isHandicapFromData,
          standalonePlayer1DistanceIndex: replayPlayer1DistanceIndex,
          standalonePlayer2DistanceIndex: replayPlayer2DistanceIndex,
        ),
      ),
    );
  }

  int _distanceIndexForReplayUid(
    String playerUid, {
    required int fallbackDistanceIndex,
  }) {
    final String activePlayer1Uid =
        activeMatch?.player1['uid']?.toString() ?? '';
    final String activePlayer2Uid =
        activeMatch?.player2['uid']?.toString() ?? '';
    if (playerUid.isNotEmpty && playerUid == activePlayer1Uid) {
      return _p1DistanceIdx ?? fallbackDistanceIndex;
    }
    if (playerUid.isNotEmpty && playerUid == activePlayer2Uid) {
      return _p2DistanceIdx ?? fallbackDistanceIndex;
    }
    return fallbackDistanceIndex;
  }

  Future<CompeteMatchResultData?> _saveStandaloneMatchAndLoadResult() async {
    if (!widget.standaloneMode || _standaloneMatchRef == null || isLoading) {
      return null;
    }

    final Map<dynamic, dynamic> raw = await _loadStandaloneMatchRaw();
    if (!_standaloneHasDefinedTerminalOutcome(raw: raw)) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: AppText.bodySmall(
              'Match can only be saved when a valid outcome is defined.',
            ),
          ),
        );
      }
      unawaited(_standaloneResultFlow.dismissDialogIfNeeded(state: this));
      return null;
    }

    setState(() {
      isLoading = true;
    });
    _isHandlingStandaloneFinish = true;

    try {
      final CompeteMatchResultData? savedResult =
          await _ensureStandaloneMatchFinalized(persistCurrentState: true);
      if (savedResult != null) {
        _standaloneResultFlow.didAutoOpenFinalizedResult = true;
        return savedResult;
      }
      return (await _buildStandaloneResultPreview()).copyWith(
        isFinalized: true,
      );
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to finish match: $error')),
        );
      }
      return null;
    } finally {
      if (!_standaloneResultFlow.didAutoOpenFinalizedResult) {
        _isHandlingStandaloneFinish = false;
      }
      if (mounted) {
        setState(() {
          isLoading = false;
        });
      }
    }
  }

  double _standaloneCornholeDistanceMeters({Map<dynamic, dynamic>? raw}) {
    final double? stored = (raw?['distanceMeters'] as num?)?.toDouble();
    if (stored != null && stored > 0) {
      return stored;
    }
    final SettingsProvider settings = Provider.of<SettingsProvider>(
      context,
      listen: false,
    );
    final int idx =
        (widget.standaloneDistanceIndex != null &&
            widget.standaloneDistanceIndex! >= 0 &&
            widget.standaloneDistanceIndex! < settings.meterDstFull.length)
        ? widget.standaloneDistanceIndex!
        : 0;
    return settings.meterDistanceForFullIndex(idx);
  }

  String _distanceLabelForIndex(int idx) {
    if (dst.isEmpty) return '-';
    return dst[idx.clamp(0, dst.length - 1)] ?? '-';
  }

  int get _sharedDistanceIndex =>
      widget.standaloneDistanceIndex ?? _ep.activeEvent?.dstIndex ?? 0;

  String _player1DistanceLabel() =>
      _distanceLabelForIndex(_p1DistanceIdx ?? _sharedDistanceIndex);

  String _player2DistanceLabel() =>
      _distanceLabelForIndex(_p2DistanceIdx ?? _sharedDistanceIndex);

  bool get _leagueCornholeRatingEnabled =>
      !widget.standaloneMode &&
      (_ep.activeEvent?.ratingEnabled ?? false) &&
      !_isDoublesMatch &&
      _isRealRatingPlayer(activeMatch?.player1['uid']?.toString() ?? '') &&
      _isRealRatingPlayer(activeMatch?.player2['uid']?.toString() ?? '');

  bool _isRealRatingPlayer(String uid) =>
      uid.isNotEmpty && uid != 'BYE' && !uid.startsWith('dummy_');

  double _leagueCornholeDistanceMeters() {
    final SettingsProvider settings = Provider.of<SettingsProvider>(
      context,
      listen: false,
    );
    final int idx = _ep.activeEvent?.dstIndex ?? 0;
    return settings.meterDistanceForFullIndex(idx);
  }

  Future<CompeteMatchResultData> _buildLeagueCornholeRatingPreview() {
    final String player1Uid = activeMatch?.player1['uid']?.toString() ?? '';
    final String player2Uid = activeMatch?.player2['uid']?.toString() ?? '';
    final MatchOutcome outcomeForPlayer1 = player1Score == player2Score
        ? MatchOutcome.draw
        : (player1Score > player2Score ? MatchOutcome.win : MatchOutcome.loss);

    return buildCompeteMatchPreviewResult(
      db: FirebaseDatabase.instance.ref(),
      gameLabel: 'Cornhole',
      player1Uid: player1Uid,
      player1Name: player1Name,
      player1Score: player1Score,
      player2Uid: player2Uid,
      player2Name: player2Name,
      player2Score: player2Score,
      isRated: true,
      outcomeForPlayer1: outcomeForPlayer1,
      putts: PlayerRatingConfig.ratingPuttsCornhole,
      avgDistanceMeters: _leagueCornholeDistanceMeters(),
      distanceIndex: _sharedDistanceIndex,
    );
  }

  Future<CompeteMatchResultData> _leagueRatingPreviewFutureForCurrentMatch() {
    final String key = [
      activeMatch?.id?.toString() ?? '',
      activeMatch?.player1['uid']?.toString() ?? '',
      activeMatch?.player2['uid']?.toString() ?? '',
      player1Score,
      player2Score,
      _ep.activeEvent?.dstIndex ?? 0,
    ].join('|');
    if (_leagueRatingPreviewFuture == null || _leagueRatingPreviewKey != key) {
      _leagueRatingPreviewKey = key;
      _leagueRatingPreviewFuture = _buildLeagueCornholeRatingPreview();
    }
    return _leagueRatingPreviewFuture!;
  }

  Future<void> _finishLeagueMatch() async {
    if (isLoading) return;
    _finishPressed = true;
    setState(() {
      isLoading = true;
    });

    bool matchPersisted = false;
    try {
      // Not saved: the reason is on screen, and Finish can be pressed again.
      if (!await _updateMatchInFirebase(finished: true)) return;
      matchPersisted = true;
      if (mounted) {
        setState(() {
          matchFinished = true;
          gameInit = 2;
          activeMatch?.finished = true;
          activeMatch?.editingScore = false;
        });
      }
      if (!mounted) return;

      if (_ep.eventRef != null) {
        // Runs beside the statistics, which must not wait for it.
        final Future<void> movingOn = _ep
            .syncBracketProgressionFromMatches()
            .timeout(_saveTimeout)
            .catchError((Object e) => _bp('winner not moved on: $e'));
        final int roundIndex = _currentMatchRoundIndex();
        final String? uid1 = activeMatch?.player1['uid'] as String?;
        final String? uid2 = activeMatch?.player2['uid'] as String?;

        if (uid2 == 'BYE') return;

        final map = _uidToPlayerMap;
        final List<LeaguePlayer> targets = [];
        if (_isDoublesMatch) {
          for (final member in [..._team1Members, ..._team2Members]) {
            final String? mUid = member['uid']?.toString();
            final LeaguePlayer? p = mUid != null ? map[mUid] : null;
            if (p != null) targets.add(p);
          }
        } else {
          final p1 = uid1 != null ? map[uid1] : null;
          final p2 = uid2 != null ? map[uid2] : null;
          if (p1 != null) targets.add(p1);
          if (p2 != null) targets.add(p2);
        }

        if (targets.isNotEmpty) {
          final RoundSaveResult result = await _ep
              .finishAndSaveRoundsForPlayers(targets, context, roundIndex);
          if (result.notSaved.isNotEmpty) {
            // Stay here so Finish can be pressed again.
            matchPersisted = false;
            if (mounted) {
              showErrorSnackbar(
                'Not all statistics were saved',
                'Check your connection and press Finish again. '
                    'Missing: ${result.notSaved.join(', ')}',
                context,
              );
            }
          }
        }
        await movingOn;
      }
    } catch (e) {
      _bp('finishGame error: $e');
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Failed to finish match: $e')));
      }
    } finally {
      if (mounted) {
        setState(() => isLoading = false);
        if (matchPersisted) {
          Navigator.of(context).pop();
        }
      }
    }
  }

  Widget? _buildLeagueRatingFinishContent() {
    if (!_leagueCornholeRatingEnabled) {
      return null;
    }

    return FutureBuilder<CompeteMatchResultData>(
      future: _leagueRatingPreviewFutureForCurrentMatch(),
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return Column(
            children: [
              const CircularProgressIndicator.adaptive(),
              const VerticalGap.small(),
              AppText.bodySmall('Loading rating changes'),
            ],
          );
        }

        final CompeteMatchResultData? result = snapshot.data;
        if (result == null) {
          return AppText.bodySmall(
            'Rating changes could not be previewed, but saving will still try to apply the rating update.',
            color: context.appColors.textMuted,
            textAlign: TextAlign.center,
          );
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AppText.bodySmall(
              'This rated match will update player ratings when saved.',
              textAlign: TextAlign.center,
            ),
            const VerticalGap.small(),
            _RatingPreviewRow(player: result.player1),
            const VerticalGap.tiny(),
            _RatingPreviewRow(player: result.player2),
            if (!result.hasAnyRatingData) ...[
              const VerticalGap.tiny(),
              AppText.label(
                'Rating changes could not be previewed, but saving will still try to apply the rating update.',
                color: context.appColors.textMuted,
                textAlign: TextAlign.center,
              ),
            ],
          ],
        );
      },
    );
  }

  void _deleteSetAnimated(int index) {
    if (matchFinished || isLoading) return;
    if (index < 0 || index >= _sets.length) return;
    if (index != _sets.length - 1 || index == 0) {
      return; // only last, never first
    }

    setState(() {
      _pendingDeleteIndex =
          index; // triggers AnimatedSwitcher to play out animation
    });
    Future.delayed(const Duration(milliseconds: 220), () {
      if (!mounted) return;
      if (_pendingDeleteIndex == index) {
        _applyDelete(index);
      }
    });
  }

  void _applyDelete(int index) {
    if (matchFinished || isLoading) return;
    if (index < 0 || index >= _sets.length) return;
    if (index != _sets.length - 1 || index == 0) return;
    _pendingDeleteIndex = null;
    setState(() {
      _updatingSetIndex = null;
      _updatingPlayerKey = null;

      // Remove the set card entirely
      _sets.removeAt(index);

      activeMatch!.finished = false;
      matchFinished = false;
      gameInit = 1;
      winnerKey = '';

      _calculateScores();
      _normalizeSetsAfterDelete(); // trim tail without appending
      _refreshStarters();

      // Move focus to the previous set (or 0 if none)
      selectedSequenceIndex = math.max(
        0,
        math.min(index - 1, _sets.length - 1),
      );
      _setActivePlayerForIndex(selectedSequenceIndex);
    });

    _jumpToSelectedSet(); // ensure controller snaps to the new index immediately

    unawaited(_saveTakenBack());

    WidgetsBinding.instance.addPostFrameCallback(
      (_) => _moveToSetPage(selectedSequenceIndex),
    );
  }

  Widget _buildScoreboard() {
    int leftScore = player1Score;
    int rightScore = player2Score;

    // Decide progress bar colors based on who is leading
    Color leftBarColor;
    Color rightBarColor;
    if (leftScore > rightScore) {
      leftBarColor = context.appColors.success; // left/Player1 leads
      rightBarColor = context.appColors.error.withValues(alpha: 0.85);
    } else if (rightScore > leftScore) {
      leftBarColor = context.appColors.error.withValues(alpha: 0.85);
      rightBarColor = context.appColors.success; // right/Player2 leads
    } else {
      final tieColor = context.gameColors.stormputt;
      leftBarColor = tieColor; // tie
      rightBarColor = tieColor;
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
      child: SideProgressFrame(
        playerScore: leftScore,
        opponentScore: rightScore,
        playerColor: leftBarColor,
        opponentColor: rightBarColor,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      BouncyScore(
                        score: leftScore,
                        style: context.appText.heading2.copyWith(
                          color: context.gameColors.cornholeAccent,
                          fontSize: 48,
                        ),
                      ),
                      _nameBlock('player1'),
                      const VerticalGap.tiny(),
                      _playerHitSummary(
                        hits: _totalHitsForPlayer('player1'),
                        attempts: _totalAttemptsForPlayer('player1'),
                      ),
                    ],
                  ),
                ),
                // Same style and line box as the scores, pinned to their row,
                // so the dash sits level with the middle of the digits however
                // tall the name block below becomes.
                Text(
                  '-',
                  style: context.appText.heading2.copyWith(
                    color: context.gameColors.cornholeAccent,
                    fontSize: 48,
                  ),
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      BouncyScore(
                        score: rightScore,
                        style: context.appText.heading2.copyWith(
                          color: context.gameColors.cornholeAccent,
                          fontSize: 48,
                        ),
                      ),
                      _nameBlock('player2'),
                      const VerticalGap.tiny(),
                      _playerHitSummary(
                        hits: _totalHitsForPlayer('player2'),
                        attempts: _totalAttemptsForPlayer('player2'),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  /// A side's name lines, padded to the height of the taller side so a one
  /// line name sits centred in the space of a two line one and the scores and
  /// hit summaries either side stay level.
  Widget _nameBlock(String playerKey) {
    final List<String> lines = _nameLines(playerKey);
    final int rows = math.max(
      lines.length,
      _nameLines(playerKey == 'player1' ? 'player2' : 'player1').length,
    );
    Widget line(String text, {bool hidden = false}) {
      final Widget t = AppText.body(
        text,
        textAlign: TextAlign.center,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        fontWeight: FontWeight.bold,
      );
      return hidden ? Opacity(opacity: 0, child: t) : t;
    }

    final Widget names = Column(
      mainAxisSize: MainAxisSize.min,
      children: [for (final String l in lines) line(l)],
    );
    if (rows == lines.length) return names;
    return Stack(
      alignment: Alignment.center,
      children: [
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [for (int i = 0; i < rows; i++) line(' ', hidden: true)],
        ),
        names,
      ],
    );
  }

  /// The lines a side's name is shown over under the score: a team with no
  /// name of its own is its two players, one per line, instead of a single
  /// "A / B" or "A & B" line. A named team and a single player stay on one.
  List<String> _nameLines(String playerKey) {
    final String name = playerKey == 'player1' ? player1Name : player2Name;
    if (!_isDoubles) return <String>[name];
    final Map<String, dynamic>? side = playerKey == 'player1'
        ? activeMatch?.player1
        : activeMatch?.player2;
    final String sideUid = side?['uid']?.toString() ?? '';
    final String pairId = _ep.pairIdForUid(sideUid) ?? sideUid;
    final bool named =
        !_ep.isFloatingTeams && _ep.pairNameForId(pairId) != null;
    if (named) return <String>[name];
    final List<String> parts = name
        .split(RegExp(r'\s[&/]\s'))
        .map((n) => n.trim())
        .where((n) => n.isNotEmpty)
        .toList();
    return parts.isEmpty ? <String>[name] : parts;
  }

  Color _setIndicatorColor(_CornholeSetState set) {
    if (set.player1Hits == null || set.player2Hits == null) {
      return context.appColors.surface;
    }
    return context.appColors.success;
  }

  void _onIndicatorTap(int index) {
    if (index < 0 || index >= _sets.length) return;
    setState(() {
      selectedSequenceIndex = index;
      _setActivePlayerForIndex(index);
    });
    _jumpToSelectedSet(animated: true);
  }

  Color _indicatorTextColor(Color background) {
    final brightness = ThemeData.estimateBrightnessForColor(background);
    return brightness == Brightness.dark ? Colors.white : Colors.black;
  }

  Widget _buildSetIndicators() {
    if (_sets.isEmpty) {
      return const SizedBox.shrink();
    }

    final controller = ScrollController();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!controller.hasClients) return;
      final width = MediaQuery.of(context).size.width;
      const itemWidth = 40.0;
      const spacing = 4.0;
      const leftPadding = 8.0;
      final itemCenter =
          leftPadding +
          selectedSequenceIndex * (itemWidth + spacing) +
          itemWidth / 2;
      double targetOffset = itemCenter - width / 2;
      targetOffset = targetOffset.clamp(
        0.0,
        controller.position.maxScrollExtent,
      );
      controller.jumpTo(targetOffset);
    });

    final int? maxSets = _configuredMaxSets();

    return SizedBox(
      height: 48,
      child: Row(
        children: [
          Expanded(
            child: ListView.separated(
              controller: controller,
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 8),
              itemCount: _sets.length,
              separatorBuilder: (_, _) => const HorizontalGap.tiny(),
              itemBuilder: (context, i) {
                final set = _sets[i];
                final bool isActive = i == selectedSequenceIndex;
                final color = isActive
                    ? context.appColors.primary
                    : _setIndicatorColor(set);
                final textColor = _indicatorTextColor(color);
                final int lastIndex = _sets.length - 1;
                final double scale = i == selectedSequenceIndex
                    ? 1.1
                    : (i == lastIndex ? 1.0 : 0.85 + 0.15 * (i / lastIndex));

                return Transform.scale(
                  scale: scale,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(24),
                    onTap: () => _onIndicatorTap(i),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      curve: Curves.easeOut,
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: color,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: i == selectedSequenceIndex
                              ? context.appColors.textPrimary
                              : Colors.transparent,
                          width: 4,
                        ),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        '${i + 1}',
                        style: context.appText.body
                            .copyWith(fontWeight: FontWeight.bold)
                            .copyWith(color: textColor),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          if (maxSets != null)
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: AppText.bodySmall(
                '/ $maxSets sets',
                color: context.appColors.textMuted,
                fontWeight: FontWeight.w600,
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildSequencesList() {
    final int itemCount = _sets.length;
    final bool showSetSideNames = _isDoublesMatch;
    final int safeIndex = itemCount == 0
        ? 0
        : math.max(0, math.min(selectedSequenceIndex, itemCount - 1));
    _currentSetPage = safeIndex;

    _measureSetCardHeight();

    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      mainAxisSize: MainAxisSize.min,
      children: [
        Center(
          child: Stack(
            children: [
              SizedBox(
                height: _setCardHeight ?? 220,
                child: PageView.builder(
                  // Keep the PageView stateful between rebuilds so it doesn't jump back to Set 1.
                  controller: _setsController,
                  padEnds: true,
                  onPageChanged: (i) {
                    _currentSetPage = i;
                    if (i < itemCount) {
                      setState(() {
                        selectedSequenceIndex = i;
                        _setActivePlayerForIndex(i);
                      });
                    }
                  },
                  itemCount: itemCount,
                  itemBuilder: (context, index) {
                    final _CornholeSetState set = _sets[index];
                    const leftKey = 'player1';
                    const rightKey = 'player2';
                    final bool isPendingDelete = _pendingDeleteIndex == index;

                    final leftActive =
                        selectedPlayerKey == leftKey &&
                        selectedSequenceIndex == index &&
                        !matchFinished;
                    final rightActive =
                        selectedPlayerKey == rightKey &&
                        selectedSequenceIndex == index &&
                        !matchFinished;

                    // Delete is allowed only on the latest set (by index) and never on set 1
                    final bool canRemove =
                        !matchFinished &&
                        index == _sets.length - 1 &&
                        index > 0;
                    return AnimatedBuilder(
                      animation: _setsController,
                      builder: (context, child) {
                        double page;
                        final hasOne =
                            _setsController.hasClients &&
                            _setsController.positions.length == 1;
                        if (hasOne && _setsController.position.haveDimensions) {
                          page =
                              _setsController.page ??
                              _currentSetPage.toDouble();
                        } else {
                          page = _currentSetPage.toDouble();
                        }
                        final rel = (index - page).abs();
                        final scale = 0.9 + 0.1 * (1 - rel).clamp(0.0, 1.0);
                        return Transform.scale(scale: scale, child: child);
                      },
                      child: AnimatedSwitcher(
                        duration: const Duration(milliseconds: 220),
                        switchInCurve: Curves.easeOutCubic,
                        switchOutCurve: Curves.easeInCubic,
                        transitionBuilder: (child, animation) {
                          return FadeTransition(
                            opacity: animation,
                            child: ScaleTransition(
                              scale: Tween<double>(
                                begin: 1.0,
                                end: 0.92,
                              ).animate(animation),
                              child: child,
                            ),
                          );
                        },
                        child: isPendingDelete
                            ? const SizedBox.shrink(key: ValueKey('deleted'))
                            : LeagueSetCard(
                                key: ObjectKey(set),
                                index: index,
                                leftName: _nameForSetSide(leftKey, index),
                                rightName: _nameForSetSide(rightKey, index),
                                leftHits: set.player1Hits,
                                rightHits: set.player2Hits,
                                leftActive: leftActive,
                                rightActive: rightActive,
                                leftStarter: set.starterKey == leftKey,
                                rightStarter: set.starterKey == rightKey,
                                onTapLeft: () => _onInkwellTap(index, leftKey),
                                onTapRight: () =>
                                    _onInkwellTap(index, rightKey),
                                isUpdatingLeft: _isSetUpdating(index, leftKey),
                                isUpdatingRight: _isSetUpdating(
                                  index,
                                  rightKey,
                                ),
                                showRemoveButton: canRemove,
                                removeEnabled:
                                    canRemove &&
                                    !isLoading &&
                                    _pendingDeleteIndex == null,
                                onRemove: canRemove
                                    ? () => _deleteSetAnimated(index)
                                    : null,
                                leftDistanceLabel: _player1DistanceLabel(),
                                rightDistanceLabel: _player2DistanceLabel(),
                                showSideNames: showSetSideNames,
                              ),
                      ),
                    );
                  },
                ),
              ),
              Offstage(
                offstage: true,
                child: Material(
                  child: LeagueSetCard(
                    key: _setProbeKey,
                    index: 0,
                    leftName: player1Name,
                    rightName: player2Name,
                    leftHits: 2,
                    rightHits: 2,
                    leftActive: true,
                    rightActive: true,
                    leftStarter: true,
                    rightStarter: false,
                    onTapLeft: () {},
                    onTapRight: () {},
                    showRemoveButton: false,
                    leftDistanceLabel: _player1DistanceLabel(),
                    rightDistanceLabel: _player2DistanceLabel(),
                    showSideNames: showSetSideNames,
                  ),
                ),
              ),
            ],
          ),
        ),
        _buildSetIndicators(),
      ],
    );
  }

  /// How the saved match changed the ratings. The phone that saved it stores
  /// them a moment after the match.
  List<Widget> _savedRatingRows() {
    final Map<String, dynamic>? summary = activeMatch?.ratingSummary;
    if (summary == null) {
      return <Widget>[
        AppText.bodySmall(
          'Rating changes show here when they are ready.',
          color: context.appColors.textMuted,
          textAlign: TextAlign.center,
        ),
      ];
    }
    return <Widget>[
      for (final (String key, String name, int score) in [
        ('player1', player1Name, player1Score),
        ('player2', player2Name, player2Score),
      ])
        _RatingPreviewRow(
          player: CompeteMatchPlayerResult(
            uid: '',
            displayName: name,
            score: score,
            isWinner: winnerKey == key,
            ratingChange: CompeteMatchPlayerRatingChange.fromMap(
              _sideMap(summary[key]),
            ),
          ),
        ),
    ];
  }

  Widget _buildSavedByOther() {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8.0, right: 16, left: 16),
      child: Container(
        width: double.infinity,
        padding: context.appDimensions.paddingCard,
        decoration: BoxDecoration(
          color: context.appColors.surface,
          borderRadius: BorderRadius.circular(
            context.appDimensions.radiusSheet,
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            AppText.body('The match is saved', textAlign: TextAlign.center),
            if (_leagueCornholeRatingEnabled) ...[
              const VerticalGap.medium(),
              ..._savedRatingRows(),
            ],
            const VerticalGap.large(),
            SizedBox(
              width: double.infinity,
              child: AppButton.primary(
                label: 'Done',
                onPressed: () => Navigator.of(context).maybePop(),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildScoreButtons() {
    if (widget.standaloneMode && _standaloneResultFlow.isPreparingPreview) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 8.0, right: 16, left: 16),
        child: Container(
          padding: context.appDimensions.paddingCard,
          decoration: BoxDecoration(
            color: context.appColors.surface,
            borderRadius: BorderRadius.circular(
              context.appDimensions.radiusSheet,
            ),
          ),
          child: const Center(child: CircularProgressIndicator.adaptive()),
        ),
      );
    }
    if (widget.standaloneMode && matchFinished) {
      return const SizedBox.shrink();
    }
    if (_confirmedElsewhere) return _buildSavedByOther();
    return Padding(
      padding: const EdgeInsets.only(bottom: 8.0, right: 16, left: 16),
      child: ScoreButtons(
        finishGame: () async {
          if (widget.standaloneMode) {
            await _openStandaloneResultPreview();
            return;
          }
          await _finishLeagueMatch();
        },
        childAspectRatio: 5,
        crossAxisCount: 1,
        finishedInit: _finishedGameInit,
        gameInit: gameInit,
        goBack: _canGoBack ? _goBack : null,
        isLoading: isLoading,
        itemCount: 1,
        maxHits: '2',
        finishContent: _buildLeagueRatingFinishContent(),
        setScore: _enterScore,
        updateTags: () {},
      ),
    );
  }

  @override
  void dispose() {
    _matchSubscription?.cancel();
    _setsController.dispose();
    super.dispose();
  }

  /// "Match N, RX", naming the match the way its results card does: by short
  /// id where it has one, otherwise by number.
  String _eventMatchTitle() {
    final String round = 'R${_currentMatchRoundIndex() + 1}';
    final String shortId = activeMatch?.shortId?.trim() ?? '';
    final int? number = activeMatch?.number;
    final String? match = shortId.isNotEmpty
        ? shortId
        : (number != null ? '$number' : null);
    return match == null
        ? 'Round ${_currentMatchRoundIndex() + 1}'
        : 'Match $match, $round';
  }

  @override
  Widget build(BuildContext context) {
    maxPoints =
        widget.standalonePointsToWin ?? _ep.activeEvent?.pointsToWin ?? 11;
    final String subtitleText = _drawsAllowed
        ? 'First to $maxPoints wins, level is a draw'
        : 'First to $maxPoints wins';
    return Scaffold(
      appBar: AppBar(
        title: Column(
          children: [
            AppText.heading2(
              widget.standaloneMode ? 'Cornhole match' : _eventMatchTitle(),
            ),
            Text(
              subtitleText,
              style: context.appText.body
                  .copyWith(fontWeight: FontWeight.bold)
                  .copyWith(color: context.gameColors.cornholeAccent),
            ),
          ],
        ),
        centerTitle: true,
        actions: [
          if (_isAdmin && !(activeMatch?.finished ?? false))
            IconButton(
              tooltip: 'Cancel / walkover',
              icon: Icon(
                Icons.cancel_outlined,
                color: context.appColors.textPrimary,
              ),
              onPressed: () {
                final String p1Name =
                    activeMatch?.player1['displayName']?.toString() ??
                    'Player 1';
                final String p2Name =
                    activeMatch?.player2['displayName']?.toString() ??
                    'Player 2';
                final bool suddenDeathOn = activeMatch?.suddenDeath == true;
                showDialog(
                  context: context,
                  builder: (ctx) => AlertDialog(
                    title: AppText.body(
                      'Cancel Match',
                      fontWeight: FontWeight.bold,
                    ),
                    content: AppText.bodySmall(
                      'Set the match outcome.',
                      textAlign: TextAlign.center,
                    ),
                    actions: [
                      TextButton(
                        onPressed: () {
                          setState(() {
                            matchFinished = false;
                            gameInit = 1;
                            isLoading = false;
                          });
                          Navigator.of(ctx).pop();
                        },
                        child: AppText.bodySmall('Keep match'),
                      ),
                      TextButton(
                        onPressed: suddenDeathOn
                            ? null
                            : () async {
                                Navigator.of(ctx).pop();
                                await _setSuddenDeath(true);
                              },
                        child: AppText.bodySmall(
                          suddenDeathOn
                              ? 'Sudden death enabled'
                              : 'Force sudden death',
                          color: suddenDeathOn
                              ? context.appColors.textMuted
                              : null,
                        ),
                      ),
                      TextButton(
                        onPressed: () async {
                          Navigator.of(ctx).pop();
                          await _awardMatchOutcome(null);
                        },
                        child: AppText.bodySmall('Cancel (0–0, no winner)'),
                      ),
                      TextButton(
                        onPressed: () async {
                          Navigator.of(ctx).pop();
                          await _awardMatchOutcome('player1');
                        },
                        child: AppText.bodySmall('Walkover to $p1Name'),
                      ),
                      TextButton(
                        onPressed: () async {
                          Navigator.of(ctx).pop();
                          await _awardMatchOutcome('player2');
                        },
                        child: AppText.bodySmall('Walkover to $p2Name'),
                      ),
                    ],
                  ),
                );
              },
            ),
        ],
      ),
      body: (!_isMatchDataInitialized || activeMatch == null)
          ? const Center(child: CircularProgressIndicator.adaptive())
          : Column(
              children: [
                _buildScoreboard(),
                _buildSequencesList(),
                Expanded(child: _buildScoreButtons()),
              ],
            ),
    );
  }
}
