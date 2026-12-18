import 'dart:async';
import 'dart:math' as math;

import 'package:dgputt/components/games/cornhole/bouncy_score.dart';
import 'package:dgputt/components/games/cornhole/side_progress_frame.dart';
import 'package:dgputt/components/games/score_buttons.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/horizontal_gap.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/models/match_rating_audit.dart';
import 'package:dgputt/models/round.dart';
import 'package:dgputt/providers/setting_provider.dart';
import 'package:dgputt/screens/compete/matches/match_guest_setup.dart';
import 'package:dgputt/screens/compete/matches/match_setup_coordinator.dart';
import 'package:dgputt/screens/compete/matches/new_match_screen.dart';
import 'package:dgputt/screens/compete/matches/standalone_match_result_flow.dart';
import 'package:dgputt/screens/compete/matches/widgets/match_start_failure.dart';
import 'package:dgputt/screens/compete/matches/widgets/compete_match_result_screen.dart';
import 'package:dgputt/services/compete/standalone_match_finalizer.dart';
import 'package:dgputt/services/data/save_round.dart';
import 'package:dgputt/services/compete/compete_match_service.dart';
import 'package:dgputt/services/compete/rating/player_rating_config.dart';
import 'package:dgputt/services/compete/rating/player_rating_engine.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

enum _JylyGameMode { normal, long, handicap }

class JylyMatchScreen extends StatefulWidget {
  const JylyMatchScreen({
    super.key,
    this.existingMatchId,
    this.existingChallengeId,
    this.initialGameMode = 'normal',
    this.guestSetup,
  });

  final String? existingMatchId;
  final String? existingChallengeId;
  final String initialGameMode;

  /// When set, the setup view is skipped and the guest match starts directly.
  final MatchGuestSetup? guestSetup;

  @override
  State<JylyMatchScreen> createState() => _JylyMatchScreenState();
}

class _JylyMatchScreenState extends State<JylyMatchScreen> {
  static const int _totalRounds = 20;
  static const int _standardStartDistanceIndex = 5;
  static const int _handicapMinMaxDistanceIndex = 5;
  static const int _handicapMaxDistanceIndex = 11;

  final DatabaseReference _db = FirebaseDatabase.instance.ref();
  late final MatchSetupCoordinator _setup = MatchSetupCoordinator(
    db: _db,
    onChanged: () {
      if (mounted) setState(() {});
    },
  );
  final PageController _setsController = PageController(viewportFraction: 0.88);
  final ScrollController _setIndicatorsController = ScrollController();
  StreamSubscription<DatabaseEvent>? _matchSubscription;

  DatabaseReference get _matchesRef => CompeteMatchService.matchesRef(_db);
  TextEditingController get _dummyOpponentCtrl =>
      _setup.dummyOpponentController;
  String get _player1Uid => _setup.playerUid;
  set _player1Uid(String value) => _setup.playerUid = value;
  String get _player1Name => _setup.playerName;
  set _player1Name(String value) => _setup.playerName = value;
  String get _starterUid => _setup.starterUid;
  set _starterUid(String value) => _setup.starterUid = value;

  StandaloneMatchFinalizer? get _standaloneFinalizer {
    final String? matchId = _matchId;
    if (matchId == null || matchId.isEmpty) {
      return null;
    }
    return StandaloneMatchFinalizer(
      db: _db,
      matchRef: _matchesRef.child(matchId),
      delegate: StandaloneMatchFinalizationDelegate(
        persistCurrentState: _syncMatchRecord,
        buildRoundSaveUpdates: _buildStandaloneJylyRoundSaveUpdates,
        buildRatingRequest: _buildStandaloneJylyRatingRequest,
        buildIndexData: _buildStandaloneJylyIndexData,
        buildCompletionUpdates: _buildStandaloneJylyCompletionUpdates,
        hasDefinedTerminalOutcome: _standaloneHasDefinedTerminalOutcome,
        roundsSavedForAllPlayers: _standaloneSavedRoundsForAllPlayers,
        resolveChallengeId: _resolveStandaloneChallengeId,
      ),
    );
  }

  int _score1 = 0;
  int _score2 = 0;
  int _distanceIndex1 = 5;
  int _distanceIndex2 = 5;
  int _handicapMaxDistanceIndex1 = _handicapMaxDistanceIndex;
  int _handicapMaxDistanceIndex2 = _handicapMaxDistanceIndex;
  int? _hits1;
  int? _hits2;
  String _selectedPlayerKey = 'player1';
  final List<_JylyRoundResult> _history = [];

  bool _matchStarted = false;
  bool _isFinishing = false;
  final StandaloneMatchResultFlowController _standaloneResultFlow =
      StandaloneMatchResultFlowController();
  bool _isRatedMatch = true;
  _JylyGameMode _gameMode = _JylyGameMode.normal;
  String _player2Uid = '';
  String _player2Name = 'Player 2';
  String? _matchId;
  String _challengeId = '';
  int _selectedSetPage = 0;

  void _updateStandaloneResultFlowState(VoidCallback fn) {
    if (!mounted) return;
    setState(fn);
  }

  @override
  void initState() {
    super.initState();
    _bootstrapSetup();
  }

  @override
  void dispose() {
    _matchSubscription?.cancel();
    _setup.dispose();
    _setsController.dispose();
    _setIndicatorsController.dispose();
    super.dispose();
  }

  Future<void> _bootstrapSetup() async {
    _gameMode = switch (widget.initialGameMode) {
      'long' => _JylyGameMode.long,
      'handicap' => _JylyGameMode.handicap,
      _ => _JylyGameMode.normal,
    };
    final MatchGuestSetup? guest = widget.guestSetup;
    // Only a handicap match sets up a per-player max. The other modes hand
    // over the ladder's fixed start index instead, and storing that as a max
    // would both misname it and carry the ladder's floor into the next match's
    // handicap setup as if the player had chosen it.
    if (guest != null && _isHandicapMatch) {
      if (guest.player1DistanceIndex != null) {
        _handicapMaxDistanceIndex1 = _clampHandicapMaxDistanceIndex(
          guest.player1DistanceIndex!,
        );
      }
      if (guest.player2DistanceIndex != null) {
        _handicapMaxDistanceIndex2 = _clampHandicapMaxDistanceIndex(
          guest.player2DistanceIndex!,
        );
      }
    }
    if (_isHandicapMatch) {
      _isRatedMatch = false;
      _distanceIndex1 = _handicapMaxDistanceIndex1;
      _distanceIndex2 = _handicapMaxDistanceIndex2;
    }

    if (guest != null) {
      final bool started = await _setup.bootstrapGuest(
        currentUser: FirebaseAuth.instance.currentUser,
        guestName: guest.guestName,
        startMatch: _startWithDummy,
      );
      if (!started && mounted) showMatchStartFailure(context);
      return;
    }

    final bool hasExistingMatch =
        widget.existingMatchId != null && widget.existingMatchId!.isNotEmpty;
    await _setup.bootstrap(
      currentUser: FirebaseAuth.instance.currentUser,
      loadRecentOpponents: !hasExistingMatch,
      finishLoading: !hasExistingMatch,
    );
    if (!mounted || _player1Uid.isEmpty || !hasExistingMatch) return;
    _challengeId = widget.existingChallengeId ?? '';
    await _loadExistingMatch(widget.existingMatchId!);
  }

  Future<void> _loadExistingMatch(String matchId) async {
    try {
      final DataSnapshot snapshot = await _matchesRef.child(matchId).get();
      if (snapshot.value is Map) {
        final Map<dynamic, dynamic> raw = await _hydrateJylyDistanceFields(
          matchId: matchId,
          raw: Map<dynamic, dynamic>.from(snapshot.value! as Map),
        );
        _applyMatchSnapshot(raw);
        await _matchSubscription?.cancel();
        _matchSubscription = _matchesRef.child(matchId).onValue.listen((event) {
          if (event.snapshot.value is! Map) {
            if (mounted) {
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (!mounted) return;
                Navigator.of(context).maybePop();
              });
            }
            return;
          }
          _applyMatchSnapshot(
            Map<dynamic, dynamic>.from(
              event.snapshot.value! as Map<dynamic, dynamic>,
            ),
          );
        });
      } else if (mounted) {
        showMatchStartFailure(context);
      }
    } catch (_) {
      if (mounted) showMatchStartFailure(context);
    }
  }

  Future<Map<dynamic, dynamic>> _hydrateJylyDistanceFields({
    required String matchId,
    required Map<dynamic, dynamic> raw,
  }) async {
    final String type = (raw['type'] ?? '').toString();
    if (type != 'jyly' && type != 'jylylong') return raw;

    final String rawGameMode = (raw['gameMode'] ?? '').toString();
    final bool matchIsHandicap =
        raw['handicap'] == true || rawGameMode == _JylyGameMode.handicap.name;
    final bool hasPlayerDistanceFields =
        CompeteMatchService.intFromRaw(raw['player1DistanceIndex']) != null &&
        CompeteMatchService.intFromRaw(raw['player2DistanceIndex']) != null;
    final Map<dynamic, dynamic> rawPlayer1 = raw['player1'] is Map
        ? Map<dynamic, dynamic>.from(raw['player1'] as Map)
        : <dynamic, dynamic>{};
    final Map<dynamic, dynamic> rawPlayer2 = raw['player2'] is Map
        ? Map<dynamic, dynamic>.from(raw['player2'] as Map)
        : <dynamic, dynamic>{};
    final bool hasPlayerMaxFields =
        CompeteMatchService.intFromRaw(rawPlayer1['maxDistanceIndex']) !=
            null &&
        CompeteMatchService.intFromRaw(rawPlayer2['maxDistanceIndex']) != null;
    if (matchIsHandicap && hasPlayerDistanceFields && hasPlayerMaxFields) {
      return raw;
    }

    final String challengeId =
        (raw['challengeId'] ?? widget.existingChallengeId ?? _challengeId)
            .toString();
    if (challengeId.isEmpty) return raw;

    try {
      final DataSnapshot challengeSnapshot = await _db
          .child('_matchChallenges/$challengeId')
          .get();
      if (challengeSnapshot.value is! Map) return raw;
      final Map<dynamic, dynamic> challenge = Map<dynamic, dynamic>.from(
        challengeSnapshot.value! as Map,
      );
      final String challengeGameMode = (challenge['gameMode'] ?? '').toString();
      final bool challengeIsHandicap =
          challenge['handicap'] == true ||
          challengeGameMode == _JylyGameMode.handicap.name;
      if (!challengeIsHandicap) return raw;

      final int? sharedDistance =
          CompeteMatchService.intFromRaw(challenge['distanceIndex']) ??
          CompeteMatchService.intFromRaw(raw['distanceIndex']);
      final int? player1MaxDistance =
          CompeteMatchService.intFromRaw(challenge['player1DistanceIndex']) ??
          CompeteMatchService.intFromRaw(raw['player1DistanceIndex']) ??
          CompeteMatchService.intFromRaw(rawPlayer1['maxDistanceIndex']) ??
          sharedDistance;
      final int? player2MaxDistance =
          CompeteMatchService.intFromRaw(challenge['player2DistanceIndex']) ??
          CompeteMatchService.intFromRaw(raw['player2DistanceIndex']) ??
          CompeteMatchService.intFromRaw(rawPlayer2['maxDistanceIndex']) ??
          sharedDistance;
      if (player1MaxDistance == null || player2MaxDistance == null) {
        return raw;
      }

      final int player1MaxIndex = _clampHandicapMaxDistanceIndex(
        player1MaxDistance,
      );
      final int player2MaxIndex = _clampHandicapMaxDistanceIndex(
        player2MaxDistance,
      );
      final Map<dynamic, dynamic> hydrated = Map<dynamic, dynamic>.from(raw);
      final Map<dynamic, dynamic> player1 = Map<dynamic, dynamic>.from(
        rawPlayer1,
      );
      final Map<dynamic, dynamic> player2 = Map<dynamic, dynamic>.from(
        rawPlayer2,
      );
      final Map<String, Object?> updates = <String, Object?>{};

      void setIfChanged(String path, Object? value) {
        updates[path] = value;
      }

      hydrated['handicap'] = true;
      hydrated['gameMode'] = _JylyGameMode.handicap.name;
      hydrated['rated'] = false;
      hydrated['distanceIndex'] = player1MaxIndex;
      hydrated['player1DistanceIndex'] = player1MaxIndex;
      hydrated['player2DistanceIndex'] = player2MaxIndex;
      hydrated['distanceMeters'] =
          (_fullDistanceMetersForIndex(player1MaxIndex) +
              _fullDistanceMetersForIndex(player2MaxIndex)) /
          2;

      setIfChanged('handicap', true);
      setIfChanged('gameMode', _JylyGameMode.handicap.name);
      setIfChanged('rated', false);
      setIfChanged('distanceIndex', player1MaxIndex);
      setIfChanged('player1DistanceIndex', player1MaxIndex);
      setIfChanged('player2DistanceIndex', player2MaxIndex);
      setIfChanged('distanceMeters', hydrated['distanceMeters']);

      final bool shouldResetCurrentDistances = !matchIsHandicap;
      player1['maxDistanceIndex'] = player1MaxIndex;
      player2['maxDistanceIndex'] = player2MaxIndex;
      setIfChanged('player1/maxDistanceIndex', player1MaxIndex);
      setIfChanged('player2/maxDistanceIndex', player2MaxIndex);

      if (shouldResetCurrentDistances ||
          CompeteMatchService.intFromRaw(player1['distanceIndex']) == null) {
        player1['distanceIndex'] = player1MaxIndex;
        player1['distanceMeters'] = _fullDistanceMetersForIndex(
          player1MaxIndex,
        );
        setIfChanged('player1/distanceIndex', player1MaxIndex);
        setIfChanged('player1/distanceMeters', player1['distanceMeters']);
      }
      if (shouldResetCurrentDistances ||
          CompeteMatchService.intFromRaw(player2['distanceIndex']) == null) {
        player2['distanceIndex'] = player2MaxIndex;
        player2['distanceMeters'] = _fullDistanceMetersForIndex(
          player2MaxIndex,
        );
        setIfChanged('player2/distanceIndex', player2MaxIndex);
        setIfChanged('player2/distanceMeters', player2['distanceMeters']);
      }

      hydrated['player1'] = player1;
      hydrated['player2'] = player2;
      await _matchesRef.child(matchId).update(updates);
      return hydrated;
    } catch (_) {
      return raw;
    }
  }

  void _applyMatchSnapshot(Map<dynamic, dynamic> raw) {
    if ((raw['status'] ?? '').toString() == 'cancelled') {
      if (mounted) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          Navigator.of(context).maybePop();
        });
      }
      return;
    }

    final List<_JylyRoundResult> parsedHistory = <_JylyRoundResult>[];
    final dynamic historyRaw = raw['history'];
    if (historyRaw is List) {
      for (final item in historyRaw) {
        if (item is! Map) continue;
        parsedHistory.add(
          _JylyRoundResult(
            player1Hits: (item['player1Hits'] as num?)?.toInt() ?? 0,
            player2Hits: (item['player2Hits'] as num?)?.toInt() ?? 0,
            player1RoundScore:
                (item['player1RoundScore'] as num?)?.toInt() ?? 0,
            player2RoundScore:
                (item['player2RoundScore'] as num?)?.toInt() ?? 0,
            startingDistanceIndex1:
                (item['startingDistanceIndex1'] as num?)?.toInt() ?? 5,
            startingDistanceIndex2:
                (item['startingDistanceIndex2'] as num?)?.toInt() ?? 5,
            nextDistanceIndex1:
                (item['nextDistanceIndex1'] as num?)?.toInt() ?? 5,
            nextDistanceIndex2:
                (item['nextDistanceIndex2'] as num?)?.toInt() ?? 5,
            startingDistanceMeters1: (item['startingDistanceMeters1'] as num?)
                ?.toDouble(),
            startingDistanceMeters2: (item['startingDistanceMeters2'] as num?)
                ?.toDouble(),
            nextDistanceMeters1: (item['nextDistanceMeters1'] as num?)
                ?.toDouble(),
            nextDistanceMeters2: (item['nextDistanceMeters2'] as num?)
                ?.toDouble(),
          ),
        );
      }
    }

    final Map<dynamic, dynamic> player1 = raw['player1'] is Map
        ? Map<dynamic, dynamic>.from(raw['player1'] as Map)
        : <dynamic, dynamic>{};
    final Map<dynamic, dynamic> player2 = raw['player2'] is Map
        ? Map<dynamic, dynamic>.from(raw['player2'] as Map)
        : <dynamic, dynamic>{};
    final Map<dynamic, dynamic> draftRound = raw['draftRound'] is Map
        ? Map<dynamic, dynamic>.from(raw['draftRound'] as Map)
        : <dynamic, dynamic>{};
    final String type = (raw['type'] ?? 'jyly').toString();
    final String gameMode = (raw['gameMode'] ?? '').toString();
    final bool isHandicap =
        raw['handicap'] == true || gameMode == _JylyGameMode.handicap.name;
    final String player1Uid = (player1['uid'] ?? '').toString();
    final String player2Uid = (player2['uid'] ?? '').toString();
    final String starterUid = (raw['starterUid'] ?? '').toString().trim();
    final String selectedPlayerKey =
        starterUid.isNotEmpty && starterUid == player2Uid
        ? 'player2'
        : 'player1';
    final int? draftPlayer1Hits = (draftRound['player1Hits'] as num?)?.toInt();
    final int? draftPlayer2Hits = (draftRound['player2Hits'] as num?)?.toInt();
    final String draftSelectedPlayerKey =
        (draftRound['selectedPlayerKey'] ?? '').toString();
    final bool hasDraftRound =
        draftPlayer1Hits != null || draftPlayer2Hits != null;
    final String resolvedSelectedPlayerKey =
        draftSelectedPlayerKey == 'player1' ||
            draftSelectedPlayerKey == 'player2'
        ? draftSelectedPlayerKey
        : selectedPlayerKey;

    if (!mounted) return;
    setState(() {
      _matchId = (raw['id'] ?? widget.existingMatchId ?? '').toString();
      _challengeId = (raw['challengeId'] ?? _challengeId).toString();
      _gameMode = isHandicap
          ? _JylyGameMode.handicap
          : type == 'jylylong' || gameMode == 'long'
          ? _JylyGameMode.long
          : _JylyGameMode.normal;
      _handicapMaxDistanceIndex1 = _clampHandicapMaxDistanceIndex(
        (player1['maxDistanceIndex'] as num?)?.toInt() ??
            (raw['player1DistanceIndex'] as num?)?.toInt() ??
            _handicapMaxDistanceIndex1,
      );
      _handicapMaxDistanceIndex2 = _clampHandicapMaxDistanceIndex(
        (player2['maxDistanceIndex'] as num?)?.toInt() ??
            (raw['player2DistanceIndex'] as num?)?.toInt() ??
            _handicapMaxDistanceIndex2,
      );
      _player1Uid = player1Uid;
      _player1Name = (player1['displayName'] ?? _player1Name).toString();
      _player2Uid = player2Uid;
      _player2Name = (player2['displayName'] ?? _player2Name).toString();
      _score1 = (player1['score'] as num?)?.toInt() ?? 0;
      _score2 = (player2['score'] as num?)?.toInt() ?? 0;
      _distanceIndex1 =
          (player1['distanceIndex'] as num?)?.toInt() ??
          (isHandicap
              ? _handicapMaxDistanceIndex1
              : _standardStartDistanceIndex);
      _distanceIndex2 =
          (player2['distanceIndex'] as num?)?.toInt() ??
          (isHandicap
              ? _handicapMaxDistanceIndex2
              : _standardStartDistanceIndex);
      _history
        ..clear()
        ..addAll(parsedHistory);
      _hits1 = hasDraftRound ? draftPlayer1Hits : null;
      _hits2 = hasDraftRound ? draftPlayer2Hits : null;
      _starterUid = starterUid.isNotEmpty ? starterUid : player1Uid;
      _selectedPlayerKey = hasDraftRound
          ? resolvedSelectedPlayerKey
          : selectedPlayerKey;
      _selectedSetPage = parsedHistory.isEmpty ? 0 : parsedHistory.length;
      _matchStarted = true;
      _isRatedMatch = isHandicap ? false : raw['rated'] != false;
    });

    final bool finished = raw['finished'] == true;
    final bool hasTerminalOutcome = _standaloneHasDefinedTerminalOutcome(
      raw: raw,
    );
    if (!finished) {
      _standaloneResultFlow.didAutoOpenFinalizedResult = false;
    }
    _standaloneResultFlow.resetForNonTerminalOutcome(
      state: this,
      hasTerminalOutcome: hasTerminalOutcome,
    );

    if (!finished) {
      _queueStandaloneResultPreviewIfNeeded();
      return;
    }

    if (_standaloneResultFlow.didAutoOpenFinalizedResult || _isFinishing) {
      return;
    }

    _standaloneResultFlow.didAutoOpenFinalizedResult = true;
    final CompeteMatchResultData fallbackResult =
        CompeteMatchResultData.fromMatchMap(raw: raw);
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      await _openStandaloneFinalizedResult(fallbackResult: fallbackResult);
    });
  }

  void _queueStandaloneResultPreviewIfNeeded() {
    _standaloneResultFlow.queuePreviewIfNeeded(
      state: this,
      canOpenPreview: _matchStarted && _standaloneHasDefinedTerminalOutcome(),
      isFinishing: _isFinishing,
      openPreview: _openMatchResultPreview,
    );
  }

  Future<void> _openStandaloneFinalizedResult({
    required CompeteMatchResultData fallbackResult,
  }) async {
    final String? matchId = _matchId;
    if (!mounted || matchId == null) return;

    final CompeteMatchResultAction? action = await _standaloneResultFlow
        .openFinalizedResult(
          state: this,
          finalizeMatch: () =>
              _ensureStandaloneMatchFinalized(persistCurrentState: false),
          openResultScreen: (resolvedFallback) => openCompeteMatchResultScreen(
            context: context,
            matchRef: _matchesRef.child(matchId),
            fallbackResult: resolvedFallback,
          ),
          fallbackResult: fallbackResult,
        );

    if (action == null) {
      _standaloneResultFlow.didAutoOpenFinalizedResult = false;
      return;
    }
    await _handleResultAction(action);
  }

  Future<void> _openMatchResultPreview() async {
    final CompeteMatchResultAction? action = await _standaloneResultFlow
        .openPreview(
          state: this,
          updateState: _updateStandaloneResultFlowState,
          canOpenPreview: _matchStarted && _isMatchOver,
          buildPreview: () async {
            return buildCompeteMatchPreviewResult(
              db: _db,
              gameLabel: _gameDisplayName,
              player1Uid: _player1Uid,
              player1Name: _player1Name,
              player1Score: _score1,
              player2Uid: _player2Uid,
              player2Name: _player2Name,
              player2Score: _score2,
              isRated: _isRatedMatch,
              outcomeForPlayer1: _outcomeForPlayer1,
              putts: PlayerRatingConfig.ratingPuttsJyly,
              avgDistanceMeters: _ratingDistanceMeters(),
              gameMode: _gameMode.name,
            );
          },
          onCompleteMatch: _saveJylyMatchAndLoadResult,
          loadErrorMessage: 'Unable to load the match summary.',
        );

    if (action != null) {
      await _handleResultAction(action);
    }
  }

  Future<void> _handleResultAction(CompeteMatchResultAction action) async {
    if (!mounted) return;

    switch (action) {
      case CompeteMatchResultAction.editScore:
        _editLastCompletedSet();
        return;
      case CompeteMatchResultAction.done:
        Navigator.of(context).maybePop();
        return;
      case CompeteMatchResultAction.newMatch:
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(
            builder: (_) => NewMatchScreen(prefill: _buildNewMatchPrefill()),
          ),
        );
        return;
      case CompeteMatchResultAction.playAgain:
        await _startReplayMatch();
        return;
    }
  }

  /// Carries this match's setup into the new match screen.
  NewMatchPrefill _buildNewMatchPrefill() {
    return NewMatchPrefill.fromViewer(
      formatType: _gameKey,
      settingMode: MatchSettingMode.of(
        isHandicap: _isHandicapMatch,
        isRated: _isRatedMatch,
      ),
      viewerUid: FirebaseAuth.instance.currentUser?.uid ?? '',
      player1Uid: _player1Uid,
      player1Name: _player1Name,
      player2Uid: _player2Uid,
      player2Name: _player2Name,
      player1DistanceIndex: _handicapMaxDistanceIndex1,
      player2DistanceIndex: _handicapMaxDistanceIndex2,
    );
  }

  void _editLastCompletedSet() {
    if (_history.isEmpty) return;

    setState(() {
      _standaloneResultFlow.suppressAutoPreview = true;
      _selectedPlayerKey = _starterUid == _player2Uid ? 'player2' : 'player1';
    });
    _reopenHistoricalSetForEditing(
      _history.length - 1,
      clearSelectedHit: false,
    );
  }

  ({
    String challengerUid,
    String challengerName,
    String opponentUid,
    String opponentName,
  })
  _replayPlayers() {
    final String currentUid = FirebaseAuth.instance.currentUser?.uid ?? '';
    if (currentUid.isNotEmpty && currentUid == _player2Uid) {
      return (
        challengerUid: _player2Uid,
        challengerName: _player2Name,
        opponentUid: _player1Uid,
        opponentName: _player1Name,
      );
    }
    return (
      challengerUid: _player1Uid,
      challengerName: _player1Name,
      opponentUid: _player2Uid,
      opponentName: _player2Name,
    );
  }

  Future<void> _startReplayMatch() async {
    final ({
      String challengerUid,
      String challengerName,
      String opponentUid,
      String opponentName,
    })
    players = _replayPlayers();
    if (players.challengerUid.isEmpty || players.opponentUid.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: AppText.bodySmall('Unable to start replay match.')),
      );
      return;
    }

    final SettingsProvider settings = Provider.of<SettingsProvider>(
      context,
      listen: false,
    );
    final DatabaseReference matchRef = _matchesRef.push();
    final String matchId =
        matchRef.key ?? DateTime.now().millisecondsSinceEpoch.toString();
    final bool replaySwapsPlayers = players.challengerUid == _player2Uid;
    final int replayPlayer1MaxDistanceIndex = replaySwapsPlayers
        ? _handicapMaxDistanceIndex2
        : _handicapMaxDistanceIndex1;
    final int replayPlayer2MaxDistanceIndex = replaySwapsPlayers
        ? _handicapMaxDistanceIndex1
        : _handicapMaxDistanceIndex2;
    final int player1StartDistanceIndex = _isHandicapMatch
        ? replayPlayer1MaxDistanceIndex
        : _standardStartDistanceIndex;
    final int player2StartDistanceIndex = _isHandicapMatch
        ? replayPlayer2MaxDistanceIndex
        : _standardStartDistanceIndex;
    final double player1StartDistanceMeters = _distanceMetersForIndex(
      player1StartDistanceIndex,
      settings,
    );
    final double player2StartDistanceMeters = _distanceMetersForIndex(
      player2StartDistanceIndex,
      settings,
    );
    final String starterUid = math.Random().nextBool()
        ? players.challengerUid
        : players.opponentUid;
    final bool isRated = _isHandicapMatch ? false : _isRatedMatch;

    await matchRef.set({
      'id': matchId,
      'type': _gameKey,
      'context': 'standalone',
      'createdBy': players.challengerUid,
      'createdAt': ServerValue.timestamp,
      'updatedAt': ServerValue.timestamp,
      'status': 'active',
      'rated': isRated,
      if (_isHandicapMatch) 'handicap': true,
      'starterUid': starterUid,
      'gameMode': _gameMode.name,
      'distanceIndex': player1StartDistanceIndex,
      if (_isHandicapMatch) ...{
        'player1DistanceIndex': replayPlayer1MaxDistanceIndex,
        'player2DistanceIndex': replayPlayer2MaxDistanceIndex,
      },
      'distanceMeters':
          (player1StartDistanceMeters + player2StartDistanceMeters) / 2,
      'started': true,
      'finished': false,
      'totalRounds': _totalRounds,
      'roundIndex': 0,
      'player1': {
        'uid': players.challengerUid,
        'displayName': players.challengerName,
        'score': 0,
        'distanceIndex': player1StartDistanceIndex,
        if (_isHandicapMatch) 'maxDistanceIndex': replayPlayer1MaxDistanceIndex,
        'distanceMeters': player1StartDistanceMeters,
      },
      'player2': {
        'uid': players.opponentUid,
        'displayName': players.opponentName,
        'score': 0,
        'distanceIndex': player2StartDistanceIndex,
        if (_isHandicapMatch) 'maxDistanceIndex': replayPlayer2MaxDistanceIndex,
        'distanceMeters': player2StartDistanceMeters,
      },
      'history': <Map<String, dynamic>>[],
    });
    await CompeteMatchService.upsertMatchesDataForUsers(
      db: _db,
      matchId: matchId,
      challengeId: '',
      type: _gameKey,
      status: 'active',
      challengerUid: players.challengerUid,
      challengerName: players.challengerName,
      opponentUid: players.opponentUid,
      opponentName: players.opponentName,
      started: true,
      finished: false,
      player1Score: 0,
      player2Score: 0,
      distanceIndex: player1StartDistanceIndex,
      player1DistanceIndex: replayPlayer1MaxDistanceIndex,
      player2DistanceIndex: replayPlayer2MaxDistanceIndex,
      rated: isRated,
      handicap: _isHandicapMatch ? true : null,
    );

    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => JylyMatchScreen(existingMatchId: matchId),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsProvider>();
    final List<String> distances = _distancesForSettings(settings);

    return Scaffold(
      backgroundColor: context.appColors.background,
      appBar: AppBar(
        title: Column(
          children: [
            AppText.heading2('$_gameDisplayName match'),
            if (_matchStarted)
              AppText.body(
                '20 sets • 5 putts each',
                color: context.gameColors.jyly,
                fontWeight: FontWeight.bold,
              ),
          ],
        ),
        centerTitle: true,
      ),
      // Nothing but the match itself lives here: this screen is only ever
      // opened on a match that is already set up - a guest match started from
      // the new-match screen, or one accepted from a challenge - so until it
      // has loaded there is a spinner, and after that the match.
      body: _matchStarted
          ? _matchView(distances)
          : const Center(child: CircularProgressIndicator.adaptive()),
    );
  }

  Widget _matchView(List<String> distances) {
    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: context.appDimensions.paddingPage,
            children: [
              _buildScoreboard(),
              const VerticalGap.tiny(),
              _buildSetsCarousel(distances),
            ],
          ),
        ),
        _buildScoreButtons(),
      ],
    );
  }

  Widget _buildScoreboard() {
    final Color leftBarColor;
    final Color rightBarColor;
    if (_score1 > _score2) {
      leftBarColor = context.appColors.success;
      rightBarColor = context.appColors.error.withValues(alpha: 0.85);
    } else if (_score2 > _score1) {
      leftBarColor = context.appColors.error.withValues(alpha: 0.85);
      rightBarColor = context.appColors.success;
    } else {
      leftBarColor = context.gameColors.jyly;
      rightBarColor = context.gameColors.jyly;
    }

    return Padding(
      padding: context.appDimensions.paddingMedium,
      child: SideProgressFrame(
        playerScore: _score1,
        opponentScore: _score2,
        playerColor: leftBarColor,
        opponentColor: rightBarColor,
        target: _maxPossibleMatchScore,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      BouncyScore(
                        score: _displayScore1,
                        style: context.appText.heading2.copyWith(
                          color: context.gameColors.jyly,
                          fontSize: 40,
                        ),
                      ),
                      AppText.body(
                        _player1Name,
                        textAlign: TextAlign.center,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        fontWeight: FontWeight.bold,
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(top: 44),
                  child: AppText.body(
                    'vs',
                    fontWeight: FontWeight.bold,
                    color: context.appColors.textMuted,
                  ),
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      BouncyScore(
                        score: _displayScore2,
                        style: context.appText.heading2.copyWith(
                          color: context.gameColors.jyly,
                          fontSize: 40,
                        ),
                      ),
                      AppText.body(
                        _player2Name,
                        textAlign: TextAlign.center,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        fontWeight: FontWeight.bold,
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

  Widget _buildSetsCarousel(List<String> distances) {
    final int itemCount = _history.length + (_isMatchOver ? 0 : 1);
    final int safeIndex = itemCount == 0
        ? 0
        : math.max(0, math.min(_selectedSetPage, itemCount - 1));
    _selectedSetPage = safeIndex;

    return Column(
      children: [
        SizedBox(
          height: 224,
          child: PageView.builder(
            controller: _setsController,
            padEnds: true,
            itemCount: itemCount,
            onPageChanged: (index) {
              setState(() {
                _selectedSetPage = index;
              });
            },
            itemBuilder: (context, index) {
              final bool isCurrent = index == _history.length && !_isMatchOver;
              return AnimatedBuilder(
                animation: _setsController,
                builder: (context, child) {
                  double page = _selectedSetPage.toDouble();
                  if (_setsController.hasClients &&
                      _setsController.page != null) {
                    page = _setsController.page!;
                  }
                  final rel = (index - page).abs();
                  final scale = 0.9 + 0.1 * (1 - rel).clamp(0.0, 1.0);
                  return Transform.scale(scale: scale, child: child);
                },
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 4,
                    vertical: 4,
                  ),
                  child: isCurrent
                      ? _buildSetCard(
                          setNumber: index + 1,
                          leftHits: _hits1,
                          rightHits: _hits2,
                          leftDistanceLabel: _distanceLabel(
                            _distanceIndex1,
                            distances,
                          ),
                          rightDistanceLabel: _distanceLabel(
                            _distanceIndex2,
                            distances,
                          ),
                          leftActive:
                              _selectedSetPage == index &&
                              _selectedPlayerKey == 'player1' &&
                              !_isMatchOver,
                          rightActive:
                              _selectedSetPage == index &&
                              _selectedPlayerKey == 'player2' &&
                              !_isMatchOver,
                          onTapLeft: () => setState(() {
                            _selectedSetPage = index;
                            _selectedPlayerKey = 'player1';
                          }),
                          onTapRight: () => setState(() {
                            _selectedSetPage = index;
                            _selectedPlayerKey = 'player2';
                          }),
                          leftPoints: _hits1 == null
                              ? null
                              : _hits1! *
                                    _currentRoundScoringValue(
                                      _distanceIndex1,
                                      maxDistanceIndex:
                                          _handicapMaxDistanceIndex1,
                                    ),
                          rightPoints: _hits2 == null
                              ? null
                              : _hits2! *
                                    _currentRoundScoringValue(
                                      _distanceIndex2,
                                      maxDistanceIndex:
                                          _handicapMaxDistanceIndex2,
                                    ),
                          subtitle: '${_roundsLeft * 5} putts left',
                        )
                      : _buildSetCard(
                          setNumber: index + 1,
                          leftHits: _history[index].player1Hits,
                          rightHits: _history[index].player2Hits,
                          leftPoints: _history[index].player1RoundScore,
                          rightPoints: _history[index].player2RoundScore,
                          leftDistanceLabel: _distanceLabel(
                            _history[index].startingDistanceIndex1,
                            distances,
                          ),
                          rightDistanceLabel: _distanceLabel(
                            _history[index].startingDistanceIndex2,
                            distances,
                          ),
                          leftActive:
                              _selectedSetPage == index &&
                              _selectedPlayerKey == 'player1',
                          rightActive:
                              _selectedSetPage == index &&
                              _selectedPlayerKey == 'player2',
                          onTapLeft: () => setState(() {
                            _selectedSetPage = index;
                            _selectedPlayerKey = 'player1';
                          }),
                          onTapRight: () => setState(() {
                            _selectedSetPage = index;
                            _selectedPlayerKey = 'player2';
                          }),
                          subtitle: 'Completed set',
                        ),
                ),
              );
            },
          ),
        ),
        _buildSetIndicators(itemCount),
      ],
    );
  }

  Widget _buildSetCard({
    required int setNumber,
    required int? leftHits,
    required int? rightHits,
    required int? leftPoints,
    required int? rightPoints,
    required String leftDistanceLabel,
    required String rightDistanceLabel,
    required bool leftActive,
    required bool rightActive,
    required VoidCallback onTapLeft,
    required VoidCallback onTapRight,
    required String subtitle,
  }) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      padding: context.appDimensions.paddingMedium,
      decoration: BoxDecoration(
        color: context.appColors.surface,
        borderRadius: BorderRadius.circular(context.appDimensions.radiusCard),
        boxShadow: [
          BoxShadow(
            color: context.appColors.onSurface.withValues(alpha: 0.10),
            blurRadius: 8,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Container(
                padding: context.appDimensions.paddingSmall,
                decoration: BoxDecoration(
                  color: context.gameColors.jyly.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: AppText.bodySmall(
                  'Set $setNumber',
                  fontWeight: FontWeight.bold,
                ),
              ),
              const Spacer(),
              AppText.bodySmall(subtitle, color: context.appColors.textMuted),
            ],
          ),
          const VerticalGap.tiny(),
          Row(
            children: [
              Expanded(
                child: _setSide(
                  playerKey: 'player1',
                  hits: leftHits,
                  points: leftPoints,
                  distanceLabel: leftDistanceLabel,
                  active: leftActive,
                  onTap: onTapLeft,
                ),
              ),
              const HorizontalGap.tiny(),
              Expanded(
                child: _setSide(
                  playerKey: 'player2',
                  hits: rightHits,
                  points: rightPoints,
                  distanceLabel: rightDistanceLabel,
                  active: rightActive,
                  onTap: onTapRight,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _setSide({
    required String playerKey,
    required int? hits,
    required int? points,
    required String distanceLabel,
    required bool active,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: _isMatchOver ? null : onTap,
      borderRadius: BorderRadius.circular(context.appDimensions.radiusMedium),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 120),
        width: double.infinity,
        padding: context.appDimensions.paddingMedium,
        decoration: BoxDecoration(
          color: active
              ? context.appColors.primary.withValues(alpha: 0.22)
              : context.appColors.background,
          border: Border.all(
            color: active
                ? context.appColors.textPrimary
                : context.appColors.background,
            width: 2,
          ),
          borderRadius: BorderRadius.circular(
            context.appDimensions.radiusMedium,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            AppText.bodySmall(
              'Putt from',
              textAlign: TextAlign.center,
              color: context.appColors.textMuted,
            ),
            AppText.heading2(
              distanceLabel,
              textAlign: TextAlign.center,
              color: context.gameColors.jyly,
            ),
            const VerticalGap.tiny(),
            AppText.heading2(
              hits?.toString() ?? '-',
              textAlign: TextAlign.center,
            ),
            AppText.label('HITS'),
            AppText.bodySmall(
              '${points ?? '-'} points',
              fontWeight: FontWeight.bold,
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildScoreButtons() {
    if (_standaloneResultFlow.isPreparingPreview) {
      return SafeArea(
        top: false,
        child: Container(
          padding: context.appDimensions.paddingCard,
          color: context.appColors.surface,
          child: const Center(child: CircularProgressIndicator.adaptive()),
        ),
      );
    }
    if (_isMatchOver) {
      return const SafeArea(top: false, child: SizedBox.shrink());
    }
    return SafeArea(
      top: false,
      child: ScoreButtons(
        gameInit: _roundIndex,
        finishedInit: _totalRounds,
        crossAxisCount: 4,
        childAspectRatio: 1,
        itemCount: 4,
        maxHits: '5',
        setScore: _enterScore,
        goBack: _goBack,
        finishGame: _openMatchResultPreview,
        isLoading: _isFinishing,
      ),
    );
  }

  bool get _isHandicapMatch => _gameMode == _JylyGameMode.handicap;

  bool get _isMatchOver => _roundIndex >= _totalRounds;

  int get _roundIndex => _history.length;

  int get _roundsLeft => (_totalRounds - _roundIndex).clamp(0, _totalRounds);

  int get _displayScore1 =>
      _score1 +
      ((_hits1 ?? 0) *
          _currentRoundScoringValue(
            _distanceIndex1,
            maxDistanceIndex: _handicapMaxDistanceIndex1,
          ));

  int get _displayScore2 =>
      _score2 +
      ((_hits2 ?? 0) *
          _currentRoundScoringValue(
            _distanceIndex2,
            maxDistanceIndex: _handicapMaxDistanceIndex2,
          ));

  int get _maxPossibleMatchScore {
    if (_isHandicapMatch) {
      return _totalRounds * 5 * 10;
    }
    final int maxPointsPerHit = _gameMode == _JylyGameMode.long ? 15 : 10;
    return _totalRounds * 5 * maxPointsPerHit;
  }

  String get _gameKey => _gameMode == _JylyGameMode.long ? 'jylylong' : 'jyly';

  String get _gameDisplayName => _gameMode == _JylyGameMode.long
      ? 'Jyly Long'
      : (_isHandicapMatch ? 'Jyly HC' : 'Jyly');

  Widget _buildSetIndicators(int itemCount) {
    if (itemCount == 0) return const SizedBox.shrink();
    return LayoutBuilder(
      builder: (context, constraints) {
        const double maxCircleSize = 40;
        const double minCircleSize = 34;
        const double horizontalPadding = 8;
        const double spacing = 4;
        final int visibleSlots = math.max(1, math.min(itemCount, 8));
        final double fittedSize =
            (constraints.maxWidth -
                (horizontalPadding * 2) -
                (spacing * (visibleSlots - 1))) /
            visibleSlots;
        final double circleSize = fittedSize.clamp(
          minCircleSize,
          maxCircleSize,
        );
        final double borderWidth = circleSize >= 38 ? 4 : 3;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          _ensureActiveSetIndicatorVisible(
            viewportWidth: constraints.maxWidth,
            circleSize: circleSize,
            horizontalPadding: horizontalPadding,
            spacing: spacing,
          );
        });

        return SizedBox(
          height: 48,
          child: ListView.separated(
            controller: _setIndicatorsController,
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: horizontalPadding),
            itemCount: itemCount,
            separatorBuilder: (_, __) => const HorizontalGap.tiny(),
            itemBuilder: (context, i) {
              final bool isActive = i == _selectedSetPage;
              final Color color = isActive
                  ? context.appColors.primary
                  : (i < _history.length
                        ? context.appColors.success
                        : context.appColors.surface);
              final Color textColor = isActive
                  ? context.appColors.onPrimary
                  : (i < _history.length
                        ? context.appColors.onSuccess
                        : context.appColors.onSurface);
              final double scale = isActive ? 1.08 : 1;

              return Transform.scale(
                scale: scale,
                child: InkWell(
                  borderRadius: BorderRadius.circular(circleSize / 2),
                  onTap: () {
                    setState(() {
                      _selectedSetPage = i;
                    });
                    _moveToSetPage(
                      i,
                      duration: const Duration(milliseconds: 350),
                    );
                  },
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    width: circleSize,
                    height: circleSize,
                    decoration: BoxDecoration(
                      color: color,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: isActive
                            ? context.appColors.textPrimary
                            : Colors.transparent,
                        width: borderWidth,
                      ),
                    ),
                    alignment: Alignment.center,
                    child: AppText.body(
                      '${i + 1}',
                      fontWeight: FontWeight.bold,
                      color: textColor,
                    ),
                  ),
                ),
              );
            },
          ),
        );
      },
    );
  }

  void _ensureActiveSetIndicatorVisible({
    required double viewportWidth,
    required double circleSize,
    required double horizontalPadding,
    required double spacing,
  }) {
    if (!_setIndicatorsController.hasClients) return;

    final double itemCenter =
        horizontalPadding +
        (_selectedSetPage * (circleSize + spacing)) +
        (circleSize / 2);
    double targetOffset = itemCenter - (viewportWidth / 2);
    targetOffset = targetOffset.clamp(
      0.0,
      _setIndicatorsController.position.maxScrollExtent,
    );
    if ((_setIndicatorsController.offset - targetOffset).abs() < 1) {
      return;
    }
    unawaited(
      _setIndicatorsController.animateTo(
        targetOffset,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOut,
      ),
    );
  }

  void _moveToSetPage(
    int target, {
    bool animated = true,
    Duration duration = const Duration(milliseconds: 300),
  }) {
    if (!_setsController.hasClients) return;

    final int itemCount = _history.length + (_isMatchOver ? 0 : 1);
    if (itemCount == 0) return;

    final int maxIndex = itemCount - 1;
    final int clampedTarget = target.clamp(0, maxIndex);
    final double currentPage =
        _setsController.page ?? _selectedSetPage.toDouble();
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

  List<String> _distancesForSettings(
    SettingsProvider settings, {
    bool? useMeters,
  }) {
    final bool meters = useMeters ?? settings.units == 'Meter';
    if (_isHandicapMatch) {
      return meters ? settings.meterDstFull : settings.feetDstFull;
    }
    if (_gameMode == _JylyGameMode.long) {
      return meters ? settings.meterDstLong : settings.feetDstLong;
    }
    return meters ? settings.meterDstNormal : settings.feetDstNormal;
  }

  int _distanceValue(int distanceIndex) {
    if (_isHandicapMatch) {
      return distanceIndex + 4;
    }
    final int base = _gameMode == _JylyGameMode.long ? 10 : 5;
    return base + distanceIndex;
  }

  int _handicapPointsPerHit({
    required int distanceIndex,
    required int maxDistanceIndex,
  }) {
    final int maxIndex = _clampHandicapMaxDistanceIndex(maxDistanceIndex);
    return (distanceIndex - maxIndex + 10).clamp(5, 10);
  }

  int _currentRoundScoringValue(int distanceIndex, {int? maxDistanceIndex}) {
    return _isHandicapMatch
        ? _handicapPointsPerHit(
            distanceIndex: distanceIndex,
            maxDistanceIndex: maxDistanceIndex ?? distanceIndex,
          )
        : _distanceValue(distanceIndex);
  }

  MatchOutcome get _outcomeForPlayer1 {
    if (_score1 == _score2) return MatchOutcome.draw;
    return _score1 > _score2 ? MatchOutcome.win : MatchOutcome.loss;
  }

  double _averageDistanceMeters(SettingsProvider settings) {
    if (_history.isEmpty) {
      return (_distanceMetersForIndex(_distanceIndex1, settings) +
              _distanceMetersForIndex(_distanceIndex2, settings)) /
          2;
    }

    double total = 0;
    int count = 0;
    for (final round in _history) {
      total +=
          round.startingDistanceMeters1 ??
          _distanceMetersForIndex(round.startingDistanceIndex1, settings);
      total +=
          round.startingDistanceMeters2 ??
          _distanceMetersForIndex(round.startingDistanceIndex2, settings);
      count += 2;
    }
    return count == 0 ? _distanceMetersForIndex(5, settings) : total / count;
  }

  double _distanceMetersForIndex(int distanceIndex, SettingsProvider settings) {
    if (_isHandicapMatch) {
      return settings.meterDistanceForFullIndex(distanceIndex);
    }
    if (_gameMode == _JylyGameMode.long) {
      return settings.meterDistanceForLongIndex(distanceIndex);
    }
    return settings.meterDistanceForNormalIndex(distanceIndex);
  }

  int _clampHandicapMaxDistanceIndex(int index) {
    return index.clamp(_handicapMinMaxDistanceIndex, _handicapMaxDistanceIndex);
  }

  double _fullDistanceMetersForIndex(int distanceIndex) {
    return (distanceIndex + 4).toDouble();
  }

  double _ratingDistanceMeters({Map<dynamic, dynamic>? raw}) {
    final String type = (raw?['type'] ?? '').toString();
    final String gameMode = (raw?['gameMode'] ?? '').toString();
    final bool isLong =
        type == 'jylylong' ||
        gameMode == _JylyGameMode.long.name ||
        (raw == null && _gameMode == _JylyGameMode.long);
    return isLong
        ? PlayerRatingConfig.ratingDistanceMetersJylyLong
        : PlayerRatingConfig.ratingDistanceMetersJyly;
  }

  List<Map<String, dynamic>> _historyJson() {
    return _history
        .map(
          (round) => {
            'player1Hits': round.player1Hits,
            'player2Hits': round.player2Hits,
            'player1RoundScore': round.player1RoundScore,
            'player2RoundScore': round.player2RoundScore,
            'startingDistanceIndex1': round.startingDistanceIndex1,
            'startingDistanceIndex2': round.startingDistanceIndex2,
            'nextDistanceIndex1': round.nextDistanceIndex1,
            'nextDistanceIndex2': round.nextDistanceIndex2,
            'startingDistanceMeters1': round.startingDistanceMeters1,
            'startingDistanceMeters2': round.startingDistanceMeters2,
            'nextDistanceMeters1': round.nextDistanceMeters1,
            'nextDistanceMeters2': round.nextDistanceMeters2,
          },
        )
        .toList();
  }

  Map<String, dynamic>? _draftRoundJson() {
    if (_hits1 == null && _hits2 == null) {
      return null;
    }
    return {
      'player1Hits': _hits1,
      'player2Hits': _hits2,
      'selectedPlayerKey': _selectedPlayerKey,
    };
  }

  Map<String, dynamic> _matchPayload({
    required String opponentUid,
    required String opponentName,
    required bool started,
    required String status,
  }) {
    final SettingsProvider settings = Provider.of<SettingsProvider>(
      context,
      listen: false,
    );
    final bool isRated = _isHandicapMatch ? false : _isRatedMatch;
    final int player1MaxDistanceIndex = _handicapMaxDistanceIndex1;
    final int player2MaxDistanceIndex = _handicapMaxDistanceIndex2;
    final int player1DistanceIndex = _isHandicapMatch
        ? player1MaxDistanceIndex
        : _distanceIndex1;
    final int player2DistanceIndex = _isHandicapMatch
        ? player2MaxDistanceIndex
        : _distanceIndex2;
    final double player1DistanceMeters = _distanceMetersForIndex(
      player1DistanceIndex,
      settings,
    );
    final double player2DistanceMeters = _distanceMetersForIndex(
      player2DistanceIndex,
      settings,
    );
    return {
      'id': _matchId,
      'type': _gameKey,
      'context': 'standalone',
      'createdBy': _player1Uid,
      'createdAt': ServerValue.timestamp,
      'updatedAt': ServerValue.timestamp,
      'status': status,
      'rated': isRated,
      if (_isHandicapMatch) 'handicap': true,
      'starterUid': _starterUid,
      'gameMode': _gameMode.name,
      'distanceIndex': player1DistanceIndex,
      if (_isHandicapMatch) ...{
        'player1DistanceIndex': player1MaxDistanceIndex,
        'player2DistanceIndex': player2MaxDistanceIndex,
      },
      'distanceMeters': (player1DistanceMeters + player2DistanceMeters) / 2,
      'started': started,
      'finished': false,
      'totalRounds': _totalRounds,
      'roundIndex': _roundIndex,
      'player1': {
        'uid': _player1Uid,
        'displayName': _player1Name,
        'score': _score1,
        'distanceIndex': player1DistanceIndex,
        if (_isHandicapMatch) 'maxDistanceIndex': player1MaxDistanceIndex,
        'distanceMeters': player1DistanceMeters,
      },
      'player2': {
        'uid': opponentUid,
        'displayName': opponentName,
        'score': _score2,
        'distanceIndex': player2DistanceIndex,
        if (_isHandicapMatch) 'maxDistanceIndex': player2MaxDistanceIndex,
        'distanceMeters': player2DistanceMeters,
      },
      'history': <Map<String, dynamic>>[],
      'draftRound': null,
    };
  }

  Future<void> _startWithDummy() async {
    final String opponent = _dummyOpponentCtrl.text.trim();
    if (opponent.isEmpty) return;

    final DatabaseReference matchRef = _matchesRef.push();
    final String matchId =
        matchRef.key ?? DateTime.now().millisecondsSinceEpoch.toString();
    final String dummyUid = MatchGuestSetup.uidFor(opponent);

    _matchId = matchId;
    _player2Uid = dummyUid;
    _player2Name = opponent;
    _starterUid = _setup.chooseStarter(dummyUid);
    if (_isHandicapMatch) {
      _distanceIndex1 = _handicapMaxDistanceIndex1;
      _distanceIndex2 = _handicapMaxDistanceIndex2;
      _isRatedMatch = false;
    } else {
      _distanceIndex1 = _standardStartDistanceIndex;
      _distanceIndex2 = _standardStartDistanceIndex;
    }

    await matchRef.set(
      _matchPayload(
        opponentUid: _player2Uid,
        opponentName: _player2Name,
        started: true,
        status: 'active',
      ),
    );
    await CompeteMatchService.upsertMatchesDataForUsers(
      db: _db,
      matchId: matchId,
      challengeId: _challengeId,
      type: _gameKey,
      status: 'active',
      challengerUid: _player1Uid,
      challengerName: _player1Name,
      opponentUid: _player2Uid,
      opponentName: _player2Name,
      started: true,
      finished: false,
      player1Score: 0,
      player2Score: 0,
      distanceIndex: _distanceIndex1,
      player1DistanceIndex: _isHandicapMatch
          ? _handicapMaxDistanceIndex1
          : _distanceIndex1,
      player2DistanceIndex: _isHandicapMatch
          ? _handicapMaxDistanceIndex2
          : _distanceIndex2,
      rated: _isHandicapMatch ? false : _isRatedMatch,
      handicap: _isHandicapMatch ? true : null,
    );

    if (!mounted) return;
    setState(() {
      _matchStarted = true;
      _selectedPlayerKey = _starterUid == _player2Uid ? 'player2' : 'player1';
    });
  }

  Future<bool> _syncMatchRecord({
    String? standaloneStatusOverride,
    bool syncLocalState = true,
  }) async {
    final String? matchId = _matchId;
    if (!_matchStarted || matchId == null) return false;
    final SettingsProvider settings = Provider.of<SettingsProvider>(
      context,
      listen: false,
    );
    final String winnerName = _isMatchOver && _score1 != _score2
        ? (_score1 > _score2 ? _player1Name : _player2Name)
        : '';
    final double avgDistanceMeters = _averageDistanceMeters(settings);

    try {
      await _matchesRef.child(matchId).update({
        'updatedAt': ServerValue.timestamp,
        'status': standaloneStatusOverride ?? 'active',
        'finished': false,
        'started': true,
        'rated': _isHandicapMatch ? false : _isRatedMatch,
        if (_isHandicapMatch) 'handicap': true,
        'gameMode': _gameMode.name,
        'distanceIndex': _distanceIndex1,
        if (_isHandicapMatch) ...{
          'player1DistanceIndex': _handicapMaxDistanceIndex1,
          'player2DistanceIndex': _handicapMaxDistanceIndex2,
        },
        'roundIndex': _roundIndex,
        'winnerName': winnerName.isEmpty ? null : winnerName,
        'distanceMeters': avgDistanceMeters,
        'player1/displayName': _player1Name,
        'player1/score': _score1,
        'player1/distanceIndex': _distanceIndex1,
        if (_isHandicapMatch)
          'player1/maxDistanceIndex': _handicapMaxDistanceIndex1,
        'player1/distanceMeters': _distanceMetersForIndex(
          _distanceIndex1,
          settings,
        ),
        'player2/displayName': _player2Name,
        'player2/score': _score2,
        'player2/distanceIndex': _distanceIndex2,
        if (_isHandicapMatch)
          'player2/maxDistanceIndex': _handicapMaxDistanceIndex2,
        'player2/distanceMeters': _distanceMetersForIndex(
          _distanceIndex2,
          settings,
        ),
        'history': _historyJson(),
        'draftRound': _draftRoundJson(),
      });
      await CompeteMatchService.upsertByUserForUsers(
        db: _db,
        matchId: matchId,
        challengeId: _challengeId,
        type: _gameKey,
        status: standaloneStatusOverride ?? 'active',
        challengerUid: _player1Uid,
        challengerName: _player1Name,
        opponentUid: _player2Uid,
        opponentName: _player2Name,
        started: true,
        finished: false,
        player1Score: _score1,
        player2Score: _score2,
        winnerName: winnerName.isEmpty ? null : winnerName,
        distanceIndex: _distanceIndex1,
        player1DistanceIndex: _isHandicapMatch
            ? _handicapMaxDistanceIndex1
            : _distanceIndex1,
        player2DistanceIndex: _isHandicapMatch
            ? _handicapMaxDistanceIndex2
            : _distanceIndex2,
        rated: _isHandicapMatch ? false : _isRatedMatch,
        handicap: _isHandicapMatch ? true : null,
      );
      return true;
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: AppText.bodySmall('Failed to sync match state: $error'),
          ),
        );
      }
      return false;
    }
  }

  Future<CompeteMatchResultData?> _saveJylyMatchAndLoadResult() async {
    if (_isFinishing) return null;
    final String? matchId = _matchId;
    if (!_matchStarted || matchId == null) {
      return null;
    }

    final Map<dynamic, dynamic> raw =
        await _standaloneFinalizer?.loadMatchRaw() ?? <dynamic, dynamic>{};
    if (!_standaloneHasDefinedTerminalOutcome(raw: raw)) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: AppText.bodySmall(
              'Match can only be saved when all rounds are complete.',
            ),
          ),
        );
      }
      unawaited(_standaloneResultFlow.dismissDialogIfNeeded(state: this));
      return null;
    }

    setState(() {
      _isFinishing = true;
    });

    try {
      final CompeteMatchResultData? savedResult =
          await _ensureStandaloneMatchFinalized(persistCurrentState: true);
      if (savedResult != null) {
        _standaloneResultFlow.didAutoOpenFinalizedResult = true;
        return savedResult;
      }

      if (!mounted) {
        return null;
      }
      return (await buildCompeteMatchPreviewResult(
        db: _db,
        gameLabel: _gameDisplayName,
        player1Uid: _player1Uid,
        player1Name: _player1Name,
        player1Score: _score1,
        player2Uid: _player2Uid,
        player2Name: _player2Name,
        player2Score: _score2,
        isRated: _isRatedMatch,
        outcomeForPlayer1: _outcomeForPlayer1,
        putts: PlayerRatingConfig.ratingPuttsJyly,
        avgDistanceMeters: _ratingDistanceMeters(),
        gameMode: _gameMode.name,
      )).copyWith(isFinalized: true);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: AppText.bodySmall('Failed to save match: $error')),
        );
      }
      return null;
    } finally {
      if (mounted) {
        setState(() {
          _isFinishing = false;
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

  String _standaloneMatchId({Map<dynamic, dynamic>? raw}) {
    final String rawId = raw?['id']?.toString() ?? '';
    if (rawId.isNotEmpty) {
      return rawId;
    }
    return _matchId ?? widget.existingMatchId ?? '';
  }

  String _resolveStandaloneChallengeId(Map<dynamic, dynamic> raw) {
    final String rawChallengeId = (raw['challengeId'] ?? '').toString();
    if (rawChallengeId.isNotEmpty) {
      return rawChallengeId;
    }
    return _challengeId;
  }

  bool _standaloneHasDefinedTerminalOutcome({Map<dynamic, dynamic>? raw}) {
    if ((raw?['status'] ?? '').toString() == 'cancelled') {
      return true;
    }

    final Map<dynamic, dynamic> draftRound = raw?['draftRound'] is Map
        ? Map<dynamic, dynamic>.from(raw!['draftRound'] as Map)
        : <dynamic, dynamic>{};
    final bool hasDraftRound =
        draftRound['player1Hits'] != null || draftRound['player2Hits'] != null;
    final int rawRoundIndex =
        (raw?['roundIndex'] as num?)?.toInt() ??
        ((raw?['history'] as List?)?.length ?? 0);
    return !hasDraftRound && (rawRoundIndex >= _totalRounds || _isMatchOver);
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

  List<_JylyRoundResult> _historyFromRaw(Map<dynamic, dynamic> raw) {
    final List<_JylyRoundResult> parsedHistory = <_JylyRoundResult>[];
    final dynamic historyRaw = raw['history'];
    if (historyRaw is! List) {
      return parsedHistory;
    }
    for (final item in historyRaw) {
      if (item is! Map) continue;
      parsedHistory.add(
        _JylyRoundResult(
          player1Hits: (item['player1Hits'] as num?)?.toInt() ?? 0,
          player2Hits: (item['player2Hits'] as num?)?.toInt() ?? 0,
          player1RoundScore: (item['player1RoundScore'] as num?)?.toInt() ?? 0,
          player2RoundScore: (item['player2RoundScore'] as num?)?.toInt() ?? 0,
          startingDistanceIndex1:
              (item['startingDistanceIndex1'] as num?)?.toInt() ?? 5,
          startingDistanceIndex2:
              (item['startingDistanceIndex2'] as num?)?.toInt() ?? 5,
          nextDistanceIndex1:
              (item['nextDistanceIndex1'] as num?)?.toInt() ?? 5,
          nextDistanceIndex2:
              (item['nextDistanceIndex2'] as num?)?.toInt() ?? 5,
          startingDistanceMeters1: (item['startingDistanceMeters1'] as num?)
              ?.toDouble(),
          startingDistanceMeters2: (item['startingDistanceMeters2'] as num?)
              ?.toDouble(),
          nextDistanceMeters1: (item['nextDistanceMeters1'] as num?)
              ?.toDouble(),
          nextDistanceMeters2: (item['nextDistanceMeters2'] as num?)
              ?.toDouble(),
        ),
      );
    }
    return parsedHistory;
  }

  double _averageDistanceMetersFromRaw(Map<dynamic, dynamic> raw) {
    final double storedDistance =
        (raw['distanceMeters'] as num?)?.toDouble() ?? 0;
    if (storedDistance > 0) {
      return storedDistance;
    }

    final SettingsProvider settings = Provider.of<SettingsProvider>(
      context,
      listen: false,
    );
    final List<_JylyRoundResult> history = _historyFromRaw(raw);
    if (history.isEmpty) {
      return _averageDistanceMeters(settings);
    }

    double total = 0;
    int count = 0;
    for (final round in history) {
      total +=
          round.startingDistanceMeters1 ??
          _distanceMetersForIndex(round.startingDistanceIndex1, settings);
      total +=
          round.startingDistanceMeters2 ??
          _distanceMetersForIndex(round.startingDistanceIndex2, settings);
      count += 2;
    }
    return count == 0 ? _averageDistanceMeters(settings) : total / count;
  }

  Future<Map<String, Object?>> _buildStandaloneJylyRoundSaveUpdates({
    required Map<dynamic, dynamic> raw,
    required String matchId,
    required DateTime playedAt,
  }) async {
    final Map<dynamic, dynamic> player1 = raw['player1'] is Map
        ? Map<dynamic, dynamic>.from(raw['player1'] as Map)
        : <dynamic, dynamic>{};
    final Map<dynamic, dynamic> player2 = raw['player2'] is Map
        ? Map<dynamic, dynamic>.from(raw['player2'] as Map)
        : <dynamic, dynamic>{};
    final Map<dynamic, dynamic> savedUsers = raw['roundsSavedUsers'] is Map
        ? Map<dynamic, dynamic>.from(raw['roundsSavedUsers'] as Map)
        : <dynamic, dynamic>{};
    final List<_JylyRoundResult> history = _historyFromRaw(raw);
    final bool isHandicap = raw['handicap'] == true;
    final String gameKey = (raw['type'] ?? _gameKey).toString();
    final String gameLabel = isHandicap
        ? 'Jyly HC'
        : (gameKey == 'jylylong' ? 'Jyly Long' : 'Jyly');
    final String matchPath = _matchesRef.child(matchId).path;
    final ScoreService scoreService = ScoreService();
    final Map<String, Object?> updates = <String, Object?>{};

    void appendRoundUpdate({
      required Map<dynamic, dynamic> playerRaw,
      required Map<dynamic, dynamic> opponentRaw,
      required List<int> hitsPerSequence,
      required List<int> distanceIndices,
    }) {
      final String playerUid = (playerRaw['uid'] ?? '').toString();
      if (!_isStandaloneRealPlayer(playerUid) ||
          savedUsers[playerUid] == true) {
        return;
      }
      if (hitsPerSequence.isEmpty) {
        return;
      }

      final List<int> hitsPerDst = List<int>.filled(12, 0);
      final List<int> puttsPerDst = List<int>.filled(12, 0);
      for (int i = 0; i < hitsPerSequence.length; i++) {
        final int distanceValue = _distanceValue(distanceIndices[i]);
        final int dstBucket = distanceValue - 4;
        if (dstBucket >= 0 && dstBucket < 12) {
          hitsPerDst[dstBucket] += hitsPerSequence[i];
          puttsPerDst[dstBucket] += 5;
        }
      }

      final int score = (playerRaw['score'] as num?)?.toInt() ?? 0;
      final int opponentScore = (opponentRaw['score'] as num?)?.toInt() ?? 0;
      final int totalHits = hitsPerSequence.fold<int>(0, (a, b) => a + b);
      final int totalPutts = hitsPerSequence.length * 5;
      final Round round = Round(
        uid: playerUid,
        date: playedAt,
        game: gameKey,
        dst: '',
        score: score,
        opponentScore: opponentScore,
        putts: totalPutts,
        hits: totalHits,
        misses: totalPutts - totalHits,
        percentHits: totalPutts == 0 ? 0 : (totalHits / totalPutts) * 100,
        hitsPerDst: hitsPerDst,
        puttsPerDst: puttsPerDst,
        hitsPerSequence: hitsPerSequence,
        puttsPerSequence: List<int>.filled(hitsPerSequence.length, 5),
        tags: <String>['$gameLabel match'],
        // Standalone match rounds are never rated; rating is applied at match level.
        rated: false,
        win: score > opponentScore,
      );
      final Map<String, dynamic> roundData = scoreService.buildRoundData(
        round,
        playedAt,
      );
      final String roundKey = 'standalone_${matchId}_$playerUid';
      final String countKey = 'standalone_count_${matchId}_$playerUid';
      updates['_dgputt2/$playerUid/$roundKey'] = <String, Object?>{
        ...roundData,
        'matchId': matchId,
        'source': 'standalone_$gameKey',
      };
      updates['_dgputt2/_rounds/$countKey'] = <String, Object?>{
        ...roundData,
        'user': playerUid,
        'matchId': matchId,
        'source': 'standalone_$gameKey',
      };
      updates['$matchPath/roundsSavedUsers/$playerUid'] = true;
      updates['$matchPath/roundsSavedAtUsers/$playerUid'] =
          ServerValue.timestamp;
    }

    final List<int> p1Hits = history.map((r) => r.player1Hits).toList();
    final List<int> p2Hits = history.map((r) => r.player2Hits).toList();
    final List<int> p1Distances = history
        .map((r) => r.startingDistanceIndex1)
        .toList();
    final List<int> p2Distances = history
        .map((r) => r.startingDistanceIndex2)
        .toList();

    appendRoundUpdate(
      playerRaw: player1,
      opponentRaw: player2,
      hitsPerSequence: p1Hits,
      distanceIndices: p1Distances,
    );
    appendRoundUpdate(
      playerRaw: player2,
      opponentRaw: player1,
      hitsPerSequence: p2Hits,
      distanceIndices: p2Distances,
    );

    return updates;
  }

  Future<StandaloneMatchRatingRequest?> _buildStandaloneJylyRatingRequest({
    required Map<dynamic, dynamic> raw,
    required String matchId,
  }) async {
    if (raw['rated'] != true || matchId.isEmpty) {
      return null;
    }
    final Map<dynamic, dynamic> player1 = raw['player1'] is Map
        ? Map<dynamic, dynamic>.from(raw['player1'] as Map)
        : <dynamic, dynamic>{};
    final Map<dynamic, dynamic> player2 = raw['player2'] is Map
        ? Map<dynamic, dynamic>.from(raw['player2'] as Map)
        : <dynamic, dynamic>{};
    final String player1Uid = (player1['uid'] ?? '').toString();
    final String player2Uid = (player2['uid'] ?? '').toString();
    if (!_isStandaloneRealPlayer(player1Uid) ||
        !_isStandaloneRealPlayer(player2Uid)) {
      return null;
    }

    final int score1 = (player1['score'] as num?)?.toInt() ?? 0;
    final int score2 = (player2['score'] as num?)?.toInt() ?? 0;
    final MatchOutcome outcomeForA = score1 == score2
        ? MatchOutcome.draw
        : (score1 > score2 ? MatchOutcome.win : MatchOutcome.loss);
    return StandaloneMatchRatingRequest(
      playerAId: player1Uid,
      playerBId: player2Uid,
      outcomeForA: outcomeForA,
      putts: PlayerRatingConfig.ratingPuttsJyly,
      avgDistanceMeters: _ratingDistanceMeters(raw: raw),
    );
  }

  StandaloneMatchFinalizationIndexData _buildStandaloneJylyIndexData({
    required Map<dynamic, dynamic> raw,
    required MatchRatingAudit? audit,
  }) {
    final Map<dynamic, dynamic> player1 = raw['player1'] is Map
        ? Map<dynamic, dynamic>.from(raw['player1'] as Map)
        : <dynamic, dynamic>{};
    final Map<dynamic, dynamic> player2 = raw['player2'] is Map
        ? Map<dynamic, dynamic>.from(raw['player2'] as Map)
        : <dynamic, dynamic>{};
    final String player1Name = (player1['displayName'] ?? _player1Name)
        .toString();
    final String player2Name = (player2['displayName'] ?? _player2Name)
        .toString();
    final int score1 = (player1['score'] as num?)?.toInt() ?? _score1;
    final int score2 = (player2['score'] as num?)?.toInt() ?? _score2;
    final bool isHandicap = raw['handicap'] == true;
    final int distanceIndex =
        (raw['distanceIndex'] as num?)?.toInt() ?? _distanceIndex1;
    final int player1DistanceIndex =
        (raw['player1DistanceIndex'] as num?)?.toInt() ?? distanceIndex;
    final int player2DistanceIndex =
        (raw['player2DistanceIndex'] as num?)?.toInt() ?? distanceIndex;
    final String? winnerName = score1 == score2
        ? null
        : (score1 > score2 ? player1Name : player2Name);
    return StandaloneMatchFinalizationIndexData(
      type: (raw['type'] ?? _gameKey).toString(),
      challengerUid: (player1['uid'] ?? _player1Uid).toString(),
      challengerName: player1Name,
      opponentUid: (player2['uid'] ?? _player2Uid).toString(),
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
      handicap: isHandicap ? true : null,
    );
  }

  Map<String, Object?> _buildStandaloneJylyCompletionUpdates({
    required Map<dynamic, dynamic> raw,
    required StandaloneMatchFinalizationIndexData indexData,
    required MatchRatingAudit? audit,
  }) {
    final SettingsProvider settings = Provider.of<SettingsProvider>(
      context,
      listen: false,
    );
    final Map<dynamic, dynamic> player1 = raw['player1'] is Map
        ? Map<dynamic, dynamic>.from(raw['player1'] as Map)
        : <dynamic, dynamic>{};
    final Map<dynamic, dynamic> player2 = raw['player2'] is Map
        ? Map<dynamic, dynamic>.from(raw['player2'] as Map)
        : <dynamic, dynamic>{};
    final int player1DistanceIndex =
        (player1['distanceIndex'] as num?)?.toInt() ?? _distanceIndex1;
    final int player2DistanceIndex =
        (player2['distanceIndex'] as num?)?.toInt() ?? _distanceIndex2;
    final bool isHandicap = raw['handicap'] == true;
    final int? player1MaxDistanceIndex =
        (player1['maxDistanceIndex'] as num?)?.toInt() ??
        (raw['player1DistanceIndex'] as num?)?.toInt();
    final int? player2MaxDistanceIndex =
        (player2['maxDistanceIndex'] as num?)?.toInt() ??
        (raw['player2DistanceIndex'] as num?)?.toInt();
    final String matchPath = _matchesRef
        .child(_standaloneMatchId(raw: raw))
        .path;

    return <String, Object?>{
      '$matchPath/updatedAt': ServerValue.timestamp,
      '$matchPath/status': 'finished',
      '$matchPath/finished': true,
      '$matchPath/started': true,
      '$matchPath/rated': raw['rated'] == true,
      if (isHandicap) '$matchPath/handicap': true,
      '$matchPath/gameMode': (raw['gameMode'] ?? _gameMode.name).toString(),
      '$matchPath/distanceIndex':
          (raw['distanceIndex'] as num?)?.toInt() ?? player1DistanceIndex,
      if (isHandicap) ...{
        '$matchPath/player1DistanceIndex': player1MaxDistanceIndex,
        '$matchPath/player2DistanceIndex': player2MaxDistanceIndex,
      },
      '$matchPath/roundIndex':
          (raw['roundIndex'] as num?)?.toInt() ?? _roundIndex,
      '$matchPath/winnerName': indexData.winnerName,
      '$matchPath/distanceMeters': _averageDistanceMetersFromRaw(raw),
      '$matchPath/player1/displayName': indexData.challengerName,
      '$matchPath/player1/score': indexData.player1Score,
      '$matchPath/player1/distanceIndex': player1DistanceIndex,
      if (isHandicap)
        '$matchPath/player1/maxDistanceIndex': player1MaxDistanceIndex,
      '$matchPath/player1/distanceMeters':
          (player1['distanceMeters'] as num?)?.toDouble() ??
          _distanceMetersForIndex(player1DistanceIndex, settings),
      '$matchPath/player2/displayName': indexData.opponentName,
      '$matchPath/player2/score': indexData.player2Score,
      '$matchPath/player2/distanceIndex': player2DistanceIndex,
      if (isHandicap)
        '$matchPath/player2/maxDistanceIndex': player2MaxDistanceIndex,
      '$matchPath/player2/distanceMeters':
          (player2['distanceMeters'] as num?)?.toDouble() ??
          _distanceMetersForIndex(player2DistanceIndex, settings),
      '$matchPath/history': raw['history'] is List
          ? raw['history']
          : _historyJson(),
      '$matchPath/draftRound': null,
    };
  }

  Future<CompeteMatchResultData?> _ensureStandaloneMatchFinalized({
    required bool persistCurrentState,
  }) async {
    final StandaloneMatchFinalizer? finalizer = _standaloneFinalizer;
    if (finalizer == null) {
      return null;
    }
    final Map<dynamic, dynamic>? finalizedRaw = await finalizer.ensureFinalized(
      persistCurrentState: persistCurrentState,
    );
    if (finalizedRaw == null || finalizedRaw.isEmpty) {
      return null;
    }
    return CompeteMatchResultData.fromMatchMap(raw: finalizedRaw);
  }

  void _registerRound() {
    if (_hits1 == null || _hits2 == null || _isMatchOver) return;

    final int startDistanceIndex1 = _distanceIndex1;
    final int startDistanceIndex2 = _distanceIndex2;
    final int player1Hits = _hits1!;
    final int player2Hits = _hits2!;
    final int player1RoundScore =
        player1Hits *
        (_isHandicapMatch
            ? _handicapPointsPerHit(
                distanceIndex: startDistanceIndex1,
                maxDistanceIndex: _handicapMaxDistanceIndex1,
              )
            : _distanceValue(startDistanceIndex1));
    final int player2RoundScore =
        player2Hits *
        (_isHandicapMatch
            ? _handicapPointsPerHit(
                distanceIndex: startDistanceIndex2,
                maxDistanceIndex: _handicapMaxDistanceIndex2,
              )
            : _distanceValue(startDistanceIndex2));
    final int nextDistanceIndex1 = _nextJylyDistanceIndex(
      player1Hits,
      maxDistanceIndex: _handicapMaxDistanceIndex1,
    );
    final int nextDistanceIndex2 = _nextJylyDistanceIndex(
      player2Hits,
      maxDistanceIndex: _handicapMaxDistanceIndex2,
    );
    final SettingsProvider settings = Provider.of<SettingsProvider>(
      context,
      listen: false,
    );

    setState(() {
      _score1 += player1RoundScore;
      _score2 += player2RoundScore;
      _history.add(
        _JylyRoundResult(
          player1Hits: player1Hits,
          player2Hits: player2Hits,
          player1RoundScore: player1RoundScore,
          player2RoundScore: player2RoundScore,
          startingDistanceIndex1: startDistanceIndex1,
          startingDistanceIndex2: startDistanceIndex2,
          nextDistanceIndex1: nextDistanceIndex1,
          nextDistanceIndex2: nextDistanceIndex2,
          startingDistanceMeters1: _distanceMetersForIndex(
            startDistanceIndex1,
            settings,
          ),
          startingDistanceMeters2: _distanceMetersForIndex(
            startDistanceIndex2,
            settings,
          ),
          nextDistanceMeters1: _distanceMetersForIndex(
            nextDistanceIndex1,
            settings,
          ),
          nextDistanceMeters2: _distanceMetersForIndex(
            nextDistanceIndex2,
            settings,
          ),
        ),
      );
      _distanceIndex1 = nextDistanceIndex1;
      _distanceIndex2 = nextDistanceIndex2;
      _hits1 = null;
      _hits2 = null;
      _selectedPlayerKey = _starterUid == _player2Uid ? 'player2' : 'player1';
      _selectedSetPage = math.max(0, _history.length - 1);
    });
    if (_isMatchOver) {
      unawaited(_handleLocalTerminalRound());
      return;
    }
    unawaited(_syncMatchRecord());
    unawaited(_advanceToNextSetAfterDelay());
  }

  Future<void> _handleLocalTerminalRound() async {
    final bool synced = await _syncMatchRecord();
    if (!synced) {
      return;
    }
    if (!mounted) {
      return;
    }
    _queueStandaloneResultPreviewIfNeeded();
  }

  void _enterScore(int hits) {
    if (_isMatchOver) return;

    setState(() {
      _standaloneResultFlow.suppressAutoPreview = false;
      if (_selectedPlayerKey == 'player1') {
        _hits1 = hits;
        if (_hits2 == null) {
          _selectedPlayerKey = 'player2';
        }
      } else {
        _hits2 = hits;
        if (_hits1 == null) {
          _selectedPlayerKey = 'player1';
        }
      }
    });

    if (_hits1 != null && _hits2 != null) {
      _registerRound();
      return;
    }
    unawaited(_syncMatchRecord());
  }

  void _goBack() {
    if (_selectedSetPage < _history.length) {
      _reopenHistoricalSetForEditing(_selectedSetPage);
      return;
    }

    if (_hits1 != null || _hits2 != null) {
      setState(() {
        if (_selectedPlayerKey == 'player1') {
          if (_hits1 != null) {
            _hits1 = null;
            return;
          }
          if (_hits2 != null) {
            _selectedPlayerKey = 'player2';
            _hits2 = null;
          }
          return;
        }

        if (_hits2 != null) {
          _hits2 = null;
          return;
        }
        if (_hits1 != null) {
          _selectedPlayerKey = 'player1';
          _hits1 = null;
        }
      });
      unawaited(_syncMatchRecord());
      return;
    }

    if (_history.isEmpty) return;

    final _JylyRoundResult lastRound = _history.removeLast();
    setState(() {
      _score1 -= lastRound.player1RoundScore;
      _score2 -= lastRound.player2RoundScore;
      _distanceIndex1 = lastRound.startingDistanceIndex1;
      _distanceIndex2 = lastRound.startingDistanceIndex2;
      _selectedPlayerKey = _starterUid == _player2Uid ? 'player2' : 'player1';
      _selectedSetPage = _history.length;
    });
    unawaited(_syncMatchRecord());
  }

  void _reopenHistoricalSetForEditing(
    int historyIndex, {
    bool clearSelectedHit = true,
  }) {
    if (historyIndex < 0 || historyIndex >= _history.length) return;

    final _JylyRoundResult target = _history[historyIndex];
    final List<_JylyRoundResult> retained = _history
        .take(historyIndex)
        .toList(growable: true);

    int rebuiltScore1 = 0;
    int rebuiltScore2 = 0;
    for (final round in retained) {
      rebuiltScore1 += round.player1RoundScore;
      rebuiltScore2 += round.player2RoundScore;
    }

    setState(() {
      _history
        ..clear()
        ..addAll(retained);
      _score1 = rebuiltScore1;
      _score2 = rebuiltScore2;
      _distanceIndex1 = target.startingDistanceIndex1;
      _distanceIndex2 = target.startingDistanceIndex2;
      _hits1 = target.player1Hits;
      _hits2 = target.player2Hits;
      if (clearSelectedHit) {
        if (_selectedPlayerKey == 'player1') {
          _hits1 = null;
        } else {
          _hits2 = null;
        }
      }
      _selectedSetPage = _history.length;
    });

    unawaited(_syncMatchRecord());
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _moveToSetPage(
        _selectedSetPage,
        duration: const Duration(milliseconds: 350),
      );
    });
  }

  Future<void> _advanceToNextSetAfterDelay() async {
    if (_isMatchOver) return;
    await Future<void>.delayed(const Duration(milliseconds: 700));
    if (!mounted || _isMatchOver) return;
    final int nextPage = _history.length;
    setState(() {
      _selectedSetPage = nextPage;
    });
    _moveToSetPage(nextPage, duration: const Duration(milliseconds: 350));
  }

  int _nextJylyDistanceIndex(int hits, {int? maxDistanceIndex}) {
    if (_isHandicapMatch) {
      final int maxIndex = _clampHandicapMaxDistanceIndex(
        maxDistanceIndex ?? _handicapMaxDistanceIndex,
      );
      return (maxIndex - 5 + hits.clamp(0, 5)).clamp(0, 11);
    }
    return hits.clamp(0, 5);
  }

  String _distanceLabel(int index, List<String> distances) {
    if (index >= 0 && index < distances.length) {
      return distances[index];
    }
    return '${index + 1}';
  }
}

class _JylyRoundResult {
  const _JylyRoundResult({
    required this.player1Hits,
    required this.player2Hits,
    required this.player1RoundScore,
    required this.player2RoundScore,
    required this.startingDistanceIndex1,
    required this.startingDistanceIndex2,
    required this.nextDistanceIndex1,
    required this.nextDistanceIndex2,
    this.startingDistanceMeters1,
    this.startingDistanceMeters2,
    this.nextDistanceMeters1,
    this.nextDistanceMeters2,
  });

  final int player1Hits;
  final int player2Hits;
  final int player1RoundScore;
  final int player2RoundScore;
  final int startingDistanceIndex1;
  final int startingDistanceIndex2;
  final int nextDistanceIndex1;
  final int nextDistanceIndex2;
  final double? startingDistanceMeters1;
  final double? startingDistanceMeters2;
  final double? nextDistanceMeters1;
  final double? nextDistanceMeters2;
}
