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
import 'package:dgputt/models/player_rating.dart';
import 'package:dgputt/models/round.dart';
import 'package:dgputt/providers/setting_provider.dart';
import 'package:dgputt/screens/compete/matches/match_format_registry.dart';
import 'package:dgputt/screens/compete/matches/match_guest_setup.dart';
import 'package:dgputt/screens/compete/matches/match_setup_coordinator.dart';
import 'package:dgputt/screens/compete/matches/new_match_screen.dart';
import 'package:dgputt/screens/compete/matches/standalone_match_result_flow.dart';
import 'package:dgputt/screens/compete/matches/widgets/match_start_failure.dart';
import 'package:dgputt/screens/compete/matches/widgets/compete_match_result_screen.dart';
import 'package:dgputt/services/compete/compete_match_service.dart';
import 'package:dgputt/services/compete/rating/player_rating_config.dart';
import 'package:dgputt/services/compete/rating/player_rating_engine.dart';
import 'package:dgputt/services/compete/standalone_match_finalizer.dart';
import 'package:dgputt/services/data/save_round.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

class SevensMatchScreen extends StatefulWidget {
  const SevensMatchScreen({
    super.key,
    this.existingMatchId,
    this.existingChallengeId,
    this.standaloneDistanceIndex,
    this.standaloneHandicap,
    this.standalonePlayer1DistanceIndex,
    this.standalonePlayer2DistanceIndex,
    this.guestSetup,
  });

  final String? existingMatchId;
  final String? existingChallengeId;
  final int? standaloneDistanceIndex;
  final bool? standaloneHandicap;
  final int? standalonePlayer1DistanceIndex;
  final int? standalonePlayer2DistanceIndex;

  /// When set, the setup view is skipped and the guest match starts directly.
  final MatchGuestSetup? guestSetup;

  @override
  State<SevensMatchScreen> createState() => _SevensMatchScreenState();
}

class _SevensMatchScreenState extends State<SevensMatchScreen> {
  final DatabaseReference _db = FirebaseDatabase.instance.ref();
  late final MatchSetupCoordinator _setup = MatchSetupCoordinator(
    db: _db,
    onChanged: () {
      if (mounted) setState(() {});
    },
  );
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
    if (matchId == null || matchId.isEmpty) return null;
    return StandaloneMatchFinalizer(
      db: _db,
      matchRef: _matchesRef.child(matchId),
      delegate: StandaloneMatchFinalizationDelegate(
        persistCurrentState: _syncMatchRecord,
        buildRoundSaveUpdates: _buildStandaloneSevensRoundSaveUpdates,
        buildRatingRequest: _buildStandaloneSevensRatingRequest,
        buildIndexData: _buildStandaloneSevensIndexData,
        buildCompletionUpdates: _buildStandaloneSevensCompletionUpdates,
        hasDefinedTerminalOutcome: _standaloneHasDefinedTerminalOutcome,
        roundsSavedForAllPlayers: _standaloneSavedRoundsForAllPlayers,
        resolveChallengeId: _resolveStandaloneChallengeId,
      ),
    );
  }

  int _score1 = 0;
  int _score2 = 0;
  int _board = 0;
  int _losingScore = 7;
  bool _isHandicapMatch = false;
  int _distanceIndex = 4;
  int _distanceIndex1 = 4;
  int _distanceIndex2 = 4;
  int? _p1DistanceIdx;
  int? _p2DistanceIdx;

  int get _sharedDistanceIndex =>
      widget.standaloneDistanceIndex ?? _distanceIndex;

  String _currentTurnUid = '';
  List<_SevensPutt> _putts = <_SevensPutt>[];
  String _winnerUid = '';

  bool _matchStarted = false;
  bool _isFinishing = false;
  bool _isRatedMatch = true;

  String _player2Uid = '';
  String _player2Name = 'Player 2';
  String? _matchId;
  String _challengeId = '';

  final StandaloneMatchResultFlowController _standaloneResultFlow =
      StandaloneMatchResultFlowController();

  @override
  void initState() {
    super.initState();
    _isHandicapMatch = widget.standaloneHandicap ?? false;
    _p1DistanceIdx = widget.standalonePlayer1DistanceIndex;
    _p2DistanceIdx = widget.standalonePlayer2DistanceIndex;
    _applyGuestSetup();
    _bootstrapSetup();
  }

  void _applyGuestSetup() {
    final MatchGuestSetup? guest = widget.guestSetup;
    if (guest == null) return;
    _isHandicapMatch = guest.isHandicap;
    _isRatedMatch = false;
    _distanceIndex = guest.distanceIndex ?? _distanceIndex;
    _distanceIndex1 = guest.player1DistanceIndex ?? _distanceIndex;
    _distanceIndex2 = guest.player2DistanceIndex ?? _distanceIndex;
  }

  @override
  void dispose() {
    _matchSubscription?.cancel();
    _setup.dispose();
    super.dispose();
  }

  Future<void> _bootstrapSetup() async {
    final MatchGuestSetup? guest = widget.guestSetup;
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
        final Map<dynamic, dynamic> raw = await _hydrateSevensDistanceFields(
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
            Map<dynamic, dynamic>.from(event.snapshot.value! as Map),
          );
        });
      } else if (mounted) {
        showMatchStartFailure(context);
      }
    } catch (_) {
      if (mounted) showMatchStartFailure(context);
    }
  }

  Future<Map<dynamic, dynamic>> _hydrateSevensDistanceFields({
    required String matchId,
    required Map<dynamic, dynamic> raw,
  }) async {
    if ((raw['type'] ?? '').toString() != 'sevens') return raw;

    final bool hasSharedDistance =
        CompeteMatchService.intFromRaw(raw['distanceIndex']) != null;
    final bool hasPlayer1Distance =
        CompeteMatchService.intFromRaw(raw['player1DistanceIndex']) != null;
    final bool hasPlayer2Distance =
        CompeteMatchService.intFromRaw(raw['player2DistanceIndex']) != null;
    final bool hasLosingScore =
        CompeteMatchService.intFromRaw(raw['losingScore']) != null;
    if (hasSharedDistance &&
        hasPlayer1Distance &&
        hasPlayer2Distance &&
        hasLosingScore) {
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
      final int? sharedDistance =
          CompeteMatchService.intFromRaw(raw['distanceIndex']) ??
          CompeteMatchService.intFromRaw(challenge['distanceIndex']);
      final int? player1Distance =
          CompeteMatchService.intFromRaw(raw['player1DistanceIndex']) ??
          CompeteMatchService.intFromRaw(challenge['player1DistanceIndex']) ??
          sharedDistance;
      final int? player2Distance =
          CompeteMatchService.intFromRaw(raw['player2DistanceIndex']) ??
          CompeteMatchService.intFromRaw(challenge['player2DistanceIndex']) ??
          sharedDistance;
      final int? losingScore =
          CompeteMatchService.intFromRaw(raw['losingScore']) ??
          CompeteMatchService.intFromRaw(challenge['losingScore']);
      final bool isHandicap =
          raw['handicap'] == true || challenge['handicap'] == true;

      final Map<dynamic, dynamic> hydrated = Map<dynamic, dynamic>.from(raw);
      final Map<String, Object?> updates = <String, Object?>{};
      if (!hasSharedDistance && player1Distance != null) {
        hydrated['distanceIndex'] = player1Distance;
        updates['distanceIndex'] = player1Distance;
      }
      if (!hasPlayer1Distance && player1Distance != null) {
        hydrated['player1DistanceIndex'] = player1Distance;
        updates['player1DistanceIndex'] = player1Distance;
      }
      if (!hasPlayer2Distance && player2Distance != null) {
        hydrated['player2DistanceIndex'] = player2Distance;
        updates['player2DistanceIndex'] = player2Distance;
      }
      if (!hasLosingScore && losingScore != null) {
        hydrated['losingScore'] = losingScore;
        updates['losingScore'] = losingScore;
      }
      if (isHandicap && raw['handicap'] != true) {
        hydrated['handicap'] = true;
        updates['handicap'] = true;
      }
      if (updates.isNotEmpty) {
        await _matchesRef.child(matchId).update(updates);
      }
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

    final Map<dynamic, dynamic> player1 = raw['player1'] is Map
        ? Map<dynamic, dynamic>.from(raw['player1'] as Map)
        : <dynamic, dynamic>{};
    final Map<dynamic, dynamic> player2 = raw['player2'] is Map
        ? Map<dynamic, dynamic>.from(raw['player2'] as Map)
        : <dynamic, dynamic>{};
    final List<_SevensPutt> parsedPutts = _puttsFromRaw(raw);
    final String starterUid = (raw['starterUid'] ?? '').toString();

    if (!mounted) return;
    setState(() {
      _matchId = (raw['id'] ?? widget.existingMatchId ?? '').toString();
      _challengeId = (raw['challengeId'] ?? _challengeId).toString();
      _player1Uid = (player1['uid'] ?? '').toString();
      _player1Name = (player1['displayName'] ?? _player1Name).toString();
      _player2Uid = (player2['uid'] ?? '').toString();
      _player2Name = (player2['displayName'] ?? _player2Name).toString();
      _score1 = CompeteMatchService.intFromRaw(player1['score']) ?? 0;
      _score2 = CompeteMatchService.intFromRaw(player2['score']) ?? 0;
      _board = CompeteMatchService.intFromRaw(raw['board']) ?? 0;
      _losingScore =
          CompeteMatchService.intFromRaw(raw['losingScore']) ?? _losingScore;
      _isHandicapMatch = raw['handicap'] == true;
      _p1DistanceIdx =
          CompeteMatchService.intFromRaw(raw['player1DistanceIndex']) ??
          CompeteMatchService.intFromRaw(player1['distanceIndex']) ??
          _p1DistanceIdx;
      _p2DistanceIdx =
          CompeteMatchService.intFromRaw(raw['player2DistanceIndex']) ??
          CompeteMatchService.intFromRaw(player2['distanceIndex']) ??
          _p2DistanceIdx;
      _starterUid = starterUid.isNotEmpty ? starterUid : _player1Uid;
      _currentTurnUid = (raw['currentTurn'] ?? _starterUid).toString();
      _winnerUid = (raw['winnerUid'] ?? '').toString();
      _putts = parsedPutts;
      _matchStarted = true;
      _isRatedMatch = raw['rated'] != false;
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
          updateState: (fn) {
            if (mounted) setState(fn);
          },
          canOpenPreview: _matchStarted && _isMatchOver,
          buildPreview: _buildSevensPreviewResult,
          onCompleteMatch: _saveMatchAndLoadResult,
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
        _undoLastPutt();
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
    final int sharedIdx = _sharedDistanceIndex;
    return NewMatchPrefill.fromViewer(
      formatType: MatchFormatRegistry.sevens,
      settingMode: MatchSettingMode.of(
        isHandicap: _isHandicapMatch,
        isRated: _isRatedMatch,
      ),
      viewerUid: FirebaseAuth.instance.currentUser?.uid ?? '',
      player1Uid: _player1Uid,
      player1Name: _player1Name,
      player2Uid: _player2Uid,
      player2Name: _player2Name,
      distanceIndex: sharedIdx,
      player1DistanceIndex: _p1DistanceIdx ?? sharedIdx,
      player2DistanceIndex: _p2DistanceIdx ?? sharedIdx,
    );
  }

  Future<void> _startReplayMatch() async {
    final String currentUid = FirebaseAuth.instance.currentUser?.uid ?? '';
    final String challengerUid =
        currentUid.isNotEmpty && currentUid == _player2Uid
        ? _player2Uid
        : _player1Uid;
    final String challengerName = challengerUid == _player1Uid
        ? _player1Name
        : _player2Name;
    final String opponentUid = challengerUid == _player1Uid
        ? _player2Uid
        : _player1Uid;
    final String opponentName = opponentUid == _player1Uid
        ? _player1Name
        : _player2Name;
    if (challengerUid.isEmpty || opponentUid.isEmpty) return;

    final DatabaseReference matchRef = _matchesRef.push();
    final String matchId =
        matchRef.key ?? DateTime.now().millisecondsSinceEpoch.toString();
    final String starterUid = math.Random().nextBool()
        ? challengerUid
        : opponentUid;
    final int replayP1Idx = _p1DistanceIdx ?? _sharedDistanceIndex;
    final int replayP2Idx = _p2DistanceIdx ?? _sharedDistanceIndex;

    await matchRef.set({
      'id': matchId,
      'type': 'sevens',
      'context': 'standalone',
      'createdBy': challengerUid,
      'createdAt': ServerValue.timestamp,
      'updatedAt': ServerValue.timestamp,
      'status': 'active',
      'rated': _isHandicapMatch ? false : _isRatedMatch,
      'losingScore': _losingScore,
      if (_isHandicapMatch) 'handicap': true,
      'distanceIndex': replayP1Idx,
      'player1DistanceIndex': replayP1Idx,
      'player2DistanceIndex': replayP2Idx,
      'starterUid': starterUid,
      'currentTurn': starterUid,
      'board': 0,
      'started': true,
      'finished': false,
      'player1': {
        'uid': challengerUid,
        'displayName': challengerName,
        'score': 0,
      },
      'player2': {'uid': opponentUid, 'displayName': opponentName, 'score': 0},
      'putts': <dynamic>[],
    });
    await CompeteMatchService.upsertMatchesDataForUsers(
      db: _db,
      matchId: matchId,
      challengeId: '',
      type: 'sevens',
      status: 'active',
      challengerUid: challengerUid,
      challengerName: challengerName,
      opponentUid: opponentUid,
      opponentName: opponentName,
      started: true,
      finished: false,
      player1Score: 0,
      player2Score: 0,
      distanceIndex: replayP1Idx,
      player1DistanceIndex: replayP1Idx,
      player2DistanceIndex: replayP2Idx,
      rated: _isHandicapMatch ? false : _isRatedMatch,
      handicap: _isHandicapMatch ? true : null,
    );

    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => SevensMatchScreen(
          existingMatchId: matchId,
          standaloneDistanceIndex: replayP1Idx,
          standaloneHandicap: _isHandicapMatch,
          standalonePlayer1DistanceIndex: replayP1Idx,
          standalonePlayer2DistanceIndex: replayP2Idx,
        ),
      ),
    );
  }

  void _enterScore(int v) {
    if (_isMatchOver) return;
    if (v == 0) {
      _onMiss();
    } else {
      _onHit();
    }
  }

  void _onHit() {
    setState(() {
      _standaloneResultFlow.suppressAutoPreview = false;
      _putts.add(
        _SevensPutt(
          uid: _currentTurnUid,
          result: 'hit',
          boardBefore: _board,
          boardAfter: _board + 1,
          penaltyPoints: 0,
        ),
      );
      _board += 1;
      _currentTurnUid = _otherUid(_currentTurnUid);
    });
    unawaited(_syncMatchRecord());
  }

  void _onMiss() {
    final int penalty = _board;
    final bool isPlayer1Turn = _currentTurnUid == _player1Uid;
    setState(() {
      _standaloneResultFlow.suppressAutoPreview = false;
      _putts.add(
        _SevensPutt(
          uid: _currentTurnUid,
          result: 'miss',
          boardBefore: _board,
          boardAfter: 0,
          penaltyPoints: penalty,
        ),
      );
      if (isPlayer1Turn) {
        _score1 += penalty;
      } else {
        _score2 += penalty;
      }
      _board = 0;
      _currentTurnUid = _otherUid(_currentTurnUid);
      if (_score1 >= _losingScore && _score2 >= _losingScore) {
        _winnerUid = _score1 <= _score2 ? _player1Uid : _player2Uid;
      } else if (_score1 >= _losingScore) {
        _winnerUid = _player2Uid;
      } else if (_score2 >= _losingScore) {
        _winnerUid = _player1Uid;
      }
    });

    if (_isMatchOver) {
      unawaited(_handleLocalTerminalPutt());
    } else {
      unawaited(_syncMatchRecord());
    }
  }

  Future<void> _handleLocalTerminalPutt() async {
    final bool synced = await _syncMatchRecord();
    if (!synced || !mounted) return;
    _queueStandaloneResultPreviewIfNeeded();
  }

  void _undoLastPutt() {
    if (_putts.isEmpty) return;
    final _SevensPutt last = _putts.removeLast();
    setState(() {
      _standaloneResultFlow.suppressAutoPreview = true;
      _winnerUid = '';
      _board = last.boardBefore;
      _currentTurnUid = last.uid;
      if (last.result == 'miss') {
        if (last.uid == _player1Uid) {
          _score1 -= last.penaltyPoints;
        } else {
          _score2 -= last.penaltyPoints;
        }
      }
    });
    unawaited(_syncMatchRecord());
  }

  bool get _isMatchOver => _winnerUid.isNotEmpty;

  bool get _canChangeStarter =>
      _matchStarted && _putts.isEmpty && !_isMatchOver && !_isFinishing;

  String _otherUid(String uid) =>
      uid == _player1Uid ? _player2Uid : _player1Uid;

  String get _winnerName {
    if (_winnerUid == _player1Uid) return _player1Name;
    if (_winnerUid == _player2Uid) return _player2Name;
    return '';
  }

  void _selectStarter(String uid) {
    if (!_canChangeStarter || uid.isEmpty || uid == _currentTurnUid) return;
    setState(() {
      _starterUid = uid;
      _currentTurnUid = uid;
    });
    unawaited(_syncMatchRecord());
  }

  Future<bool> _syncMatchRecord({
    String? standaloneStatusOverride,
    bool syncLocalState = true,
  }) async {
    final String? matchId = _matchId;
    if (!_matchStarted || matchId == null) return false;

    final String winner = _winnerName;
    try {
      await _matchesRef.child(matchId).update({
        'updatedAt': ServerValue.timestamp,
        'status': standaloneStatusOverride ?? 'active',
        'finished': false,
        'started': true,
        'rated': _isRatedMatch,
        'losingScore': _losingScore,
        if (_isHandicapMatch) 'handicap': true,
        'distanceIndex': _p1DistanceIdx ?? _sharedDistanceIndex,
        'player1DistanceIndex': _p1DistanceIdx ?? _sharedDistanceIndex,
        'player2DistanceIndex': _p2DistanceIdx ?? _sharedDistanceIndex,
        'starterUid': _starterUid,
        'board': _board,
        'currentTurn': _currentTurnUid,
        'winnerUid': _winnerUid.isEmpty ? null : _winnerUid,
        'winnerName': winner.isEmpty ? null : winner,
        'player1/score': _score1,
        'player2/score': _score2,
        'putts': _puttsJson(),
      });
      await CompeteMatchService.upsertByUserForUsers(
        db: _db,
        matchId: matchId,
        challengeId: _challengeId,
        type: 'sevens',
        status: standaloneStatusOverride ?? 'active',
        challengerUid: _player1Uid,
        challengerName: _player1Name,
        opponentUid: _player2Uid,
        opponentName: _player2Name,
        started: true,
        finished: false,
        player1Score: _score1,
        player2Score: _score2,
        winnerName: winner.isEmpty ? null : winner,
        rated: _isRatedMatch,
        distanceIndex: _p1DistanceIdx ?? _sharedDistanceIndex,
        player1DistanceIndex: _p1DistanceIdx ?? _sharedDistanceIndex,
        player2DistanceIndex: _p2DistanceIdx ?? _sharedDistanceIndex,
        handicap: _isHandicapMatch ? true : null,
      );
      return true;
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: AppText.bodySmall('Failed to sync match: $error')),
        );
      }
      return false;
    }
  }

  Future<CompeteMatchResultData> _buildSevensPreviewResult() async {
    final String winnerKey;
    if (_winnerUid == _player1Uid) {
      winnerKey = 'player1';
    } else if (_winnerUid == _player2Uid) {
      winnerKey = 'player2';
    } else {
      winnerKey = '';
    }
    final String winnerName = switch (winnerKey) {
      'player1' => _player1Name,
      'player2' => _player2Name,
      _ => '',
    };
    final MatchOutcome outcome = _score1 < _score2
        ? MatchOutcome.win
        : (_score1 > _score2 ? MatchOutcome.loss : MatchOutcome.draw);
    final CompeteMatchPreviewRatings? previewRatings =
        await _loadSevensRatingPreview(outcome);

    return CompeteMatchResultData(
      gameLabel: 'Sevens',
      isRated: _isRatedMatch,
      isDraw: winnerKey.isEmpty,
      winnerName: winnerName,
      isFinalized: false,
      player1: CompeteMatchPlayerResult(
        uid: _player1Uid,
        displayName: _player1Name,
        score: _score1,
        isWinner: winnerKey == 'player1',
        ratingChange: previewRatings?.player1,
      ),
      player2: CompeteMatchPlayerResult(
        uid: _player2Uid,
        displayName: _player2Name,
        score: _score2,
        isWinner: winnerKey == 'player2',
        ratingChange: previewRatings?.player2,
      ),
    );
  }

  Future<CompeteMatchPreviewRatings?> _loadSevensRatingPreview(
    MatchOutcome outcome,
  ) async {
    if (!_isRatedMatch) return null;
    if (!_isStandaloneRealPlayer(_player1Uid) ||
        !_isStandaloneRealPlayer(_player2Uid)) {
      return null;
    }
    try {
      final SettingsProvider settings = Provider.of<SettingsProvider>(
        context,
        listen: false,
      );
      final int d1 = _p1DistanceIdx ?? _sharedDistanceIndex;
      final int d2 = _p2DistanceIdx ?? _sharedDistanceIndex;
      final double avgDist =
          (settings.meterDistanceForFullIndex(d1) +
              settings.meterDistanceForFullIndex(d2)) /
          2.0;
      final List<DataSnapshot> snaps = await Future.wait([
        _db.child('_competeMatches/ratings/$_player1Uid').get(),
        _db.child('_competeMatches/ratings/$_player2Uid').get(),
      ]);

      PlayerRating fromSnap(DataSnapshot s, String uid) {
        final Map<dynamic, dynamic> raw = s.value is Map
            ? Map<dynamic, dynamic>.from(s.value! as Map)
            : <dynamic, dynamic>{};
        if (raw.isNotEmpty) return PlayerRating.fromJson(uid, raw);
        final DateTime now = DateTime.now();
        return PlayerRating(
          playerId: uid,
          rating: PlayerRatingConfig.initialRating,
          ratedMatchesPlayed: 0,
          provisionalConfidence: PlayerRatingEngine.computePlayerConfidence(0),
          createdAt: now,
          updatedAt: now,
        );
      }

      final PlayerRating p1 = fromSnap(snaps[0], _player1Uid);
      final PlayerRating p2 = fromSnap(snaps[1], _player2Uid);
      final RatingUpdateResult r = PlayerRatingEngine.computeRatingUpdate(
        ratingA: p1.rating,
        ratingB: p2.rating,
        ratedMatchesPlayedA: p1.ratedMatchesPlayed,
        ratedMatchesPlayedB: p2.ratedMatchesPlayed,
        outcomeForA: outcome,
        putts: PlayerRatingConfig.ratingPuttsSevens,
        avgDistanceMeters: avgDist,
      );

      return CompeteMatchPreviewRatings(
        player1: CompeteMatchPlayerRatingChange(
          oldRating: r.ratingAOld,
          newRating: r.newRatingA,
          delta: r.newRatingA - r.ratingAOld,
        ),
        player2: CompeteMatchPlayerRatingChange(
          oldRating: r.ratingBOld,
          newRating: r.newRatingB,
          delta: r.newRatingB - r.ratingBOld,
        ),
      );
    } catch (_) {
      return null;
    }
  }

  Future<CompeteMatchResultData?> _saveMatchAndLoadResult() async {
    if (_isFinishing) return null;
    final String? matchId = _matchId;
    if (!_matchStarted || matchId == null) return null;
    final Map<dynamic, dynamic> raw =
        await _standaloneFinalizer?.loadMatchRaw() ?? <dynamic, dynamic>{};
    if (!_standaloneHasDefinedTerminalOutcome(raw: raw)) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: AppText.bodySmall('Match is not over yet.')),
        );
      }
      unawaited(_standaloneResultFlow.dismissDialogIfNeeded(state: this));
      return null;
    }

    setState(() => _isFinishing = true);
    try {
      final CompeteMatchResultData? saved =
          await _ensureStandaloneMatchFinalized(persistCurrentState: true);
      if (saved != null) {
        _standaloneResultFlow.didAutoOpenFinalizedResult = true;
        return saved;
      }
      return (await _buildSevensPreviewResult()).copyWith(isFinalized: true);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: AppText.bodySmall('Failed to save match: $error')),
        );
      }
      return null;
    } finally {
      if (mounted) setState(() => _isFinishing = false);
    }
  }

  Future<CompeteMatchResultData?> _ensureStandaloneMatchFinalized({
    required bool persistCurrentState,
  }) async {
    final StandaloneMatchFinalizer? finalizer = _standaloneFinalizer;
    if (finalizer == null) return null;
    final Map<dynamic, dynamic>? finalizedRaw = await finalizer.ensureFinalized(
      persistCurrentState: persistCurrentState,
    );
    if (finalizedRaw == null || finalizedRaw.isEmpty) return null;
    return CompeteMatchResultData.fromMatchMap(raw: finalizedRaw);
  }

  bool _isStandaloneRealPlayer(String? uid) {
    if (uid == null || uid.isEmpty) return false;
    if (uid == 'BYE') return false;
    if (uid.startsWith('dummy_')) return false;
    return true;
  }

  String _standaloneMatchId({Map<dynamic, dynamic>? raw}) {
    final String rawId = raw?['id']?.toString() ?? '';
    if (rawId.isNotEmpty) return rawId;
    return _matchId ?? widget.existingMatchId ?? '';
  }

  String _resolveStandaloneChallengeId(Map<dynamic, dynamic> raw) {
    final String rawId = (raw['challengeId'] ?? '').toString();
    return rawId.isNotEmpty ? rawId : _challengeId;
  }

  bool _standaloneHasDefinedTerminalOutcome({Map<dynamic, dynamic>? raw}) {
    if ((raw?['status'] ?? '').toString() == 'cancelled') return true;
    if (raw != null) {
      final String winnerUid = (raw['winnerUid'] ?? '').toString();
      if (winnerUid.isNotEmpty) return true;
      final Map<dynamic, dynamic> p1 = raw['player1'] is Map
          ? Map<dynamic, dynamic>.from(raw['player1'] as Map)
          : <dynamic, dynamic>{};
      final Map<dynamic, dynamic> p2 = raw['player2'] is Map
          ? Map<dynamic, dynamic>.from(raw['player2'] as Map)
          : <dynamic, dynamic>{};
      final int s1 = CompeteMatchService.intFromRaw(p1['score']) ?? 0;
      final int s2 = CompeteMatchService.intFromRaw(p2['score']) ?? 0;
      final int ls =
          CompeteMatchService.intFromRaw(raw['losingScore']) ?? _losingScore;
      return s1 >= ls || s2 >= ls;
    }
    return _isMatchOver;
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
    if (realPlayers.isEmpty) return true;
    return realPlayers.every((uid) => savedUsers[uid] == true);
  }

  Future<Map<String, Object?>> _buildStandaloneSevensRoundSaveUpdates({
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
    final List<_SevensPutt> allPutts = _puttsFromRaw(raw);
    final bool isRatedMatch = raw['rated'] == true;
    final bool isHandicap = raw['handicap'] == true;
    final String matchPath = _matchesRef.child(matchId).path;
    final ScoreService scoreService = ScoreService();
    final Map<String, Object?> updates = <String, Object?>{};
    final int sharedIdx =
        CompeteMatchService.intFromRaw(raw['distanceIndex']) ??
        _sharedDistanceIndex;
    final int p1DistIdx =
        CompeteMatchService.intFromRaw(raw['player1DistanceIndex']) ??
        sharedIdx;
    final int p2DistIdx =
        CompeteMatchService.intFromRaw(raw['player2DistanceIndex']) ??
        sharedIdx;

    void appendPlayerUpdate(
      Map<dynamic, dynamic> playerRaw,
      Map<dynamic, dynamic> opponentRaw,
      int distanceIdx,
    ) {
      final String playerUid = (playerRaw['uid'] ?? '').toString();
      if (!_isStandaloneRealPlayer(playerUid) ||
          savedUsers[playerUid] == true) {
        return;
      }
      final List<_SevensPutt> playerPutts = allPutts
          .where((p) => p.uid == playerUid)
          .toList();
      if (playerPutts.isEmpty) return;
      final int hits = playerPutts.where((p) => p.result == 'hit').length;
      final int misses = playerPutts.where((p) => p.result == 'miss').length;
      final int totalPutts = hits + misses;
      final int score = CompeteMatchService.intFromRaw(playerRaw['score']) ?? 0;
      final int opponentScore =
          CompeteMatchService.intFromRaw(opponentRaw['score']) ?? 0;
      final int clampedDistanceIndex = distanceIdx.clamp(0, 11);
      final List<int> hitsPerDst = List<int>.filled(12, 0);
      final List<int> puttsPerDst = List<int>.filled(12, 0);
      hitsPerDst[clampedDistanceIndex] = hits;
      puttsPerDst[clampedDistanceIndex] = totalPutts;
      final Round round = Round(
        uid: playerUid,
        date: playedAt,
        game: 'sevens',
        dst: clampedDistanceIndex.toString(),
        score: score,
        opponentScore: opponentScore,
        putts: totalPutts,
        hits: hits,
        misses: misses,
        percentHits: totalPutts == 0 ? 0.0 : (hits / totalPutts) * 100.0,
        hitsPerDst: hitsPerDst,
        puttsPerDst: puttsPerDst,
        hitsPerSequence: playerPutts
            .map((p) => p.result == 'hit' ? 1 : 0)
            .toList(),
        puttsPerSequence: List<int>.filled(playerPutts.length, 1),
        tags: <String>[isHandicap ? 'Sevens HC match' : 'Sevens match'],
        rated: isRatedMatch,
        win: score < opponentScore,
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
        'source': 'standalone_sevens',
      };
      updates['_dgputt2/_rounds/$countKey'] = <String, Object?>{
        ...roundData,
        'user': playerUid,
        'matchId': matchId,
        'source': 'standalone_sevens',
      };
      updates['$matchPath/roundsSavedUsers/$playerUid'] = true;
      updates['$matchPath/roundsSavedAtUsers/$playerUid'] =
          ServerValue.timestamp;
    }

    appendPlayerUpdate(player1, player2, p1DistIdx);
    appendPlayerUpdate(player2, player1, p2DistIdx);
    return updates;
  }

  Future<StandaloneMatchRatingRequest?> _buildStandaloneSevensRatingRequest({
    required Map<dynamic, dynamic> raw,
    required String matchId,
  }) async {
    if (raw['rated'] != true || matchId.isEmpty) return null;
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

    final int score1 = CompeteMatchService.intFromRaw(player1['score']) ?? 0;
    final int score2 = CompeteMatchService.intFromRaw(player2['score']) ?? 0;
    final MatchOutcome outcomeForA = score1 < score2
        ? MatchOutcome.win
        : (score1 > score2 ? MatchOutcome.loss : MatchOutcome.draw);
    final SettingsProvider settings = Provider.of<SettingsProvider>(
      context,
      listen: false,
    );
    final int sharedIdx =
        CompeteMatchService.intFromRaw(raw['distanceIndex']) ??
        _sharedDistanceIndex;
    final int d1Idx =
        CompeteMatchService.intFromRaw(raw['player1DistanceIndex']) ??
        sharedIdx;
    final int d2Idx =
        CompeteMatchService.intFromRaw(raw['player2DistanceIndex']) ??
        sharedIdx;
    final double avgDistanceMeters =
        (settings.meterDistanceForFullIndex(d1Idx) +
            settings.meterDistanceForFullIndex(d2Idx)) /
        2.0;

    return StandaloneMatchRatingRequest(
      playerAId: player1Uid,
      playerBId: player2Uid,
      outcomeForA: outcomeForA,
      putts: PlayerRatingConfig.ratingPuttsSevens,
      avgDistanceMeters: avgDistanceMeters,
    );
  }

  StandaloneMatchFinalizationIndexData _buildStandaloneSevensIndexData({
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
    final int score1 =
        CompeteMatchService.intFromRaw(player1['score']) ?? _score1;
    final int score2 =
        CompeteMatchService.intFromRaw(player2['score']) ?? _score2;
    final int distanceIndex =
        CompeteMatchService.intFromRaw(raw['distanceIndex']) ??
        _sharedDistanceIndex;
    final int player1DistanceIndex =
        CompeteMatchService.intFromRaw(raw['player1DistanceIndex']) ??
        distanceIndex;
    final int player2DistanceIndex =
        CompeteMatchService.intFromRaw(raw['player2DistanceIndex']) ??
        distanceIndex;
    final String? winnerName = score1 == score2
        ? null
        : (score1 < score2 ? player1Name : player2Name);

    return StandaloneMatchFinalizationIndexData(
      type: 'sevens',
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
      handicap: raw['handicap'] == true ? true : null,
    );
  }

  Map<String, Object?> _buildStandaloneSevensCompletionUpdates({
    required Map<dynamic, dynamic> raw,
    required StandaloneMatchFinalizationIndexData indexData,
    required MatchRatingAudit? audit,
  }) {
    final String matchPath = _matchesRef
        .child(_standaloneMatchId(raw: raw))
        .path;
    final int score1 = indexData.player1Score ?? 0;
    final int score2 = indexData.player2Score ?? 0;
    final bool player1IsWinner = score1 < score2;
    final bool player2IsWinner = score2 < score1;
    final String winnerUid = player1IsWinner
        ? indexData.challengerUid
        : (player2IsWinner ? indexData.opponentUid : '');
    final bool isHandicap = raw['handicap'] == true;
    final int sharedIdx =
        CompeteMatchService.intFromRaw(raw['distanceIndex']) ??
        _sharedDistanceIndex;
    final int p1DistIdx =
        CompeteMatchService.intFromRaw(raw['player1DistanceIndex']) ??
        sharedIdx;
    final int p2DistIdx =
        CompeteMatchService.intFromRaw(raw['player2DistanceIndex']) ??
        sharedIdx;

    return <String, Object?>{
      '$matchPath/updatedAt': ServerValue.timestamp,
      '$matchPath/status': 'finished',
      '$matchPath/finished': true,
      '$matchPath/started': true,
      '$matchPath/rated': raw['rated'] == true,
      '$matchPath/losingScore':
          CompeteMatchService.intFromRaw(raw['losingScore']) ?? _losingScore,
      if (isHandicap) '$matchPath/handicap': true,
      '$matchPath/distanceIndex': p1DistIdx,
      '$matchPath/player1DistanceIndex': p1DistIdx,
      '$matchPath/player2DistanceIndex': p2DistIdx,
      '$matchPath/winnerName': indexData.winnerName,
      '$matchPath/winnerUid': winnerUid.isEmpty ? null : winnerUid,
      '$matchPath/player1/displayName': indexData.challengerName,
      '$matchPath/player1/score': score1,
      '$matchPath/player1/winner': player1IsWinner,
      '$matchPath/player2/displayName': indexData.opponentName,
      '$matchPath/player2/score': score2,
      '$matchPath/player2/winner': player2IsWinner,
      '$matchPath/putts': raw['putts'] is List ? raw['putts'] : _puttsJson(),
    };
  }

  List<_SevensPutt> _puttsFromRaw(Map<dynamic, dynamic> raw) {
    final dynamic puttsRaw = raw['putts'];
    if (puttsRaw is! List) return <_SevensPutt>[];
    return puttsRaw.whereType<Map>().map((item) {
      return _SevensPutt(
        uid: (item['uid'] ?? '').toString(),
        result: (item['result'] ?? 'hit').toString(),
        boardBefore: CompeteMatchService.intFromRaw(item['boardBefore']) ?? 0,
        boardAfter: CompeteMatchService.intFromRaw(item['boardAfter']) ?? 0,
        penaltyPoints:
            CompeteMatchService.intFromRaw(item['penaltyPoints']) ?? 0,
      );
    }).toList();
  }

  List<Map<String, dynamic>> _puttsJson() {
    return _putts
        .map(
          (p) => <String, dynamic>{
            'uid': p.uid,
            'result': p.result,
            'boardBefore': p.boardBefore,
            'boardAfter': p.boardAfter,
            'penaltyPoints': p.penaltyPoints,
          },
        )
        .toList();
  }

  Future<void> _startWithDummy() async {
    final String opponent = _dummyOpponentCtrl.text.trim();
    if (opponent.isEmpty) return;
    _p1DistanceIdx = _isHandicapMatch ? _distanceIndex1 : _distanceIndex;
    _p2DistanceIdx = _isHandicapMatch ? _distanceIndex2 : _distanceIndex;
    final int p1Idx = _p1DistanceIdx!;
    final int p2Idx = _p2DistanceIdx!;
    final DatabaseReference matchRef = _matchesRef.push();
    final String matchId =
        matchRef.key ?? DateTime.now().millisecondsSinceEpoch.toString();
    final String dummyUid = MatchGuestSetup.uidFor(opponent);
    _matchId = matchId;
    _player2Uid = dummyUid;
    _player2Name = opponent;
    _starterUid = _setup.chooseStarter(dummyUid);
    _currentTurnUid = _starterUid;

    await matchRef.set({
      'id': matchId,
      'type': 'sevens',
      'context': 'standalone',
      'createdBy': _player1Uid,
      'createdAt': ServerValue.timestamp,
      'updatedAt': ServerValue.timestamp,
      'status': 'active',
      'rated': _isHandicapMatch ? false : _isRatedMatch,
      'losingScore': _losingScore,
      if (_isHandicapMatch) 'handicap': true,
      'distanceIndex': p1Idx,
      'player1DistanceIndex': p1Idx,
      'player2DistanceIndex': p2Idx,
      'starterUid': _starterUid,
      'currentTurn': _starterUid,
      'board': 0,
      'started': true,
      'finished': false,
      'player1': {'uid': _player1Uid, 'displayName': _player1Name, 'score': 0},
      'player2': {'uid': dummyUid, 'displayName': opponent, 'score': 0},
      'putts': <dynamic>[],
    });
    await CompeteMatchService.upsertMatchesDataForUsers(
      db: _db,
      matchId: matchId,
      challengeId: _challengeId,
      type: 'sevens',
      status: 'active',
      challengerUid: _player1Uid,
      challengerName: _player1Name,
      opponentUid: dummyUid,
      opponentName: opponent,
      started: true,
      finished: false,
      player1Score: 0,
      player2Score: 0,
      distanceIndex: p1Idx,
      player1DistanceIndex: p1Idx,
      player2DistanceIndex: p2Idx,
      rated: _isHandicapMatch ? false : _isRatedMatch,
      handicap: _isHandicapMatch ? true : null,
    );

    if (!mounted) return;
    setState(() {
      _matchStarted = true;
      _isRatedMatch = _isHandicapMatch ? false : _isRatedMatch;
    });
  }

  @override
  Widget build(BuildContext context) {
    final SettingsProvider settings = context.watch<SettingsProvider>();
    final List<String> distances = settings.dst;
    if (_distanceIndex >= distances.length && distances.isNotEmpty) {
      _distanceIndex = distances.length - 1;
    }
    if (_distanceIndex1 >= distances.length && distances.isNotEmpty) {
      _distanceIndex1 = distances.length - 1;
    }
    if (_distanceIndex2 >= distances.length && distances.isNotEmpty) {
      _distanceIndex2 = distances.length - 1;
    }

    return Scaffold(
      backgroundColor: context.appColors.background,
      appBar: AppBar(
        title: Column(
          children: [
            AppText.heading2('Sevens match'),
            if (_matchStarted)
              AppText.body(
                'First to $_losingScore points loses',
                color: context.gameColors.sevens,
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
          ? _matchView()
          : const Center(child: CircularProgressIndicator.adaptive()),
    );
  }

  Widget _matchView() {
    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: context.appDimensions.paddingPage,
            children: [
              _buildScoreboard(),
              const VerticalGap.medium(),
              _buildBoardDisplay(),
              const VerticalGap.small(),
              _buildPuttLog(),
            ],
          ),
        ),
        _buildScoreButtons(),
      ],
    );
  }

  Widget _buildScoreboard() {
    final Color sevensColor = context.gameColors.sevens;
    final Color barColor1;
    final Color barColor2;
    if (_score1 > _score2) {
      barColor1 = context.appColors.error;
      barColor2 = context.appColors.success;
    } else if (_score2 > _score1) {
      barColor1 = context.appColors.success;
      barColor2 = context.appColors.error;
    } else {
      barColor1 = sevensColor;
      barColor2 = sevensColor;
    }

    final SettingsProvider settings = Provider.of<SettingsProvider>(
      context,
      listen: false,
    );
    final List<String> dstList = settings.dst;
    String dstLabel(int idx) {
      if (dstList.isEmpty) return '';
      return dstList[idx.clamp(0, dstList.length - 1)];
    }

    final String dist1 = dstLabel(_p1DistanceIdx ?? _sharedDistanceIndex);
    final String dist2 = dstLabel(_p2DistanceIdx ?? _sharedDistanceIndex);
    final int hits1 = _putts
        .where((p) => p.uid == _player1Uid && p.result == 'hit')
        .length;
    final int att1 = _putts.where((p) => p.uid == _player1Uid).length;
    final int hits2 = _putts
        .where((p) => p.uid == _player2Uid && p.result == 'hit')
        .length;
    final int att2 = _putts.where((p) => p.uid == _player2Uid).length;
    final bool p1Turn = !_isMatchOver && _currentTurnUid == _player1Uid;
    final bool p2Turn = !_isMatchOver && _currentTurnUid == _player2Uid;

    return SideProgressFrame(
      playerScore: _score1,
      opponentScore: _score2,
      playerColor: barColor1,
      opponentColor: barColor2,
      target: _losingScore,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: _buildPlayerColumn(
              name: _player1Name,
              score: _score1,
              distanceLabel: dist1,
              hits: hits1,
              attempts: att1,
              isTurn: p1Turn,
              onTap: _canChangeStarter
                  ? () => _selectStarter(_player1Uid)
                  : null,
            ),
          ),
          Padding(
            padding: context.appDimensions.paddingMedium,
            child: AppText.bodySmall(
              'vs',
              color: sevensColor,
              fontWeight: FontWeight.bold,
            ),
          ),
          Expanded(
            child: _buildPlayerColumn(
              name: _player2Name,
              score: _score2,
              distanceLabel: dist2,
              hits: hits2,
              attempts: att2,
              isTurn: p2Turn,
              onTap: _canChangeStarter
                  ? () => _selectStarter(_player2Uid)
                  : null,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPlayerColumn({
    required String name,
    required int score,
    required String distanceLabel,
    required int hits,
    required int attempts,
    required bool isTurn,
    required VoidCallback? onTap,
  }) {
    final int pct = attempts == 0 ? 0 : ((hits / attempts) * 100).round();
    final String hitLabel = attempts == 0 ? '-' : '$pct% ($hits/$attempts)';
    final Color sevensColor = context.gameColors.sevens;
    final String turnLabel = _putts.isEmpty ? 'Putts first' : 'Turn';

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(context.appDimensions.radiusMedium),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            width: double.infinity,
            constraints: BoxConstraints(minHeight: _matchCardHeight),
            padding: context.appDimensions.paddingCard,
            decoration: BoxDecoration(
              color: isTurn
                  ? sevensColor.withValues(alpha: 0.08)
                  : context.appColors.background,
              border: Border.all(
                color: isTurn
                    ? sevensColor
                    : context.appColors.textMuted.withValues(alpha: 0.10),
              ),
              borderRadius: BorderRadius.circular(
                context.appDimensions.radiusMedium,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                BouncyScore(
                  score: score,
                  style: context.appText.heading2.copyWith(
                    color: sevensColor,
                    fontSize: 48,
                  ),
                ),
                AppText.body(
                  name,
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  fontWeight: FontWeight.bold,
                ),
                const VerticalGap.tiny(),
                if (distanceLabel.isNotEmpty)
                  AppText.bodySmall(
                    distanceLabel,
                    color: context.appColors.textMuted,
                  ),
                const VerticalGap.tiny(),
                AppText.bodySmall(hitLabel, color: sevensColor),
              ],
            ),
          ),
          if (isTurn)
            Positioned(
              top: -context.appSpacing.verticalSm,
              right: -context.appSpacing.verticalSm,
              child: Container(
                padding: EdgeInsets.symmetric(
                  horizontal: context.appSpacing.verticalSm,
                  vertical: context.appSpacing.verticalXs,
                ),
                decoration: BoxDecoration(
                  color: context.appColors.success,
                  borderRadius: BorderRadius.circular(
                    context.appDimensions.radiusButton,
                  ),
                ),
                child: AppText.label(
                  turnLabel,
                  color: context.appColors.onSuccess,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
        ],
      ),
    );
  }

  double get _matchCardHeight => context.appDimensions.buttonHeight * 3;

  Widget _buildBoardDisplay() {
    final bool boardMissWouldDefeat = _boardMissWouldDefeat();
    final Color boardColor = _boardScoreColor();
    final Color boardBackgroundColor = boardMissWouldDefeat
        ? context.appColors.errorMuted
        : context.appColors.warning.withValues(alpha: 0.18);
    final Color borderColor = boardMissWouldDefeat
        ? context.appColors.error
        : context.appColors.warning.withValues(alpha: 0.42);
    final Color boardNumberColor = boardMissWouldDefeat
        ? boardColor
        : context.appColors.warning;

    return LayoutBuilder(
      builder: (context, constraints) {
        final double cardWidth = constraints.maxWidth.isFinite
            ? math.max(
                0,
                (constraints.maxWidth - context.appSpacing.verticalSm) / 2,
              )
            : _matchCardHeight;

        return Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: cardWidth,
              minHeight: _matchCardHeight,
            ),
            child: Container(
              width: double.infinity,
              constraints: BoxConstraints(minHeight: _matchCardHeight),
              padding: context.appDimensions.paddingCard,
              decoration: BoxDecoration(
                color: boardBackgroundColor,
                border: Border.all(color: borderColor),
                borderRadius: BorderRadius.circular(
                  context.appDimensions.radiusMedium,
                ),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _PulsingBoardScore(
                    active: boardMissWouldDefeat,
                    score: _board,
                    style: context.appText.heading2.copyWith(
                      color: boardNumberColor,
                      fontSize: 48,
                    ),
                  ),
                  AppText.body(
                    'Board',
                    textAlign: TextAlign.center,
                    fontWeight: FontWeight.bold,
                    color: context.appColors.textPrimary,
                  ),
                  if (_isMatchOver) ...[
                    const VerticalGap.tiny(),
                    _statusChip('$_winnerName wins!'),
                  ],
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  bool _boardMissWouldDefeat() {
    final int currentPlayerScore = _currentTurnUid == _player2Uid
        ? _score2
        : _score1;
    return _board > 0 && currentPlayerScore + _board >= _losingScore;
  }

  Color _boardScoreColor() {
    if (_boardMissWouldDefeat()) {
      return context.appColors.error;
    }
    if (_board >= 3) {
      return context.appColors.warning;
    }
    return context.gameColors.sevens;
  }

  Widget _statusChip(String label) {
    return Container(
      padding: context.appDimensions.paddingMedium,
      decoration: BoxDecoration(
        color: context.gameColors.sevens.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(context.appDimensions.radiusButton),
      ),
      child: AppText.bodySmall(
        label,
        fontWeight: FontWeight.bold,
        color: context.gameColors.sevens,
      ),
    );
  }

  Widget _buildPuttLog() {
    if (_putts.isEmpty) return const SizedBox.shrink();
    final List<_SevensPutt> recent = _putts.reversed.take(8).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AppText.bodySmall(
          'Putt log',
          color: context.appColors.textMuted,
          fontWeight: FontWeight.bold,
        ),
        const VerticalGap.tiny(),
        ...recent.map(_buildPuttRow),
      ],
    );
  }

  Widget _buildPuttRow(_SevensPutt putt) {
    final bool isHit = putt.result == 'hit';
    final bool isPlayer1 = putt.uid == _player1Uid;
    final String playerName = isPlayer1 ? _player1Name : _player2Name;
    final Color color = isHit
        ? context.appColors.success
        : context.appColors.error;
    final String detail = isHit
        ? 'Hit -> board ${putt.boardAfter}'
        : 'Miss -> +${putt.penaltyPoints} pts';

    return Padding(
      padding: context.appDimensions.paddingSmall,
      child: Row(
        children: [
          Icon(
            isHit ? Icons.check_circle_outline : Icons.cancel_outlined,
            color: color,
            size: 16,
          ),
          const HorizontalGap.small(),
          Expanded(
            child: RichText(
              text: TextSpan(
                style: context.appText.bodySmall,
                children: [
                  TextSpan(
                    text: playerName,
                    style: context.appText.bodySmall.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  TextSpan(
                    text: '  $detail',
                    style: context.appText.bodySmall.copyWith(
                      color: context.appColors.textMuted,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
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
        gameInit: 0,
        finishedInit: 1,
        crossAxisCount: 2,
        childAspectRatio: 3.5,
        itemCount: 0,
        maxHits: 'Hit',
        setScore: _enterScore,
        goBack: _undoLastPutt,
        finishGame: _openMatchResultPreview,
        isLoading: _isFinishing,
      ),
    );
  }
}

class _PulsingBoardScore extends StatefulWidget {
  const _PulsingBoardScore({
    required this.active,
    required this.score,
    required this.style,
  });

  final bool active;
  final int score;
  final TextStyle style;

  @override
  State<_PulsingBoardScore> createState() => _PulsingBoardScoreState();
}

class _PulsingBoardScoreState extends State<_PulsingBoardScore>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  );
  late final Animation<double> _scale = Tween<double>(
    begin: 1,
    end: 1.08,
  ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeInOut));

  @override
  void initState() {
    super.initState();
    _syncPulse();
  }

  @override
  void didUpdateWidget(covariant _PulsingBoardScore oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.active != oldWidget.active) {
      _syncPulse();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _syncPulse() {
    if (widget.active) {
      if (!_controller.isAnimating) {
        _controller.repeat(reverse: true);
      }
    } else {
      _controller.stop();
      _controller.value = 0;
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _scale,
      child: BouncyScore(score: widget.score, style: widget.style),
      builder: (context, child) {
        return Transform.scale(scale: _scale.value, child: child);
      },
    );
  }
}

class _SevensPutt {
  const _SevensPutt({
    required this.uid,
    required this.result,
    required this.boardBefore,
    required this.boardAfter,
    required this.penaltyPoints,
  });

  final String uid;
  final String result;
  final int boardBefore;
  final int boardAfter;
  final int penaltyPoints;
}
