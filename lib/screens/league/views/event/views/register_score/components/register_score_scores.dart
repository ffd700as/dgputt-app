import 'dart:async';
import 'dart:math' as math;

import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/design_system/horizontal_gap.dart';
import 'package:dgputt/design_system/app_button.dart';
import 'package:dgputt/components/games/score_buttons.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/models/cornhole_models.dart';
import 'package:dgputt/models/format_config.dart';
import 'package:dgputt/services/sound_effects_service.dart';
import 'package:dgputt/models/league_models.dart';
import 'package:dgputt/models/league_event_enums.dart';
import 'package:dgputt/models/round.dart';
import 'package:dgputt/providers/league_event_provider.dart';
import 'package:dgputt/components/error_snackbar.dart';
import 'package:dgputt/components/start_countdown.dart';
import 'package:dgputt/screens/league/views/event/views/register_score/components/first_last_putts.dart';
import 'package:dgputt/services/league/bracket_match_context_service.dart';
import 'package:dgputt/services/league/bracket_match_rule_service.dart';
import 'package:dgputt/services/league/bracket_score_service.dart';
import 'package:dgputt/services/league/round_save_result.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:dgputt/design_system/app_text.dart';

// import 'package:dgputt/providers/league/active_league/active_league_provider.dart';

class RegisterScoreScores extends StatefulWidget {
  final List<String?> dst;
  final int pageIndex;
  final List<LeaguePlayer> playersInMyGroup;
  final LeagueEventProvider value;
  final int regRound;
  final PageController pageController;

  const RegisterScoreScores({
    super.key,
    required this.dst,
    required this.pageIndex,
    required this.playersInMyGroup,
    required this.value,
    required this.regRound,
    required this.pageController,
  });

  @override
  State<RegisterScoreScores> createState() => _RegisterScoreScoresState();
}

class _RegisterScoreScoresState extends State<RegisterScoreScores> {
  late int playersInMyGroupLength;
  late LeagueEventProvider leagueEventProvider;

  late List<int>
  requiredPuttsPerStation; // per-station requirements from formatConfig
  late int stationsCount; // total visible stations

  bool isLoading = false;

  /// "Made first" / "Made last" toggles in the score buttons, set before
  /// tapping the hit count at a station with a first- or last-putt bonus.
  /// Cleared after each saved score and when another player is picked.
  bool _madeFirst = false;
  bool _madeLast = false;
  late int _lastEntryPlayerIndex;

  void _clearEntryPrompts() {
    _madeFirst = false;
    _madeLast = false;
    _survivalOutFor = null;
    _countdownFor = null;
    _lastEntryPlayerIndex = widget.value.activePlayerIndex;
  }

  /// Survival: the player and station page where Out was pressed at a
  /// station of more than one putt. The keypad then asks how many putts
  /// they made before the last miss. Tied to both so it never carries to
  /// another player or station.
  ({int player, int page})? _survivalOutFor;

  bool get _askingSurvivalMade =>
      _survivalOutFor ==
      (player: widget.value.activePlayerIndex, page: widget.pageIndex);

  /// This page's points rules when it shows made first/last toggles: a
  /// regulation station with more than one putt and a first or last bonus.
  StationPointsRules? get _toggleRules {
    if (!_needsPuttOrder || _isTieBreakPage(widget.pageIndex)) return null;
    if (_requiredPuttsAtPage() <= 1) return null;
    final List<StationDef> stations =
        leagueEventProvider.roundFormat?.stations ?? const <StationDef>[];
    final int i = _stationIndex;
    return i < stations.length ? stations[i].points : null;
  }

  late final ScrollController _listController;
  final Map<String, GlobalKey> _playerItemKeys = {};

  @override
  initState() {
    super.initState();
    leagueEventProvider = Provider.of<LeagueEventProvider>(
      context,
      listen: false,
    );
    playersInMyGroupLength = widget.playersInMyGroup.length;
    // Use model-driven configuration (supports StormPutt 18/36 and Stations)
    requiredPuttsPerStation = leagueEventProvider.requiredPuttsPerStation;
    stationsCount = _effectiveStationsCount();
    _lastEntryPlayerIndex = widget.value.activePlayerIndex;
    _listController = ScrollController();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _scrollActivePlayerIntoView();
    });
  }

  @override
  void dispose() {
    _clockTicker?.cancel();
    _listController.dispose();
    super.dispose();
  }

  // --- Time win condition ---------------------------------------------------

  /// Repaints the live clock while a timer runs.
  Timer? _clockTicker;

  LeaguePlayer? get _activePlayer {
    final int i = widget.value.activePlayerIndex;
    return (i >= 0 && i < widget.playersInMyGroup.length)
        ? widget.playersInMyGroup[i]
        : null;
  }

  Round? _storedRound(LeaguePlayer player) {
    final List<Round>? rounds = player.rounds;
    if (rounds == null || widget.regRound >= rounds.length) return null;
    return rounds[widget.regRound];
  }

  /// True once [player]'s round, or the match in a bracket, is confirmed.
  /// Only the TD can change it from then on.
  bool _lockedByConfirm(LeaguePlayer? player) =>
      player != null &&
      !leagueEventProvider.adminRegisterScoreView &&
      leagueEventProvider.eventFormat != EventFormat.cornhole &&
      (_isBracketNonCornhole
          ? leagueEventProvider.currentUserBracketMatchFinished(widget.regRound)
          : isRoundSaved(player, widget.regRound));

  /// True when [round]'s time is fixed: the round was saved.
  bool _timeLocked(Round round) => leagueEventProvider.isTimeLocked(round);

  /// True when every regulation station of [round] has its putts in.
  bool _allStationsEntered(Round round) {
    final List<int> putts = List<int>.from(
      (round.puttsPerSequence ?? const <int>[]).cast<int>(),
    );
    for (int i = 0; i < requiredPuttsPerStation.length; i++) {
      if ((i < putts.length ? putts[i] : 0) < _requiredPuttsAtIndex(i)) {
        return false;
      }
    }
    return true;
  }

  /// True when the active player has to press Start before entering hits
  /// on this station: no time on the clock yet, and (per station) this
  /// station has no score; (continuous) no station timed yet.
  bool get _activeNeedsStart {
    if (!leagueEventProvider.isTimedRound) return false;
    if (_isTieBreakPage(widget.pageIndex)) return false;
    final LeaguePlayer? player = _activePlayer;
    if (player == null) return false;
    final Round? round = _storedRound(player);
    // No round entry yet: nothing is timed, so the clock has to start.
    if (round == null) return true;
    if (_timeLocked(round)) return false;
    if (round.timerStartedAt != null || (round.timeBankedMs ?? 0) > 0) {
      return false;
    }
    if (leagueEventProvider.isContinuousTime) {
      return (round.timePerSequence ?? const <int>[]).every((t) => t == 0);
    }
    return _currentPagePuttsForPlayer(player) == 0;
  }

  /// True when this page is a station where the clock ends with a Stop:
  /// per station, any station with no score yet; continuous, only the last
  /// station left to score (the others keep the clock running through a
  /// plain score entry).
  bool _stopsOnThisPage(LeaguePlayer player) {
    // Time limit: no Stop; the clock stops itself when the time runs out.
    if (leagueEventProvider.isTimeLimitRound) return false;
    if (_currentPagePuttsForPlayer(player) != 0) return false;
    if (!leagueEventProvider.isContinuousTime) return true;
    final List<int> putts = _sequencePuttsForPlayer(player);
    for (int i = 0; i < requiredPuttsPerStation.length; i++) {
      if (i == widget.pageIndex) continue;
      if ((i < putts.length ? putts[i] : 0) < _requiredPuttsAtIndex(i)) {
        return false;
      }
    }
    return true;
  }

  /// While the active player's clock runs on a Stop station (see
  /// [_stopsOnThisPage]), a Stop button takes the score buttons' place. The
  /// time is fixed on Stop, and the score is entered after.
  bool get _activeNeedsStop {
    if (!leagueEventProvider.isTimedRound) return false;
    if (_isTieBreakPage(widget.pageIndex)) return false;
    final LeaguePlayer? player = _activePlayer;
    if (player == null) return false;
    final Round? round = _storedRound(player);
    if (round == null || _timeLocked(round)) return false;
    if (round.timerStartedAt == null) return false;
    return _stopsOnThisPage(player);
  }

  /// Stopped on a Stop station, waiting for its score.
  bool _awaitingScoreAfterStop(Round round) {
    if (_timeLocked(round)) return false;
    if (round.timerStartedAt != null || (round.timeBankedMs ?? 0) == 0) {
      return false;
    }
    final LeaguePlayer? player = _activePlayer;
    return player != null && _stopsOnThisPage(player);
  }

  /// When Stop was last pressed. Score taps right after it are dropped,
  /// so a double tap on Stop can't land on the score button under it.
  DateTime? _stoppedAt;
  static const Duration _stopTapGuard = Duration(milliseconds: 400);

  bool get _justStopped {
    final DateTime? at = _stoppedAt;
    return at != null && DateTime.now().difference(at) < _stopTapGuard;
  }

  /// What the active player's clock shows: the round's time when
  /// continuous or locked, otherwise this station's running time.
  int _activeClockMs(Round round) {
    if (_timeLocked(round) || leagueEventProvider.isContinuousTime) {
      return leagueEventProvider.roundTimeMs(round);
    }
    return leagueEventProvider.clockMs(round);
  }

  /// Penalty seconds the active player has collected so far.
  int _activePenaltySeconds(Round round) =>
      leagueEventProvider.roundMisses(round) *
      leagueEventProvider.missPenaltySeconds;

  /// Players whose missing round entry was already asked for.
  final Set<String> _roundsEnsured = <String>{};

  /// Time keeps each player's clock on their round entry. Later bracket
  /// rounds may have none yet, which hid the clock: create it once.
  void _ensureClockRounds() {
    if (!leagueEventProvider.isTimedRound) return;
    for (final LeaguePlayer p in widget.playersInMyGroup) {
      final String? uid = p.uid;
      if (uid == null || _storedRound(p) != null) continue;
      if (!_roundsEnsured.add(uid)) continue;
      leagueEventProvider.ensurePlayerRound(uid, widget.regRound);
    }
  }

  void _syncClockTicker() {
    final bool running = widget.playersInMyGroup.any(
      (p) => _storedRound(p)?.timerStartedAt != null,
    );
    if (running) _stopClocksAtTimeUp();
    if (running && _clockTicker == null) {
      _clockTicker = Timer.periodic(const Duration(milliseconds: 100), (_) {
        if (!mounted) return;
        _stopClocksAtTimeUp();
        setState(() {});
      });
    } else if (!running && _clockTicker != null) {
      _clockTicker!.cancel();
      _clockTicker = null;
    }
  }

  /// The buzzer sounds when a clock is stopped at most this long after
  /// its time ran out.
  static const int _timeUpSoundWindowMs = 3000;

  /// Players whose clock is being stopped at the time limit right now.
  final Set<String> _timeUpStopping = <String>{};

  /// Time limit: stops any running clock in the group that reached the
  /// limit, banking exactly the limit. The station putted then still gets
  /// its score; nothing after it counts.
  void _stopClocksAtTimeUp() {
    if (!leagueEventProvider.isTimeLimitRound) return;
    final int limit = leagueEventProvider.timeLimitMs;
    for (final LeaguePlayer p in widget.playersInMyGroup) {
      final String? uid = p.uid;
      final Round? round = _storedRound(p);
      if (uid == null || round == null || round.timerStartedAt == null) {
        continue;
      }
      if (leagueEventProvider.clockMs(round) < limit) continue;
      if (!_timeUpStopping.add(uid)) continue;
      // How far past the limit the clock ran unwatched: a round reopened
      // long after its time ran out stops quietly.
      final int over =
          (round.timeBankedMs ?? 0) +
          DateTime.now().millisecondsSinceEpoch -
          round.timerStartedAt! -
          limit;
      round
        ..timeBankedMs = limit
        ..timerStartedAt = null;
      if (over < _timeUpSoundWindowMs) {
        unawaited(SoundEffectsService.instance.play(SoundEffect.timeUp));
        unawaited(HapticFeedback.heavyImpact());
      }
      _writeClock(uid, round).whenComplete(() => _timeUpStopping.remove(uid));
    }
  }

  /// Writes the active player's clock fields.
  Future<void> _writeClock(String uid, Round round) async {
    if (_lockedByConfirm(_playerWithUid(uid))) return;
    setState(() {});
    _syncClockTicker();
    try {
      await leagueEventProvider.eventRef!
          .child('_players')
          .child(uid)
          .child('rounds')
          .child('${widget.regRound}')
          .update({
            'timerStartedAt': round.timerStartedAt,
            'timeBankedMs': round.timeBankedMs,
            'timePerSequence': round.timePerSequence,
          });
    } catch (e) {
      if (kDebugMode) print('Could not update clock: $e');
    }
  }

  /// Starts the active player's clock (also the Start button).
  Future<void> _startClock() async {
    final LeaguePlayer? player = _activePlayer;
    final String? uid = player?.uid;
    if (player == null || uid == null) return;
    Round? round = _storedRound(player);
    if (round == null) {
      // Create the entry the clock lives on, then time from a fresh one.
      await leagueEventProvider.ensurePlayerRound(uid, widget.regRound);
      round = _workingRoundForPlayer(player);
    }
    if (_timeLocked(round) || round.timerStartedAt != null) return;
    round.timerStartedAt = DateTime.now().millisecondsSinceEpoch;
    if (leagueEventProvider.isTimeLimitRound) {
      // Ready before the time runs out.
      unawaited(
        SoundEffectsService.instance.preload(const [SoundEffect.timeUp]),
      );
    }
    await _writeClock(uid, round);
  }

  /// The Start button: a 3-2-1 countdown in the score buttons area, then
  /// the clock runs from "Go!". Tied to the player and station page it was
  /// started for, so switching player or station drops it.
  ({int player, int page})? _countdownFor;

  bool get _countingDown =>
      _countdownFor ==
      (player: widget.value.activePlayerIndex, page: widget.pageIndex);

  void _beginCountdown() {
    if (_countingDown) return;
    setState(() {
      _countdownFor = (
        player: widget.value.activePlayerIndex,
        page: widget.pageIndex,
      );
    });
  }

  Future<void> _onCountdownGo() async {
    if (!_countingDown) return;
    await _startClock();
    if (mounted) setState(() => _countdownFor = null);
  }

  void _onCountdownCancel() => setState(() => _countdownFor = null);

  /// Pauses the active player's clock, banking the time so far.
  Future<void> _pauseClock() async {
    final LeaguePlayer? player = _activePlayer;
    final Round? round = player == null ? null : _storedRound(player);
    final String? uid = player?.uid;
    if (round == null || uid == null || round.timerStartedAt == null) return;
    round
      ..timeBankedMs = leagueEventProvider.clockMs(round)
      ..timerStartedAt = null;
    await _writeClock(uid, round);
  }

  /// The Stop button: banks the time at the tap (the pause reads the clock
  /// before its first await), then the score buttons show. Never waits on
  /// [isLoading], so a save in progress can't delay the stop.
  Future<void> _stopClock() async {
    _stoppedAt = DateTime.now();
    final Future<void> pausing = _pauseClock();
    unawaited(HapticFeedback.heavyImpact());
    await pausing;
  }

  /// Clock icon on the timer row: pause when running, play when paused.
  bool _canPlay(Round round) {
    if (_timeLocked(round)) return false;
    if (leagueEventProvider.isTimeLimitRound) {
      return !leagueEventProvider.isTimeUp(round);
    }
    if (leagueEventProvider.isContinuousTime) {
      return !_allStationsEntered(round);
    }
    // Per station: only while this station still needs its score.
    return _currentPagePuttsForPlayer(_activePlayer!) == 0;
  }

  Future<void> _togglePause(Round round) async {
    if (round.timerStartedAt != null) {
      await _pauseClock();
    } else if (_canPlay(round)) {
      await _startClock();
    }
  }

  /// Sets the active player's clock back to zero after a confirm.
  /// Per station that's this station; continuous, the whole round.
  Future<void> _resetClock(Round round) async {
    final LeaguePlayer? player = _activePlayer;
    final String? uid = player?.uid;
    if (player == null || uid == null || _timeLocked(round)) return;
    final bool continuous = leagueEventProvider.isContinuousTime;
    final bool ok =
        await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: AppText.heading2('Reset the clock?'),
            content: AppText.body(
              continuous
                  ? 'Sets ${_displayNameForPlayer(player, widget.value.activePlayerIndex)}\'s '
                        'round time back to 0:00.0. Scores stay.'
                  : 'Sets this station\'s time back to 0:00.0.',
            ),
            actions: [
              AppButton.text(
                label: 'Cancel',
                onPressed: () => Navigator.of(ctx).pop(false),
              ),
              AppButton.destructive(
                label: 'Reset',
                onPressed: () => Navigator.of(ctx).pop(true),
              ),
            ],
          ),
        ) ??
        false;
    if (!ok || !mounted) return;
    round
      ..timerStartedAt = null
      ..timeBankedMs = null;
    if (continuous) round.timePerSequence = null;
    await _writeClock(uid, round);
  }

  /// Stores how long station [index] took when its hits are saved, unless
  /// the round's time is locked. Per station the clock then stops; a
  /// continuous clock keeps running and stops on the last station.
  void _recordStationTime(Round round, int index, int len) {
    if (_timeLocked(round)) return;
    final int? started = round.timerStartedAt;
    final int clock = leagueEventProvider.clockMs(round);
    if (started == null && (round.timeBankedMs ?? 0) == 0) return;
    final List<int> times = _ensureLen(round.timePerSequence, index + 1);
    if (leagueEventProvider.isTimeLimitRound) {
      // A station's share of the clock decides whether it counts, so once
      // the time is up a corrected score keeps the share it had. The clock
      // only stops at the limit.
      if (!(leagueEventProvider.isTimeUp(round) && times[index] > 0)) {
        int before = 0;
        for (int i = 0; i < times.length; i++) {
          if (i != index) before += times[i];
        }
        times[index] = math.max(0, clock - before);
      }
    } else if (leagueEventProvider.isContinuousTime) {
      int before = 0;
      for (int i = 0; i < times.length; i++) {
        if (i != index) before += times[i];
      }
      times[index] = math.max(0, clock - before);
      if (_allStationsEntered(round)) {
        // Last station in: the clock stops (undo starts it again).
        round
          ..timeBankedMs = clock
          ..timerStartedAt = null;
      }
    } else {
      times[index] = clock;
      round
        ..timerStartedAt = null
        ..timeBankedMs = null;
    }
    round.timePerSequence = times.length > len ? times.sublist(0, len) : times;
  }

  /// Undo of station [index]: its time goes too. A continuous clock that
  /// stopped on the last station starts running again. Locked: unchanged.
  void _undoStationTime(Round round, int index, int len) {
    if (_timeLocked(round) || round.timePerSequence == null) return;
    final bool continuous = leagueEventProvider.isContinuousTime;
    // Time limit: the clock stopped at the limit stays stopped.
    final bool wasStopped =
        continuous &&
        !leagueEventProvider.isTimeLimitRound &&
        round.timerStartedAt == null &&
        (round.timeBankedMs ?? 0) > 0;
    round.timePerSequence = _withMask(round.timePerSequence, index, 0, len);
    if (wasStopped) {
      round.timerStartedAt = DateTime.now().millisecondsSinceEpoch;
    }
  }

  /// Large Start button shown instead of the score buttons until the
  /// active player's clock is running for this station.
  Widget _buildStartButton() {
    // Loaded (and warmed up) before the tap, so neither the countdown nor
    // the buzzer does its slow first-play work while the screen moves.
    unawaited(
      SoundEffectsService.instance.preload([
        ...StartCountdown.sounds,
        if (leagueEventProvider.isTimeLimitRound) SoundEffect.timeUp,
      ]),
    );
    return _bigClockPanel(
      header: AppText.body(_activePlayerName, fontWeight: FontWeight.bold),
      child: _countingDown
          ? StartCountdown(onGo: _onCountdownGo, onCancel: _onCountdownCancel)
          : _bigClockButton(
              label: 'Start',
              icon: Icons.play_arrow_rounded,
              background: context.appColors.success,
              foreground: context.appColors.onSuccess,
              onPressed: isLoading ? null : _beginCountdown,
            ),
    );
  }

  /// Per station: large Stop button shown while the clock runs, with the
  /// running time above it. The score buttons follow once it's pressed.
  Widget _buildStopButton() {
    final LeaguePlayer? player = _activePlayer;
    final Round? round = player == null ? null : _storedRound(player);
    final String time = round == null
        ? ''
        : LeagueEventProvider.formatTime(_activeClockMs(round));
    return _bigClockPanel(
      header: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          AppText.body(_activePlayerName, fontWeight: FontWeight.bold),
          const HorizontalGap.medium(),
          AppText.heading2(time),
        ],
      ),
      child: _bigClockButton(
        label: 'Stop',
        icon: Icons.stop_rounded,
        background: context.appColors.error,
        foreground: context.appColors.onError,
        onPressed: _stopClock,
      ),
    );
  }

  String get _activePlayerName {
    final LeaguePlayer? player = _activePlayer;
    return player == null
        ? ''
        : _displayNameForPlayer(player, widget.value.activePlayerIndex);
  }

  Widget _bigClockButton({
    required String label,
    required IconData icon,
    required Color background,
    required Color foreground,
    required VoidCallback? onPressed,
  }) {
    return SizedBox(
      width: double.infinity,
      child: FilledButton(
        style: FilledButton.styleFrom(
          backgroundColor: background,
          foregroundColor: foreground,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(
              context.appDimensions.radiusButton,
            ),
          ),
        ),
        onPressed: onPressed,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 48, color: foreground),
            const HorizontalGap.small(),
            AppText.heading1(label, color: foreground),
          ],
        ),
      ),
    );
  }

  /// The panel that holds the Start or Stop button in the score buttons'
  /// place.
  Widget _bigClockPanel({required Widget header, required Widget child}) {
    return Container(
      width: double.infinity,
      padding: context.appDimensions.paddingCard,
      decoration: BoxDecoration(
        color: context.appColors.surface,
        borderRadius: BorderRadius.only(
          topLeft: Radius.circular(context.appDimensions.radiusSheet),
          topRight: Radius.circular(context.appDimensions.radiusSheet),
        ),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          header,
          const VerticalGap.small(),
          Expanded(child: child),
        ],
      ),
    );
  }

  /// Timer row above the score buttons: the clock icon pauses and plays,
  /// then the time, the penalty so far, and reset (a lock once saved).
  Widget _buildClockRow() {
    final LeaguePlayer? player = _activePlayer;
    final Round? round = player == null ? null : _storedRound(player);
    if (round == null) {
      return SizedBox(height: context.appDimensions.buttonHeightCompact);
    }
    final colors = context.appColors;
    final bool locked = _timeLocked(round);
    final bool running = round.timerStartedAt != null;
    final bool canToggle =
        !locked && !isLoading && (running || _canPlay(round));
    final int penalty = _activePenaltySeconds(round);
    final bool awaitingScore = _awaitingScoreAfterStop(round);
    final bool timeLimit = leagueEventProvider.isTimeLimitRound;
    final bool timeUp = timeLimit && leagueEventProvider.isTimeUp(round);
    // Time limit: the clock counts down to 0.
    final int shownMs = timeLimit
        ? math.max(0, leagueEventProvider.timeLimitMs - _activeClockMs(round))
        : _activeClockMs(round);
    return Container(
      height: context.appDimensions.buttonHeightCompact,
      color: colors.surface,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          IconButton(
            tooltip: running ? 'Pause clock' : 'Start clock',
            onPressed: canToggle ? () => _togglePause(round) : null,
            icon: Icon(
              running ? Icons.timer : Icons.timer_outlined,
              color: locked
                  ? colors.textMuted
                  : running
                  ? colors.success
                  : colors.textPrimary,
            ),
          ),
          AppText.heading2(
            LeagueEventProvider.formatTime(shownMs),
            color: timeUp
                ? colors.error
                : running
                ? null
                : colors.textMuted,
          ),
          if (timeUp && !locked) ...[
            const HorizontalGap.small(),
            AppText.bodySmall(
              "Time's up",
              fontWeight: FontWeight.bold,
              color: colors.error,
            ),
          ],
          if (penalty > 0) ...[
            const HorizontalGap.small(),
            AppText.body(
              '+$penalty s',
              fontWeight: FontWeight.bold,
              color: colors.error,
            ),
          ],
          if (awaitingScore) ...[
            const HorizontalGap.small(),
            AppText.bodySmall(
              'Enter score',
              fontWeight: FontWeight.bold,
              color: colors.primary,
            ),
          ],
          const HorizontalGap.small(),
          locked
              ? Padding(
                  padding: context.appDimensions.paddingLarge,
                  child: Semantics(
                    label: 'Time locked: round saved',
                    child: Icon(Icons.lock_outline, color: colors.textMuted),
                  ),
                )
              : IconButton(
                  tooltip: 'Reset clock',
                  onPressed: isLoading ? null : () => _resetClock(round),
                  icon: Icon(Icons.restart_alt, color: colors.textPrimary),
                ),
        ],
      ),
    );
  }

  @override
  void didUpdateWidget(covariant RegisterScoreScores oldWidget) {
    super.didUpdateWidget(oldWidget);
    final int activePlayerIndex = widget.value.activePlayerIndex;
    if (oldWidget.pageIndex != widget.pageIndex ||
        _lastEntryPlayerIndex != activePlayerIndex) {
      _clearEntryPrompts();
    }
    _lastEntryPlayerIndex = activePlayerIndex;
    if (_playersChanged(oldWidget.playersInMyGroup, widget.playersInMyGroup)) {
      _playerItemKeys.clear();
      playersInMyGroupLength = widget.playersInMyGroup.length;
    }
    stationsCount = _effectiveStationsCount();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _scrollActivePlayerIntoView();
    });
  }

  // Resolve per-distance index for storage.
  // STATIONS: use formatConfig.stations[pageIndex].distanceIndex (null => skip).
  // STORMPUTT (legacy): always zeroBasedStation + 1 (index 0 reserved for totals).
  int? _perDstIndex([Round? round]) {
    final int zeroBasedStation = widget.pageIndex; // 0..stationsCount-1
    final format = leagueEventProvider.eventFormat;
    final cfg = leagueEventProvider.roundFormat;

    if (format == EventFormat.stations && cfg != null) {
      if (cfg.stations.isEmpty) {
        return null;
      }
      // Gauntlet and Score by makes: every attempt is at the player's own
      // station.
      if (cfg.perPlayerStation && !_isTieBreakPage(zeroBasedStation)) {
        if (round == null) return null;
        final int at = leagueEventProvider.ownStationFor(
          round,
          zeroBasedStation,
        );
        return cfg.stations[at].distanceIndex;
      }
      // Later laps of a target round would overwrite the first lap's
      // per-distance stats for the same station, so only lap 1 writes them.
      if (_repeats && zeroBasedStation >= cfg.stations.length) {
        return null;
      }
      final int effectiveIndex = zeroBasedStation < cfg.stations.length
          ? zeroBasedStation
          : cfg.stations.length - 1;
      if (effectiveIndex < 0 || effectiveIndex >= cfg.stations.length) {
        return null;
      }
      final st = cfg.stations[effectiveIndex];
      final int? di = st.distanceIndex; // null => undefined distance
      return di; // may be null -> skip per-distance writes
    }

    // StormPutt & others: index 0 is total/placeholder, write to station+1
    final int baseCount = requiredPuttsPerStation.length;
    final int effectiveIndex = baseCount <= 0
        ? 0
        : (zeroBasedStation < baseCount ? zeroBasedStation : baseCount - 1);
    return effectiveIndex + 1;
  }

  // Per-sequence index is simply the visible station page index
  int? _perSeqIndex(List l) {
    final int idx = widget.pageIndex;
    if (idx < 0 || idx >= l.length) return null;
    return idx;
  }

  /// [masks] with [mask] at [index], padded with zeros, trimmed to [len].
  List<int> _withMask(List<int>? masks, int index, int mask, int len) {
    final List<int> out = _ensureLen(masks, index + 1);
    out[index] = mask;
    return out.length > len ? out.sublist(0, len) : out;
  }

  // Ensure list has at least len elements (zero-pad)
  List<int> _ensureLen(List<int>? src, int len) {
    final List<int> base = List<int>.from(src ?? const <int>[]);
    if (base.length >= len) return base;
    return base..addAll(List<int>.filled(len - base.length, 0));
  }

  List<int> _trimTrailingEmpty(List<int> values, List<int> putts) {
    int len = values.length > putts.length ? values.length : putts.length;
    while (len > 0) {
      final int v = len - 1 < values.length ? values[len - 1] : 0;
      final int p = len - 1 < putts.length ? putts[len - 1] : 0;
      if (v != 0 || p != 0) break;
      len--;
    }
    return <int>[len];
  }

  String _displayNameForPlayer(LeaguePlayer player, int index) {
    return player.displayName ?? 'Player ${index + 1}';
  }

  Future<void> _updatePlayerRound(
    String uid,
    Round round,
    int totalHits,
    int totalPutts, {
    bool clearDnfDns = false,
  }) async {
    // The confirm can arrive while a score is on its way here.
    if (_lockedByConfirm(_playerWithUid(uid))) return;
    final bool bracketMatchMode =
        leagueEventProvider.eventType == EventType.bracket &&
        leagueEventProvider.eventFormat != EventFormat.cornhole;
    if (bracketMatchMode) {
      leagueEventProvider.applyLocalBracketRoundDraft(
        uid: uid,
        roundIndex: widget.regRound,
        round: round,
        totalHits: totalHits,
        totalPutts: totalPutts,
      );
      // Time: the clock lives on the player's own round, in brackets too.
      if (leagueEventProvider.isTimedRound) await _writeClock(uid, round);
      // In non-cornhole bracket mode, persist only the current player's side
      // into `matches` so the opponent draft is not overwritten.
      await leagueEventProvider.updateBracketMatchDraftForPlayer(
        uid: uid,
        round: round,
        roundIndex: widget.regRound,
      );
      return;
    }

    final Map<String, Object?> payload = {
      'hitsPerDst': round.hitsPerDst,
      'puttsPerDst': round.puttsPerDst,
      'hitsPerSequence': round.hitsPerSequence,
      'puttsPerSequence': round.puttsPerSequence,
      if (round.madePerSequence != null)
        'madePerSequence': round.madePerSequence,
      // Time rounds: station times and the running clock (null clears it).
      if (leagueEventProvider.isTimedRound) ...{
        'timePerSequence': round.timePerSequence,
        'timerStartedAt': round.timerStartedAt,
        'timeBankedMs': round.timeBankedMs,
        'timeTotalMs': round.timeTotalMs,
      },
      'hits': totalHits,
      'putts': totalPutts,
    };
    if (clearDnfDns) {
      final bool complete = _isTargetRound
          ? (leagueEventProvider
                    .targetProgressFor(
                      round,
                      endAt: _groupEndWith(uid, round),
                      owner: _playerWithUid(uid),
                      roundIndex: widget.regRound,
                    )
                    ?.complete ??
                false)
          : totalPutts == leagueEventProvider.totalPuttsRequired;
      if (complete && (round.dnf == true || round.dns == true)) {
        payload.addAll({'dnf': false, 'dns': false});
      } else if (totalHits > 0 && (round.dns == true)) {
        payload.addAll({'dnf': true, 'dns': false});
      }
    }
    await leagueEventProvider.eventRef!
        .child('_players')
        .child(uid)
        .child('rounds')
        .child('${widget.regRound}')
        .update(payload);
  }

  bool _playersChanged(
    List<LeaguePlayer> previous,
    List<LeaguePlayer> current,
  ) {
    if (identical(previous, current)) return false;
    if (previous.length != current.length) return true;
    for (int i = 0; i < current.length; i++) {
      if (previous[i].uid != current[i].uid) return true;
    }
    return false;
  }

  String _playerKeyId(LeaguePlayer player, int index) =>
      '${player.uid ?? 'player'}_$index';

  GlobalKey _keyForPlayerTile(LeaguePlayer player, int index) {
    final id = _playerKeyId(player, index);
    return _playerItemKeys.putIfAbsent(id, () => GlobalKey());
  }

  void _scrollActivePlayerIntoView() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_listController.hasClients) return;
      final int idx = widget.value.activePlayerIndex;
      if (idx < 0 || idx >= widget.playersInMyGroup.length) return;
      final LeaguePlayer player = widget.playersInMyGroup[idx];
      final key = _playerItemKeys[_playerKeyId(player, idx)];
      final targetContext = key?.currentContext;
      if (targetContext == null) return;

      final RenderObject? targetRenderObject = targetContext.findRenderObject();
      final RenderObject? listRenderObject = _listController
          .position
          .context
          .storageContext
          .findRenderObject();

      if (targetRenderObject is! RenderBox || listRenderObject is! RenderBox) {
        return;
      }

      final Offset targetOffset = targetRenderObject.localToGlobal(
        Offset.zero,
        ancestor: listRenderObject,
      );
      final double targetTop = targetOffset.dy;
      final double targetBottom = targetTop + targetRenderObject.size.height;
      final double viewportHeight = listRenderObject.size.height;

      double currentOffset = _listController.offset;
      double desiredOffset = currentOffset;

      if (targetTop < 0) {
        desiredOffset = currentOffset + targetTop;
      } else if (targetBottom > viewportHeight) {
        desiredOffset = currentOffset + (targetBottom - viewportHeight);
      } else {
        return; // already fully visible
      }

      desiredOffset = desiredOffset.clamp(
        _listController.position.minScrollExtent,
        _listController.position.maxScrollExtent,
      );

      if ((desiredOffset - currentOffset).abs() < 1) {
        return;
      }

      _listController.animateTo(
        desiredOffset,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
      );
    });
  }

  int _weightedTotalHits(List<int> hits, [List<int>? madeMasks]) =>
      leagueEventProvider.weightedStationsScore(hits, madeMasks);

  /// True when this page's station scores which putts were made (a first
  /// or last putt bonus), so it asks for each putt instead of a count.
  bool get _needsPuttOrder {
    if (leagueEventProvider.eventFormat != EventFormat.stations) return false;
    // HORSE and Time score one point per hit, so there are no bonuses to
    // record.
    if (leagueEventProvider.horseScoring) return false;
    if (leagueEventProvider.isTimeRound) return false;
    // Time limit: bonuses don't apply.
    if (leagueEventProvider.isTimeLimitRound) return false;
    final List<StationDef> stations =
        leagueEventProvider.roundFormat?.stations ?? const <StationDef>[];
    final int i = _stationIndex;
    if (i < 0 || i >= stations.length) return false;
    return stations[i].points.needsPuttOrder;
  }

  /// Made-putt masks from a bracket side or doubles member, if recorded.
  List<int>? _rawMadeMasksForPlayer(LeaguePlayer player) {
    final Map<String, dynamic>? side = _matchSideForPlayer(player);
    Map<String, dynamic>? source = side;
    if (_isBracketNonCornhole && leagueEventProvider.isDoubles) {
      source =
          BracketMatchContextService.memberForPlayer(
            side: side,
            player: player,
          ) ??
          side;
    }
    final List<int> masks = BracketMatchContextService.intList(
      source,
      'madePerSequence',
    );
    return masks.isEmpty ? null : masks;
  }

  /// Made-putt masks for this round, from the match in bracket mode or the
  /// player's round otherwise.
  List<int>? _madeMasksForPlayer(LeaguePlayer player) {
    if (_isBracketNonCornhole) return _rawMadeMasksForPlayer(player);
    final List<Round>? rounds = player.rounds;
    if (rounds == null || widget.regRound >= rounds.length) return null;
    return rounds[widget.regRound].madePerSequence;
  }

  int _rawTotalHits(List<int> hits) => hits.fold<int>(0, (sum, e) => sum + e);

  bool get _isBracketNonCornhole =>
      leagueEventProvider.eventType == EventType.bracket &&
      leagueEventProvider.eventFormat != EventFormat.cornhole;
  bool get _isDoublesNonCornhole =>
      leagueEventProvider.isDoubles &&
      leagueEventProvider.eventFormat != EventFormat.cornhole;

  bool get _isTargetRound => leagueEventProvider.isTargetRound;

  /// Bracket match under a match rule (target score, HORSE, Survival,
  /// Time); null for Score and outside brackets.
  BracketMatchRuleResult? get _matchRule => _isBracketNonCornhole
      ? BracketMatchContextService.ruleResult(
          provider: leagueEventProvider,
          roundIndex: widget.regRound,
        )
      : null;

  /// First tie-break page: after the station a match rule's regulation
  /// ended on, otherwise after the stations.
  int get _tieBreakStart =>
      _matchRule?.regulation.stations ?? requiredPuttsPerStation.length;

  /// Stations repeat (target score, HORSE, Survival), events and brackets.
  bool get _repeats => leagueEventProvider.stationsRepeat;

  /// Station played on this page: stations repeat in target, HORSE and
  /// Survival rounds; tie-breaks are played on the last station.
  int get _stationIndex => _isTieBreakPage(widget.pageIndex)
      ? math.max(0, requiredPuttsPerStation.length - 1)
      : leagueEventProvider.stationIndexForSequence(widget.pageIndex);

  /// Regulation list length to pad to before writing this page: the
  /// stations, or further when stations repeat.
  int get _regulationLen => _repeats
      ? math.max(requiredPuttsPerStation.length, widget.pageIndex + 1)
      : requiredPuttsPerStation.length;

  TargetProgress? _progressFor(LeaguePlayer player) {
    final List<Round>? rounds = player.rounds;
    if (rounds == null || widget.regRound >= rounds.length) return null;
    return leagueEventProvider.targetProgressFor(rounds[widget.regRound]);
  }

  /// In a target round, true when [player] was already done before this
  /// page (reached the target, or used up the laps).
  bool _doneBeforePage(LeaguePlayer player) =>
      _progressFor(player)?.isDoneBefore(widget.pageIndex) ?? false;

  int _requiredPuttsAtIndex(int index) {
    if (requiredPuttsPerStation.isEmpty) return 0;
    if (_isTieBreakPage(index)) return requiredPuttsPerStation.last;
    if (_repeats) {
      return requiredPuttsPerStation[leagueEventProvider
              .stationIndexForSequence(index) %
          requiredPuttsPerStation.length];
    }
    if (index >= 0 && index < requiredPuttsPerStation.length) {
      return requiredPuttsPerStation[index];
    }
    return requiredPuttsPerStation.last;
  }

  List<int> _rawSequenceForPlayer(LeaguePlayer player) {
    final Map<String, dynamic>? side = _matchSideForPlayer(player);
    if (_isBracketNonCornhole && leagueEventProvider.isDoubles) {
      final Map<String, dynamic>? member =
          BracketMatchContextService.memberForPlayer(
            side: side,
            player: player,
          );
      if (member != null) {
        return BracketMatchContextService.intList(member, 'sequences');
      }
    }
    return BracketMatchContextService.intList(side, 'sequences');
  }

  List<int> _rawPuttsForPlayer(LeaguePlayer player) {
    final Map<String, dynamic>? side = _matchSideForPlayer(player);
    if (_isBracketNonCornhole && leagueEventProvider.isDoubles) {
      final Map<String, dynamic>? member =
          BracketMatchContextService.memberForPlayer(
            side: side,
            player: player,
          );
      if (member != null) {
        return BracketMatchContextService.intList(member, 'puttsPerSequence');
      }
    }
    return BracketMatchContextService.intList(side, 'puttsPerSequence');
  }

  int _effectiveStationsCount() {
    final int baseCount = requiredPuttsPerStation.length;
    if (!_isBracketNonCornhole) return baseCount;
    final BracketMatchRuleResult? rule = _matchRule;
    if (rule != null) return math.max(1, rule.pages);
    if (leagueEventProvider.isDoubles) {
      final List<Map<String, dynamic>> sides = _doublesMatchSides();
      if (sides.length != 2) return baseCount;

      final bool mainComplete = sides.every((side) {
        final List<int> putts = _ensureLen(
          BracketMatchContextService.intList(side, 'puttsPerSequence'),
          baseCount,
        );
        for (int i = 0; i < baseCount; i++) {
          if (putts[i] < _requiredPuttsAtIndex(i)) return false;
        }
        return true;
      });
      if (!mainComplete) return baseCount;

      final int baseScoreA = BracketScoreService().regulationScoreOf(
        side: sides[0],
        weightedStationsScore: leagueEventProvider.weightedStationsScore,
      );
      final int baseScoreB = BracketScoreService().regulationScoreOf(
        side: sides[1],
        weightedStationsScore: leagueEventProvider.weightedStationsScore,
      );
      if (baseScoreA != baseScoreB) return baseCount;

      int maxTieBreakRecorded = 0;
      for (final side in sides) {
        final int len = BracketMatchContextService.intList(
          side,
          'tieBreakPuttsPerSequence',
        ).length;
        if (len > maxTieBreakRecorded) maxTieBreakRecorded = len;
      }
      if (maxTieBreakRecorded == 0) return baseCount + 1;

      final bool tieBreakComplete = sides.every((side) {
        final List<int> putts = _ensureLen(
          BracketMatchContextService.intList(side, 'tieBreakPuttsPerSequence'),
          maxTieBreakRecorded,
        );
        for (int i = 0; i < maxTieBreakRecorded; i++) {
          if (putts[i] < _requiredPuttsAtIndex(baseCount + i)) return false;
        }
        return true;
      });
      if (!tieBreakComplete) return baseCount + maxTieBreakRecorded;

      final int totalA = int.tryParse('${sides[0]['score'] ?? 0}') ?? 0;
      final int totalB = int.tryParse('${sides[1]['score'] ?? 0}') ?? 0;
      return totalA == totalB
          ? baseCount + maxTieBreakRecorded + 1
          : baseCount + maxTieBreakRecorded;
    }
    if (widget.playersInMyGroup.length != 2) return baseCount;

    final bool mainComplete = widget.playersInMyGroup.every((player) {
      final List<int> putts = _ensureLen(_rawPuttsForPlayer(player), baseCount);
      for (int i = 0; i < baseCount; i++) {
        if (putts[i] != _requiredPuttsAtIndex(i)) return false;
      }
      return true;
    });
    if (!mainComplete) return baseCount;

    final int baseScoreA = _regulationScore(widget.playersInMyGroup[0]);
    final int baseScoreB = _regulationScore(widget.playersInMyGroup[1]);
    if (baseScoreA != baseScoreB) return baseCount;

    int maxTieBreakRecorded = 0;
    for (final player in widget.playersInMyGroup) {
      final int len = _rawTieBreakPuttsForPlayer(player).length;
      if (len > maxTieBreakRecorded) maxTieBreakRecorded = len;
    }
    if (maxTieBreakRecorded == 0) return baseCount + 1;

    final bool tieBreakComplete = widget.playersInMyGroup.every((player) {
      final List<int> putts = _ensureLen(
        _rawTieBreakPuttsForPlayer(player),
        maxTieBreakRecorded,
      );
      for (int i = 0; i < maxTieBreakRecorded; i++) {
        if (putts[i] != _requiredPuttsAtIndex(baseCount + i)) return false;
      }
      return true;
    });
    if (!tieBreakComplete) return baseCount + maxTieBreakRecorded;

    final int totalA = _totalScoreForPlayer(widget.playersInMyGroup[0]);
    final int totalB = _totalScoreForPlayer(widget.playersInMyGroup[1]);
    return totalA == totalB
        ? baseCount + maxTieBreakRecorded + 1
        : baseCount + maxTieBreakRecorded;
  }

  bool get _tieBreakLocked {
    if (!_isBracketNonCornhole || widget.playersInMyGroup.isEmpty) return false;
    if (leagueEventProvider.isDoubles) {
      for (final side in _doublesMatchSides()) {
        final List<int> tbPutts = BracketMatchContextService.intList(
          side,
          'tieBreakPuttsPerSequence',
        );
        final List<int> tbHits = BracketMatchContextService.intList(
          side,
          'tieBreakSequences',
        );
        if (tbPutts.any((v) => v > 0) || tbHits.any((v) => v > 0)) {
          return true;
        }
      }
      return false;
    }
    for (final player in widget.playersInMyGroup) {
      if (_rawTieBreakPuttsForPlayer(player).any((v) => v > 0) ||
          _rawTieBreakHitsForPlayer(player).any((v) => v > 0)) {
        return true;
      }
    }
    return false;
  }

  int _tieBreakLockMinPage() {
    final int firstTieBreak = _tieBreakStart;
    if (leagueEventProvider.isDoubles) {
      int latestStarted = -1;
      for (final side in _doublesMatchSides()) {
        final List<int> tbPutts = BracketMatchContextService.intList(
          side,
          'tieBreakPuttsPerSequence',
        );
        final List<int> tbHits = BracketMatchContextService.intList(
          side,
          'tieBreakSequences',
        );
        final int len = tbPutts.length > tbHits.length
            ? tbPutts.length
            : tbHits.length;
        for (int i = 0; i < len; i++) {
          final int p = i < tbPutts.length ? tbPutts[i] : 0;
          final int h = i < tbHits.length ? tbHits[i] : 0;
          if (p > 0 || h > 0) {
            if (i > latestStarted) latestStarted = i;
          }
        }
      }
      return latestStarted >= 0 ? firstTieBreak + latestStarted : firstTieBreak;
    }
    int latestStarted = -1;
    for (final player in widget.playersInMyGroup) {
      final List<int> tbPutts = _rawTieBreakPuttsForPlayer(player);
      final List<int> tbHits = _rawTieBreakHitsForPlayer(player);
      final int len = tbPutts.length > tbHits.length
          ? tbPutts.length
          : tbHits.length;
      for (int i = 0; i < len; i++) {
        final int p = i < tbPutts.length ? tbPutts[i] : 0;
        final int h = i < tbHits.length ? tbHits[i] : 0;
        if (p > 0 || h > 0) {
          if (i > latestStarted) latestStarted = i;
        }
      }
    }
    return latestStarted >= 0 ? firstTieBreak + latestStarted : firstTieBreak;
  }

  bool _isTieBreakPage(int pageIndex) =>
      !_isTargetRound && pageIndex >= _tieBreakStart;

  int _tieBreakIndexForPage(int pageIndex) => pageIndex - _tieBreakStart;

  int _tieBreakWeight() {
    final List<int> weights = leagueEventProvider.stationWeights;
    if (weights.isEmpty) return 1;
    return weights.last <= 0 ? 1 : weights.last;
  }

  List<int> _rawTieBreakHitsForPlayer(LeaguePlayer player) {
    final Map<String, dynamic>? side = _matchSideForPlayer(player);
    if (_isBracketNonCornhole && leagueEventProvider.isDoubles) {
      final Map<String, dynamic>? member =
          BracketMatchContextService.memberForPlayer(
            side: side,
            player: player,
          );
      if (member != null) {
        return BracketMatchContextService.intList(member, 'tieBreakSequences');
      }
    }
    return BracketMatchContextService.intList(side, 'tieBreakSequences');
  }

  List<int> _rawTieBreakPuttsForPlayer(LeaguePlayer player) {
    final Map<String, dynamic>? side = _matchSideForPlayer(player);
    if (_isBracketNonCornhole && leagueEventProvider.isDoubles) {
      final Map<String, dynamic>? member =
          BracketMatchContextService.memberForPlayer(
            side: side,
            player: player,
          );
      if (member != null) {
        return BracketMatchContextService.intList(
          member,
          'tieBreakPuttsPerSequence',
        );
      }
    }
    return BracketMatchContextService.intList(side, 'tieBreakPuttsPerSequence');
  }

  int _regulationScore(LeaguePlayer player) =>
      leagueEventProvider.weightedStationsScore(
        _rawSequenceForPlayer(player),
        _rawMadeMasksForPlayer(player),
      );

  int _tieBreakScore(LeaguePlayer player) =>
      _rawTieBreakHitsForPlayer(player).fold<int>(0, (sum, v) => sum + v) *
      _tieBreakWeight();

  int _totalScoreForPlayer(LeaguePlayer player) =>
      _regulationScore(player) + _tieBreakScore(player);

  Map<String, dynamic>? _matchSideForPlayer(LeaguePlayer player) {
    return BracketMatchContextService.sideForPlayer(
      provider: leagueEventProvider,
      roundIndex: widget.regRound,
      player: player,
    );
  }

  List<Map<String, dynamic>> _doublesMatchSides() {
    if (!_isBracketNonCornhole || !leagueEventProvider.isDoubles) {
      return const <Map<String, dynamic>>[];
    }
    final CornholeMatch? match = BracketMatchContextService.currentMatch(
      provider: leagueEventProvider,
      roundIndex: widget.regRound,
    );
    if (match == null) return const <Map<String, dynamic>>[];
    return <Map<String, dynamic>>[
      Map<String, dynamic>.from(match.player1),
      Map<String, dynamic>.from(match.player2),
    ];
  }

  int _teamTotalScoreForPlayer(LeaguePlayer player) {
    if (!_isDoublesNonCornhole) return 0;
    if (_isBracketNonCornhole) {
      final Map<String, dynamic>? side = _matchSideForPlayer(player);
      return int.tryParse('${side?['score'] ?? 0}') ?? 0;
    }
    final String myTeam = _teamKeyForPlayer(player);
    int total = 0;
    int members = 0;
    for (final teammate in widget.playersInMyGroup) {
      if (_teamKeyForPlayer(teammate) != myTeam) continue;
      members++;
      total += _weightedTotalHits(
        _sequenceHitsForPlayer(teammate),
        _madeMasksForPlayer(teammate),
      );
    }
    // A one-player team counts double, as in the results.
    return members == 1 ? total * 2 : total;
  }

  String _teamKeyForPlayer(LeaguePlayer player) {
    if (!_isDoublesNonCornhole) return player.uid ?? '';
    if (_isBracketNonCornhole) {
      final Map<String, dynamic>? side = _matchSideForPlayer(player);
      final String sideUid = side?['uid']?.toString() ?? '';
      if (sideUid.isNotEmpty) return sideUid;
    }
    return player.pairId ?? player.uid ?? '';
  }

  List<int> _sequenceHitsForPlayer(LeaguePlayer player) {
    if (_isBracketNonCornhole) {
      final List<int> combined = BracketMatchContextService.withTieBreaks(
        _rawSequenceForPlayer(player),
        _rawTieBreakHitsForPlayer(player),
        _tieBreakStart,
      );
      return _ensureLen(combined, stationsCount);
    }
    final List<Round>? roundsList = player.rounds;
    if (roundsList == null || widget.regRound >= roundsList.length) {
      return List<int>.filled(stationsCount, 0);
    }
    return _ensureLen(
      roundsList[widget.regRound].hitsPerSequence?.cast<int>(),
      stationsCount,
    );
  }

  List<int> _sequencePuttsForPlayer(LeaguePlayer player) {
    if (_isBracketNonCornhole) {
      final List<int> combined = BracketMatchContextService.withTieBreaks(
        _rawPuttsForPlayer(player),
        _rawTieBreakPuttsForPlayer(player),
        _tieBreakStart,
      );
      return _ensureLen(combined, stationsCount);
    }
    final List<Round>? roundsList = player.rounds;
    if (roundsList == null || widget.regRound >= roundsList.length) {
      return List<int>.filled(stationsCount, 0);
    }
    return _ensureLen(
      roundsList[widget.regRound].puttsPerSequence?.cast<int>(),
      stationsCount,
    );
  }

  int _currentPageHitsForPlayer(LeaguePlayer player) {
    if (_isBracketNonCornhole && _isTieBreakPage(widget.pageIndex)) {
      final List<int> seq = _rawTieBreakHitsForPlayer(player);
      final int idx = _tieBreakIndexForPage(widget.pageIndex);
      return (idx >= 0 && idx < seq.length) ? seq[idx] : 0;
    }
    final List<int> seq = _sequenceHitsForPlayer(player);
    return (widget.pageIndex >= 0 && widget.pageIndex < seq.length)
        ? seq[widget.pageIndex]
        : 0;
  }

  int _currentPagePuttsForPlayer(LeaguePlayer player) {
    if (_isBracketNonCornhole && _isTieBreakPage(widget.pageIndex)) {
      final List<int> seq = _rawTieBreakPuttsForPlayer(player);
      final int idx = _tieBreakIndexForPage(widget.pageIndex);
      return (idx >= 0 && idx < seq.length) ? seq[idx] : 0;
    }
    final List<int> seq = _sequencePuttsForPlayer(player);
    return (widget.pageIndex >= 0 && widget.pageIndex < seq.length)
        ? seq[widget.pageIndex]
        : 0;
  }

  Round _workingRoundForPlayer(LeaguePlayer player) {
    final List<Round>? roundsList = player.rounds;
    final Round base =
        (roundsList != null &&
            widget.regRound >= 0 &&
            widget.regRound < roundsList.length)
        ? roundsList[widget.regRound]
        : Round(
            hitsPerDst: List<int>.filled(12, 0),
            puttsPerDst: List<int>.filled(12, 0),
            hitsPerSequence: List<int>.filled(
              requiredPuttsPerStation.length,
              0,
            ),
            puttsPerSequence: List<int>.filled(
              requiredPuttsPerStation.length,
              0,
            ),
            tieBreakHitsPerSequence: <int>[],
            tieBreakPuttsPerSequence: <int>[],
          );

    final Round working = Round(
      hitsPerDst: List<int>.from(
        (base.hitsPerDst ?? const <int>[]).cast<int>(),
      ),
      puttsPerDst: List<int>.from(
        (base.puttsPerDst ?? const <int>[]).cast<int>(),
      ),
      hitsPerSequence: List<int>.from(
        (base.hitsPerSequence ?? const <int>[]).cast<int>(),
      ),
      puttsPerSequence: List<int>.from(
        (base.puttsPerSequence ?? const <int>[]).cast<int>(),
      ),
      tieBreakHitsPerSequence: List<int>.from(
        (base.tieBreakHitsPerSequence ?? const <int>[]).cast<int>(),
      ),
      tieBreakPuttsPerSequence: List<int>.from(
        (base.tieBreakPuttsPerSequence ?? const <int>[]).cast<int>(),
      ),
      // Carry the made-putt record over, or saving one station would wipe
      // the first/last putt bonuses already earned at the others.
      madePerSequence: base.madePerSequence == null
          ? null
          : List<int>.from(base.madePerSequence!),
      timePerSequence: base.timePerSequence == null
          ? null
          : List<int>.from(base.timePerSequence!),
      timerStartedAt: base.timerStartedAt,
      timeBankedMs: base.timeBankedMs,
      timeTotalMs: base.timeTotalMs,
      hits: base.hits,
      putts: base.putts,
      score: base.score,
      dnf: base.dnf,
      dns: base.dns,
      finished: base.finished,
      group: base.group,
    );

    if (_isBracketNonCornhole) {
      working.hitsPerSequence = List<int>.from(_rawSequenceForPlayer(player));
      working.puttsPerSequence = List<int>.from(_rawPuttsForPlayer(player));
      working.tieBreakHitsPerSequence = List<int>.from(
        _rawTieBreakHitsForPlayer(player),
      );
      working.tieBreakPuttsPerSequence = List<int>.from(
        _rawTieBreakPuttsForPlayer(player),
      );
      final List<int>? matchMasks = _rawMadeMasksForPlayer(player);
      working.madePerSequence = matchMasks == null
          ? null
          : List<int>.from(matchMasks);
      if ((working.hitsPerDst ?? const []).isEmpty) {
        working.hitsPerDst = List<int>.filled(12, 0);
      }
      if ((working.puttsPerDst ?? const []).isEmpty) {
        working.puttsPerDst = List<int>.filled(12, 0);
      }
    }

    return working;
  }

  double _scoreButtonsHeight() {
    // Survival lays out its misses buttons (0 .. misses left) like a
    // station with that many putts, plus a line for the label.
    if (_survivalEntry) {
      // After Out: buttons 0 .. putts - 1, like a station one putt shorter.
      final int top = _askingSurvivalMade
          ? _requiredPuttsAtPage() - 1
          : _activeSurvivalMissesLeft();
      return 80.0 + (top > 1 ? 80.0 : 0) + 80.0 + 32.0 + 24.0;
    }
    final int rp = _requiredPuttsAtPage();
    const double baseRow = 80.0; // first row (0/back) and padding
    const double numberRow = 80.0; // middle grid row
    const double maxRow = 80.0; // HIT/max row
    final bool hasNumbers = rp > 1;
    return baseRow +
        (hasNumbers ? numberRow : 0) +
        maxRow +
        32.0; // extra bottom padding
  }

  /// Keypad entry. At a station with a first- or last-putt bonus, asks
  /// which of those putts were made before saving, unless the count already
  /// answers it (0 made, or every putt made).
  Future<void> _onKeypadScore(int score) async {
    if (isLoading) return;
    if (_activeNeedsStart) {
      showErrorSnackbar('Start the clock', 'Press Start first.', context);
      return;
    }
    if (_activeNeedsStop) {
      showErrorSnackbar('Stop the clock', 'Press Stop first.', context);
      return;
    }
    if (_justStopped) return;
    if (_isTargetRound) {
      final int i = widget.value.activePlayerIndex;
      if (i >= 0 &&
          i < widget.playersInMyGroup.length &&
          _doneBeforePage(widget.playersInMyGroup[i])) {
        showErrorSnackbar(
          'Round finished',
          '${_displayNameForPlayer(widget.playersInMyGroup[i], i)} has '
              'already finished this round.',
          context,
        );
        return;
      }
    }
    final StationPointsRules? rules = _toggleRules;
    if (rules == null) {
      await setScore(score);
      return;
    }
    final int putts = _requiredPuttsAtPage();
    final bool askFirst = rules.firstBonus.enabled;
    final bool askLast = rules.lastBonus.enabled;

    // Every putt made: that includes the first and the last, so all
    // bonuses apply whatever the toggles say.
    if (score >= putts) {
      await _saveWithMask(score, (1 << putts) - 1);
      return;
    }

    final FirstLastPutts picked = FirstLastPutts(
      first: askFirst && _madeFirst,
      last: askLast && _madeLast,
    );
    final String? problem = picked.problem(
      askFirst: askFirst,
      askLast: askLast,
      hits: score,
      putts: putts,
    );
    if (problem != null) {
      showErrorSnackbar('Check the score', problem, context);
      return;
    }
    await _saveWithMask(score, picked.toMask(hits: score, putts: putts));
  }

  /// Survival: the score buttons ask for misses at the station, not hits.
  bool get _survivalEntry =>
      leagueEventProvider.survivalScoring && !_isTieBreakPage(widget.pageIndex);

  /// Survival: misses the active player can still enter here.
  int _activeSurvivalMissesLeft() {
    final LeaguePlayer? player = _activePlayer;
    if (player == null) return 0;
    return leagueEventProvider.survivalMissesLeft(
      player,
      widget.regRound,
      widget.pageIndex,
      _workingRoundForPlayer(player),
      matchSide: _isBracketNonCornhole ? _matchSideForPlayer(player) : null,
    );
  }

  /// Survival entry: [misses] before making all the station's putts. Below
  /// the misses left it clears the station (every putt made, putts = makes
  /// + misses); reaching them is the last life gone, out on this station.
  /// Out at a station of more than one putt then asks how many were made
  /// before the last miss ([_onSurvivalOutMade]).
  Future<void> _onSurvivalMisses(int misses) async {
    if (isLoading) return;
    final int i = widget.value.activePlayerIndex;
    if (i < 0 || i >= widget.playersInMyGroup.length) return;
    if (_doneBeforePage(widget.playersInMyGroup[i])) {
      showErrorSnackbar(
        'Round finished',
        '${_displayNameForPlayer(widget.playersInMyGroup[i], i)} has '
            'already finished this round.',
        context,
      );
      return;
    }
    final int required = _requiredPuttsAtPage();
    final int left = _activeSurvivalMissesLeft();
    if (left <= 0) return;
    final bool out = misses >= left;
    if (!out) {
      await setScore(required, puttsTaken: required + misses);
      return;
    }
    if (required > 1) {
      setState(() {
        _survivalOutFor = (
          player: widget.value.activePlayerIndex,
          page: widget.pageIndex,
        );
      });
      return;
    }
    await setScore(0, puttsTaken: left);
  }

  /// Survival, after Out: [made] putts went in before the miss that cost
  /// the last life. They count for the score; putts taken are the makes
  /// plus the misses left.
  Future<void> _onSurvivalOutMade(int made) async {
    if (isLoading) return;
    final int left = _activeSurvivalMissesLeft();
    setState(() => _survivalOutFor = null);
    if (left <= 0) return;
    await setScore(made, puttsTaken: made + left);
  }

  /// Survival keypad: the standard score buttons counting misses. 0 to
  /// one less than the misses left clear the station; the last button is
  /// the miss that costs the last life.
  Widget _buildSurvivalButtons() {
    final int left = _activeSurvivalMissesLeft();
    if (left <= 0) {
      return Center(child: AppText.body('Out', fontWeight: FontWeight.bold));
    }
    if (_askingSurvivalMade) return _buildSurvivalMadeButtons();
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        AppText.bodySmall(
          'Missed putts before making them all',
          fontWeight: FontWeight.bold,
        ),
        ScoreButtons(
          missesMode: true,
          gameInit: 1,
          finishedInit: 2,
          goBack: goBack,
          setScore: (int misses) => _onSurvivalMisses(misses),
          finishGame: () {},
          updateTags: () {},
          crossAxisCount: left > 1 ? left - 1 : 1,
          childAspectRatio: 6 / (left > 1 ? left - 1 : 1),
          isLoading: isLoading,
          itemCount: left > 1 ? left - 1 : 0,
          maxHits: '$left · Out',
        ),
      ],
    );
  }

  /// Survival, after Out: made putts before the last miss, 0 to one less
  /// than the station's putts. Backspace goes back to the misses keypad.
  Widget _buildSurvivalMadeButtons() {
    final int top = _requiredPuttsAtPage() - 1;
    final int middle = top > 1 ? top - 1 : 0;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        AppText.bodySmall(
          'Putts made before the last miss',
          fontWeight: FontWeight.bold,
        ),
        ScoreButtons(
          gameInit: 1,
          finishedInit: 2,
          goBack: () => setState(() => _survivalOutFor = null),
          setScore: (int made) => _onSurvivalOutMade(made),
          finishGame: () {},
          updateTags: () {},
          crossAxisCount: middle > 0 ? middle : 1,
          childAspectRatio: 6 / (middle > 0 ? middle : 1),
          isLoading: isLoading,
          itemCount: middle,
          maxHits: '$top',
        ),
      ],
    );
  }

  Future<void> _saveWithMask(int score, int mask) async {
    setState(_clearEntryPrompts);
    await setScore(score, madeMask: mask);
  }

  /// Saves [score] made putts for the active player at this station.
  /// [madeMask] (bit 0 = first putt) is passed at bonus stations, once the
  /// first and last putts have been ticked off.
  /// [puttsTaken] replaces the station's putts (Survival, where misses
  /// add putts).
  Future setScore(int score, {int? madeMask, int? puttsTaken}) async {
    if (widget.value.activePlayerIndex > playersInMyGroupLength - 1 ||
        isLoading ||
        _lockedByConfirm(_activePlayer)) {
      return;
    }

    setState(() {
      isLoading = true;
    });

    final int requiredPutts = _requiredPuttsAtPage();

    LeaguePlayer currentPlayer =
        widget.playersInMyGroup[widget.value.activePlayerIndex];
    final List<Round>? roundsList = currentPlayer.rounds;
    if (!_isBracketNonCornhole &&
        (roundsList == null || widget.regRound >= roundsList.length)) {
      if (kDebugMode) {
        print(
          'setScore(): regRound ${widget.regRound} out of bounds for uid=${currentPlayer.uid}',
        );
      }
      setState(() => isLoading = false);
      return;
    }
    Round currentRound = _workingRoundForPlayer(currentPlayer);

    // Resolve unified per-distance index (may be null for Stations without defined distance)
    final int? idxDst = _perDstIndex(currentRound);

    final bool tieBreakPage = _isTieBreakPage(widget.pageIndex);
    if (_tieBreakLocked && widget.pageIndex < _tieBreakLockMinPage()) {
      setState(() => isLoading = false);
      return;
    }
    if (!tieBreakPage && _tieBreakLocked) {
      setState(() => isLoading = false);
      return;
    }

    List<int> targetHits = tieBreakPage
        ? _ensureLen(
            currentRound.tieBreakHitsPerSequence?.cast<int>(),
            _tieBreakIndexForPage(widget.pageIndex) + 1,
          )
        : _ensureLen(currentRound.hitsPerSequence?.cast<int>(), _regulationLen);
    List<int> targetPutts = tieBreakPage
        ? _ensureLen(
            currentRound.tieBreakPuttsPerSequence?.cast<int>(),
            _tieBreakIndexForPage(widget.pageIndex) + 1,
          )
        : _ensureLen(
            currentRound.puttsPerSequence?.cast<int>(),
            _regulationLen,
          );
    final int idxSeqHits = tieBreakPage
        ? _tieBreakIndexForPage(widget.pageIndex)
        : widget.pageIndex;
    final int idxSeqPutts = idxSeqHits;

    targetHits[idxSeqHits] = score;
    targetPutts[idxSeqPutts] = puttsTaken ?? requiredPutts;

    final int trimmedLen = _trimTrailingEmpty(targetHits, targetPutts).first;
    targetHits = targetHits.sublist(0, trimmedLen);
    targetPutts = targetPutts.sublist(0, trimmedLen);
    if (tieBreakPage) {
      currentRound.tieBreakHitsPerSequence = targetHits;
      currentRound.tieBreakPuttsPerSequence = targetPutts;
    } else {
      currentRound.hitsPerSequence = targetHits;
      currentRound.puttsPerSequence = targetPutts;
      if (madeMask != null) {
        currentRound.madePerSequence = _withMask(
          currentRound.madePerSequence,
          idxSeqHits,
          madeMask,
          targetHits.length,
        );
      }
      if (leagueEventProvider.isTimedRound) {
        _recordStationTime(currentRound, idxSeqHits, targetHits.length);
      }
    }

    // --- Write per-distance only if distance is defined / index resolved ---
    if (!tieBreakPage &&
        idxDst != null &&
        currentRound.hitsPerDst != null &&
        currentRound.puttsPerDst != null &&
        idxDst >= 0 &&
        idxDst < currentRound.hitsPerDst!.length &&
        idxDst < currentRound.puttsPerDst!.length) {
      currentRound.hitsPerDst![idxDst] = score;
      currentRound.puttsPerDst![idxDst] = puttsTaken ?? requiredPutts;
    }

    // Calculate totals from per-sequence only (per-distance is a storage mirror)
    final int baseScore = _weightedTotalHits(
      List<int>.from(
        (currentRound.hitsPerSequence ?? const <int>[]).cast<int>(),
      ),
      currentRound.madePerSequence,
    );
    final int tieBreakScore =
        List<int>.from(
          (currentRound.tieBreakHitsPerSequence ?? const <int>[]).cast<int>(),
        ).fold<int>(0, (sum, e) => sum + e) *
        _tieBreakWeight();
    final int totalHits = baseScore + tieBreakScore;
    final int totalPutts =
        List<int>.from(
          (currentRound.puttsPerSequence ?? const <int>[]).cast<int>(),
        ).fold<int>(0, (sum, e) => sum + e) +
        List<int>.from(
          (currentRound.tieBreakPuttsPerSequence ?? const <int>[]).cast<int>(),
        ).fold<int>(0, (sum, e) => sum + e);

    try {
      await _updatePlayerRound(
        currentPlayer.uid!,
        currentRound,
        totalHits,
        totalPutts,
        clearDnfDns: true,
      );
      if (leagueEventProvider.isDoubles &&
          leagueEventProvider.eventFormat == EventFormat.cornhole) {
        final LeaguePlayer? mate = leagueEventProvider.pairMateForUid(
          currentPlayer.uid,
        );
        if (mate?.uid != null) {
          await _updatePlayerRound(
            mate!.uid!,
            currentRound,
            totalHits,
            totalPutts,
            clearDnfDns: true,
          );
        }
      }
      if (_isTargetRound) {
        await _cutBackToGroupEnd(currentPlayer, currentRound);
      }
      if (kDebugMode) {
        print('Score updated successfully');
      }
    } catch (error) {
      if (kDebugMode) {
        print('Error updating score: $error');
      }
    }

    setState(() {
      isLoading = false;
    });

    if (_timeLimit) {
      _advanceInTimeLimit(currentRound);
      return;
    }
    if (_isTargetRound) {
      _advanceInTargetRound(currentRound);
      return;
    }
    if (_continuousFlow) {
      _advanceInContinuousTime(currentRound);
      return;
    }

    final int nextPage = widget.pageIndex + 1; // UI pages are 0-based
    if (playersInMyGroupLength == 1 && nextPage < stationsCount) {
      widget.pageController.animateToPage(
        nextPage,
        duration: const Duration(milliseconds: 300),
        curve: Curves.decelerate,
      );
    } else if (widget.value.activePlayerIndex == playersInMyGroupLength - 1) {
      leagueEventProvider.resetActivePlayerIndex();
      _scrollActivePlayerIntoView();
    } else {
      leagueEventProvider.incrementActivePlayerIndex();
      _scrollActivePlayerIntoView();
    }
  }

  /// After a save in a target round: on to the next player still playing
  /// this station, or (playing alone) the next station unless done.
  LeaguePlayer? _playerWithUid(String uid) {
    for (final LeaguePlayer p in widget.playersInMyGroup) {
      if (p.uid == uid) return p;
    }
    return null;
  }

  /// The round's end station, counting [round] as [uid]'s latest scores.
  int? _groupEndWith(String uid, Round round) {
    for (final LeaguePlayer p in widget.playersInMyGroup) {
      if (p.uid == uid) {
        return leagueEventProvider.groupEndFor(
          p,
          widget.regRound,
          override: round,
        );
      }
    }
    return null;
  }

  /// Once someone reaches the target the round ends on that station for
  /// everyone in the event. Anything this group entered after it is
  /// removed; other groups are cut back when they next save, and results
  /// ignore their extra stations in the meantime.
  Future<void> _cutBackToGroupEnd(LeaguePlayer saver, Round saved) async {
    final int? roundEnd = _groupEndWith(saver.uid ?? '', saved);
    final FormatConfig? cfg = leagueEventProvider.roundFormat;
    for (final LeaguePlayer mate in widget.playersInMyGroup) {
      final String? uid = mate.uid;
      if (uid == null) continue;
      // Time limit: the end is the saver's own clock, so only theirs.
      if (_timeLimit && uid != saver.uid) continue;
      if (_lockedByConfirm(mate)) continue;
      final Round r = mate.uid == saver.uid
          ? saved
          : _workingRoundForPlayer(mate);
      // HORSE: a knocked-out player has nothing after their last station.
      final int? out = leagueEventProvider.knockedOutAt(
        r,
        owner: mate,
        roundIndex: widget.regRound,
      );
      final int? end = (out != null && (roundEnd == null || out < roundEnd))
          ? out
          : roundEnd;
      if (end == null) continue;
      final List<int> hits = List<int>.from(
        (r.hitsPerSequence ?? const <int>[]).cast<int>(),
      );
      final List<int> putts = List<int>.from(
        (r.puttsPerSequence ?? const <int>[]).cast<int>(),
      );
      final bool beyond =
          hits.skip(end).any((v) => v > 0) || putts.skip(end).any((v) => v > 0);
      if (!beyond) continue;

      // First-lap stations past the end also wrote per-distance stats.
      if (cfg != null) {
        final int n = cfg.stations.length;
        for (int s = end; s < n && s < putts.length; s++) {
          if (putts[s] <= 0) continue;
          final int di = cfg.stations[s].distanceIndex ?? -1;
          if (di >= 0 &&
              r.hitsPerDst != null &&
              r.puttsPerDst != null &&
              di < r.hitsPerDst!.length &&
              di < r.puttsPerDst!.length) {
            r.hitsPerDst![di] = 0;
            r.puttsPerDst![di] = 0;
          }
        }
      }
      r.hitsPerSequence = hits.take(end).toList();
      r.puttsPerSequence = putts.take(end).toList();
      if (r.madePerSequence != null) {
        r.madePerSequence = r.madePerSequence!.take(end).toList();
      }
      final List<int> keptHits = List<int>.from(r.hitsPerSequence!);
      final int total = _weightedTotalHits(keptHits, r.madePerSequence);
      final int totalPutts = List<int>.from(r.puttsPerSequence!)
          .fold<int>(0, (sum, e) => sum + e);
      await _updatePlayerRound(uid, r, total, totalPutts, clearDnfDns: true);
    }
  }

  /// Continuous time: a player plays all their stations in one go, then
  /// the next player in the group (or bracket match) starts.
  bool get _continuousFlow => leagueEventProvider.isContinuousTime;

  /// Stations the continuous clock runs over: the regulation ones. A
  /// bracket's tie-break pages come after and aren't timed.
  /// With a time limit the stations repeat, so every page shown.
  int get _timedStations => _timeLimit
      ? stationsCount
      : math.min(stationsCount, requiredPuttsPerStation.length);

  /// Score with a time limit: stations repeat until each player's own
  /// clock runs out.
  bool get _timeLimit => leagueEventProvider.isTimeLimitRound;

  /// Station pages in [putts] with a score, in a row from the start.
  static int _scoredInRow(List<int> putts) {
    int k = 0;
    while (k < putts.length && putts[k] > 0) {
      k++;
    }
    return k;
  }

  /// Time limit: true once [round]'s clock ran out and the station putted
  /// then has its score ([putts] are the player's per page).
  bool _timeLimitDone(Round? round, List<int> putts) {
    final int? end = leagueEventProvider.timeLimitEndFor(round);
    return end != null && _scoredInRow(putts) >= end;
  }

  /// After a save with a time limit: the same player moves on to their
  /// next station until their time is up and that station is in; then
  /// the next player in the group still playing takes over at theirs.
  void _advanceInTimeLimit(Round saved) {
    final List<int> mine = List<int>.from(
      (saved.puttsPerSequence ?? const <int>[]).cast<int>(),
    );
    if (!_timeLimitDone(saved, mine)) {
      _goToStation(_scoredInRow(mine));
      return;
    }
    final int active = widget.value.activePlayerIndex;
    for (int step = 1; step < playersInMyGroupLength; step++) {
      final int j = (active + step) % playersInMyGroupLength;
      final LeaguePlayer p = widget.playersInMyGroup[j];
      final List<int> theirs = _sequencePuttsForPlayer(p);
      if (_timeLimitDone(_storedRound(p), theirs)) continue;
      _activatePlayer(j);
      _goToStation(_scoredInRow(theirs));
      return;
    }
  }

  /// First station in [putts] with no score yet, from [from] on and then
  /// wrapping; [_timedStations] when every station has one.
  int _nextEmptyStation(List<int> putts, {int from = 0}) {
    for (int step = 0; step < _timedStations; step++) {
      final int i = (from + step) % _timedStations;
      if (i >= putts.length || putts[i] == 0) return i;
    }
    return _timedStations;
  }

  /// Last station in [putts] with a score, or null when there is none.
  int? _lastScoredStation(List<int> putts) {
    for (int i = math.min(putts.length, _timedStations) - 1; i >= 0; i--) {
      if (putts[i] > 0) return i;
    }
    return null;
  }

  void _goToStation(int page) {
    if (page == widget.pageIndex) return;
    widget.pageController.animateToPage(
      page,
      duration: const Duration(milliseconds: 300),
      curve: Curves.decelerate,
    );
  }

  /// Makes player [index] active, clearing toggles meant for someone else.
  void _activatePlayer(int index) {
    setState(() {
      widget.value.activePlayerIndex = index;
      _clearEntryPrompts();
    });
    _scrollActivePlayerIntoView();
  }

  /// After a save: the same player moves on to their next station. Once
  /// all their stations are in (the clock has stopped), the next player in
  /// the group who still has stations to play takes over at theirs.
  void _advanceInContinuousTime(Round saved) {
    final List<int> mine = _ensureLen(
      saved.puttsPerSequence?.cast<int>(),
      _timedStations,
    );
    final int next = _nextEmptyStation(mine, from: widget.pageIndex + 1);
    if (next < _timedStations) {
      _goToStation(next);
      return;
    }
    final int active = widget.value.activePlayerIndex;
    for (int step = 1; step < playersInMyGroupLength; step++) {
      final int j = (active + step) % playersInMyGroupLength;
      final int station = _nextEmptyStation(
        _sequencePuttsForPlayer(widget.playersInMyGroup[j]),
      );
      if (station >= _timedStations) continue;
      _activatePlayer(j);
      _goToStation(station);
      return;
    }
  }

  /// Back in continuous time: walks the active player back through their
  /// own stations. On a station they haven't scored it moves to their last
  /// scored one (the next press undoes it); a player with nothing entered
  /// hands back to the previous player at their last station.
  /// Returns true when it handled the press.
  bool _goBackInContinuousTime() {
    final int active = widget.value.activePlayerIndex;
    if (active < 0 || active >= playersInMyGroupLength) return false;
    final LeaguePlayer me = widget.playersInMyGroup[active];
    final List<int> putts = _sequencePuttsForPlayer(me);
    final bool scoredHere =
        widget.pageIndex < putts.length && putts[widget.pageIndex] > 0;
    if (scoredHere) return false; // undo this station as usual
    final int? last = _lastScoredStation(putts);
    if (last != null) {
      _goToStation(last);
      return true;
    }
    for (int j = active - 1; j >= 0; j--) {
      final int? theirs = _lastScoredStation(
        _sequencePuttsForPlayer(widget.playersInMyGroup[j]),
      );
      if (theirs == null) continue;
      _activatePlayer(j);
      _goToStation(theirs);
      return true;
    }
    return true; // nothing to undo
  }

  void _advanceInTargetRound(Round saved) {
    final int active = widget.value.activePlayerIndex;
    if (playersInMyGroupLength == 1) {
      final LeaguePlayer me = widget.playersInMyGroup.first;
      final bool done =
          leagueEventProvider
              .targetProgressFor(
                saved,
                endAt: _groupEndWith(me.uid ?? '', saved),
                owner: me,
                roundIndex: widget.regRound,
              )
              ?.complete ??
          false;
      if (!done) {
        widget.pageController.animateToPage(
          widget.pageIndex + 1,
          duration: const Duration(milliseconds: 300),
          curve: Curves.decelerate,
        );
      }
      return;
    }
    // Next player in order (wrapping) who still plays this station.
    for (int step = 1; step <= playersInMyGroupLength; step++) {
      final int j = (active + step) % playersInMyGroupLength;
      if (j == active) break;
      if (!_doneBeforePage(widget.playersInMyGroup[j])) {
        setState(() => widget.value.activePlayerIndex = j);
        _scrollActivePlayerIntoView();
        return;
      }
    }
    leagueEventProvider.resetActivePlayerIndex();
    _scrollActivePlayerIntoView();
  }

  Future goBack() async {
    if (isLoading) {
      return;
    }
    if (_continuousFlow && _goBackInContinuousTime()) return;
    // If nobody in the group has recorded anything for this station, jump back to the previous one.
    final bool noScoresThisStation = widget.playersInMyGroup.every((player) {
      final List<int> seqPutts = _sequencePuttsForPlayer(player);
      final List<int> seqHits = _sequenceHitsForPlayer(player);
      final int? idx = _perSeqIndex(seqPutts);
      if (idx == null) return true;
      return seqPutts[idx] == 0 && seqHits[idx] == 0;
    });
    if (noScoresThisStation) {
      setState(() {
        isLoading = false;
      });
      if (widget.pageIndex > 0) {
        widget.pageController.animateToPage(
          widget.pageIndex - 1,
          duration: const Duration(milliseconds: 300),
          curve: Curves.decelerate,
        );
      }
      return;
    }
    if (widget.value.activePlayerIndex > playersInMyGroupLength - 1) {
      setState(() {
        widget.value.activePlayerIndex = playersInMyGroupLength - 1;
      });
      _scrollActivePlayerIntoView();
      return;
    }

    LeaguePlayer currentPlayer =
        widget.playersInMyGroup[widget.value.activePlayerIndex];
    final List<Round>? roundsList = currentPlayer.rounds;
    if (!_isBracketNonCornhole &&
        (roundsList == null || widget.regRound >= roundsList.length)) {
      setState(() {
        isLoading = false;
      });
      if (kDebugMode) {
        print(
          'goBack(): regRound ${widget.regRound} out of bounds for uid=${currentPlayer.uid}',
        );
      }
      return;
    }
    if (_lockedByConfirm(currentPlayer)) return;
    Round currentRound = _workingRoundForPlayer(currentPlayer);

    final int? idxDst = _perDstIndex(currentRound);

    final bool tieBreakPage = _isTieBreakPage(widget.pageIndex);
    if (_tieBreakLocked && widget.pageIndex < _tieBreakLockMinPage()) {
      setState(() => isLoading = false);
      return;
    }
    if (!tieBreakPage && _tieBreakLocked) {
      setState(() => isLoading = false);
      return;
    }
    List<int> targetHits = tieBreakPage
        ? _ensureLen(
            currentRound.tieBreakHitsPerSequence?.cast<int>(),
            _tieBreakIndexForPage(widget.pageIndex) + 1,
          )
        : _ensureLen(currentRound.hitsPerSequence?.cast<int>(), _regulationLen);
    List<int> targetPutts = tieBreakPage
        ? _ensureLen(
            currentRound.tieBreakPuttsPerSequence?.cast<int>(),
            _tieBreakIndexForPage(widget.pageIndex) + 1,
          )
        : _ensureLen(
            currentRound.puttsPerSequence?.cast<int>(),
            _regulationLen,
          );
    final int idxSeqHits = tieBreakPage
        ? _tieBreakIndexForPage(widget.pageIndex)
        : widget.pageIndex;
    final int idxSeqPutts = idxSeqHits;
    final int seqPutts = idxSeqPutts < targetPutts.length
        ? targetPutts[idxSeqPutts]
        : 0;
    final int dstPutts =
        (!tieBreakPage &&
            idxDst != null &&
            currentRound.puttsPerDst != null &&
            idxDst >= 0 &&
            idxDst < currentRound.puttsPerDst!.length)
        ? currentRound.puttsPerDst![idxDst]
        : 0;
    if (seqPutts == 0 && dstPutts == 0) {
      setState(() {
        isLoading = false;
      });
      return;
    }

    setState(() {
      isLoading = true;
    });

    targetHits[idxSeqHits] = 0;
    targetPutts[idxSeqPutts] = 0;
    if (!tieBreakPage && currentRound.madePerSequence != null) {
      currentRound.madePerSequence = _withMask(
        currentRound.madePerSequence,
        idxSeqHits,
        0,
        targetHits.length,
      );
    }
    // Time: the station's time goes with its score (unless locked).
    if (!tieBreakPage && leagueEventProvider.isTimedRound) {
      _undoStationTime(currentRound, idxSeqHits, targetHits.length);
    }

    final int trimmedLen = _trimTrailingEmpty(targetHits, targetPutts).first;
    targetHits = targetHits.sublist(0, trimmedLen);
    targetPutts = targetPutts.sublist(0, trimmedLen);
    if (tieBreakPage) {
      currentRound.tieBreakHitsPerSequence = targetHits;
      currentRound.tieBreakPuttsPerSequence = targetPutts;
    } else {
      currentRound.hitsPerSequence = targetHits;
      currentRound.puttsPerSequence = targetPutts;
    }

    // Revert per-distance if present
    if (idxDst != null &&
        currentRound.hitsPerDst != null &&
        currentRound.puttsPerDst != null &&
        idxDst >= 0 &&
        idxDst < currentRound.hitsPerDst!.length &&
        idxDst < currentRound.puttsPerDst!.length) {
      currentRound.hitsPerDst![idxDst] = 0;
      currentRound.puttsPerDst![idxDst] = 0;
    }

    // Recalculate totals from per-sequence only
    final int totalHits =
        _weightedTotalHits(
          List<int>.from(
            (currentRound.hitsPerSequence ?? const <int>[]).cast<int>(),
          ),
          currentRound.madePerSequence,
        ) +
        List<int>.from(
              (currentRound.tieBreakHitsPerSequence ?? const <int>[])
                  .cast<int>(),
            ).fold<int>(0, (sum, e) => sum + e) *
            _tieBreakWeight();
    final int totalPutts =
        List<int>.from(
          (currentRound.puttsPerSequence ?? const <int>[]).cast<int>(),
        ).fold<int>(0, (sum, e) => sum + e) +
        List<int>.from(
          (currentRound.tieBreakPuttsPerSequence ?? const <int>[]).cast<int>(),
        ).fold<int>(0, (sum, e) => sum + e);

    try {
      await _updatePlayerRound(
        currentPlayer.uid!,
        currentRound,
        totalHits,
        totalPutts,
      );
      if (leagueEventProvider.isDoubles &&
          leagueEventProvider.eventFormat == EventFormat.cornhole) {
        final LeaguePlayer? mate = leagueEventProvider.pairMateForUid(
          currentPlayer.uid,
        );
        if (mate?.uid != null) {
          await _updatePlayerRound(
            mate!.uid!,
            currentRound,
            totalHits,
            totalPutts,
          );
        }
      }
      if (kDebugMode) {
        print('Reverted score successfully');
      }
    } catch (error) {
      if (kDebugMode) {
        print('Error reverting score: $error');
      }
    }

    bool movedBackward = false;
    setState(() {
      isLoading = false;
      // Continuous time: the same player stays on to replay the station.
      if (!_continuousFlow && widget.value.activePlayerIndex > 0) {
        leagueEventProvider.decrementActivePlayerIndex();
        movedBackward = true;
      }
    });
    if (movedBackward) {
      _scrollActivePlayerIntoView();
    }
  }

  int _requiredPuttsAtPage() => _losePuttsEntry
      ? _activeLosePuttsAvailable()
      : _exactEntry
      ? _activeExactPutts()
      : _gauntletPage
      ? _activeGauntletPutts()
      : _requiredPuttsAtIndex(widget.pageIndex);

  /// Gauntlet: putts the active player takes, from their own station.
  int _activeGauntletPutts() {
    final LeaguePlayer? player = _activePlayer;
    if (player == null) return _requiredPuttsAtIndex(widget.pageIndex);
    return leagueEventProvider.ownPuttsFor(
      _workingRoundForPlayer(player),
      widget.pageIndex,
    );
  }

  /// Exact target: putts drop to what can still hit the target.
  bool get _exactEntry =>
      leagueEventProvider.exactTargetScoring &&
      !_isTieBreakPage(widget.pageIndex);

  /// Exact target: putts the active player takes at this station.
  int _activeExactPutts() {
    final LeaguePlayer? player = _activePlayer;
    if (player == null) return _requiredPuttsAtIndex(widget.pageIndex);
    return leagueEventProvider.exactPuttsAvailable(
      player,
      widget.regRound,
      widget.pageIndex,
      _workingRoundForPlayer(player),
      matchSide: _isBracketNonCornhole ? _matchSideForPlayer(player) : null,
    );
  }

  /// Survival, lose missed putts: the active player putts with the putts
  /// they (or their team) have left, entered as hits.
  bool get _losePuttsEntry =>
      leagueEventProvider.losePuttsScoring &&
      !_isTieBreakPage(widget.pageIndex);

  /// Lose missed putts: putts the active player has at this station.
  int _activeLosePuttsAvailable() {
    final LeaguePlayer? player = _activePlayer;
    if (player == null) return 0;
    return leagueEventProvider.losePuttsAvailable(
      player,
      widget.regRound,
      widget.pageIndex,
      _workingRoundForPlayer(player),
      matchSide: _isBracketNonCornhole ? _matchSideForPlayer(player) : null,
    );
  }

  String _currentStationDistanceLabel() {
    final format = leagueEventProvider.eventFormat;
    final cfg = leagueEventProvider.roundFormat;
    final int stationIndex = widget.pageIndex;

    if (format == EventFormat.stations && cfg != null) {
      if (cfg.stations.isNotEmpty) {
        final int effectiveIndex = _repeats || _isTieBreakPage(stationIndex)
            ? _stationIndex
            : (stationIndex < cfg.stations.length
                  ? stationIndex
                  : cfg.stations.length - 1);
        // Increasing Survival steps the distance up every time.
        final st =
            cfg.isIncreasingSurvival && !_isTieBreakPage(widget.pageIndex)
            ? cfg.stationAtSequence(widget.pageIndex)
            : cfg.stations[effectiveIndex];
        // Mode-aware: standard uses this player's unit list (widget.dst),
        // custom uses the format's own unit, none shows nothing.
        return cfg.stationDistanceText(st, [
              for (final d in widget.dst) d ?? '',
            ]) ??
            '';
      }
      return '';
    }

    final int baseIndex = requiredPuttsPerStation.isEmpty
        ? 0
        : (widget.pageIndex < requiredPuttsPerStation.length
              ? widget.pageIndex
              : requiredPuttsPerStation.length - 1);
    if (baseIndex + 1 < widget.dst.length) {
      final String? value = widget.dst[baseIndex + 1];
      if (value != null && value.isNotEmpty) return value;
    }
    if (baseIndex < widget.dst.length) {
      final String? value = widget.dst[baseIndex];
      if (value != null && value.isNotEmpty) return value;
    }
    return '';
  }

  @override
  Widget build(BuildContext context) {
    // Keep the live clock ticking only while someone's timer runs.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _ensureClockRounds();
      _syncClockTicker();
    });
    final int currentRequiredPutts = _requiredPuttsAtPage();
    final int scoreButtonsCrossAxis = currentRequiredPutts > 1
        ? currentRequiredPutts - 1
        : 1;
    final double scoreButtonsAspect = 6 / scoreButtonsCrossAxis;
    final int scoreButtonsItemCount = currentRequiredPutts > 1
        ? currentRequiredPutts - 1
        : 0;
    final String scoreButtonsMaxLabel = currentRequiredPutts > 1
        ? currentRequiredPutts.toString()
        : 'HIT';
    final Color dividerColor = context.gameColors.stormputt.withValues(
      alpha: 0.2,
    );

    return Column(
      children: [
        Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8.0, horizontal: 8.0),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(8.0),
              child: Scrollbar(
                controller: _listController,
                thumbVisibility: true,
                child: ListView(
                  controller: _listController,
                  primary: false,
                  padding: EdgeInsets.zero,
                  children: [
                    _buildTableHeader(),
                    for (
                      int i = 0;
                      i < widget.playersInMyGroup.length;
                      i++
                    ) ...[
                      Divider(height: 1, thickness: 1, color: dividerColor),
                      _buildPlayerTile(i, currentRequiredPutts),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
        SafeArea(
          top: false,
          child: Container(
            height:
                _scoreButtonsHeight() +
                (_timedPage ? context.appDimensions.buttonHeightCompact : 0),
            //padding: const EdgeInsets.only(bottom: 1.0),
            alignment: Alignment.bottomCenter,
            child: _timedPage && _activeNeedsStart
                ? _buildStartButton()
                : _timedPage && _activeNeedsStop
                ? _buildStopButton()
                : _survivalEntry
                ? _buildSurvivalButtons()
                : (_losePuttsEntry && currentRequiredPutts <= 0)
                ? Center(
                    child: AppText.body('Out', fontWeight: FontWeight.bold),
                  )
                : Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (_timedPage) _buildClockRow(),
                      ScoreButtons(
                        madeFirst: (_toggleRules?.firstBonus.enabled ?? false)
                            ? _madeFirst
                            : null,
                        madeLast: (_toggleRules?.lastBonus.enabled ?? false)
                            ? _madeLast
                            : null,
                        onToggleFirst: isLoading
                            ? null
                            : () => setState(() => _madeFirst = !_madeFirst),
                        onToggleLast: isLoading
                            ? null
                            : () => setState(() => _madeLast = !_madeLast),
                        gameInit: 1,
                        finishedInit: 2,
                        goBack: goBack,
                        setScore: _onKeypadScore,
                        finishGame: () {},
                        updateTags: () {},
                        childAspectRatio: scoreButtonsAspect,
                        crossAxisCount: scoreButtonsCrossAxis,
                        isLoading: isLoading,
                        itemCount: scoreButtonsItemCount,
                        maxHits: scoreButtonsMaxLabel,
                      ),
                    ],
                  ),
          ),
        ),
      ],
    );
  }

  /// An attempt page where each player putts from their own station:
  /// Gauntlet, Score by makes.
  bool get _gauntletPage =>
      leagueEventProvider.ownStationRound && !_isTieBreakPage(widget.pageIndex);

  /// A timed page: a Time round's regulation stations (tie-breaks aren't
  /// timed).
  bool get _timedPage =>
      leagueEventProvider.isTimedRound && !_isTieBreakPage(widget.pageIndex);

  /// Round total column: wider in HORSE so the letters show at full size.
  double get _scoreColumnWidth => leagueEventProvider.survivalShowsDistance
      ? 72
      : _showsTime
      ? 64
      : 42;

  /// Time (the win condition) shows each player's time in place of the
  /// score; Score settled on time keeps the score.
  bool get _showsTime => leagueEventProvider.isTimeRound;

  /// Score settled on time: a Time column takes the place of Hit %, since
  /// time is what orders equal scores.
  bool get _showsScoreAndTime => leagueEventProvider.isScoreTiesOnTime;

  /// Time: the time fills the score column, so the score takes the place
  /// of Hit %. (Survival puts its letters or lives there.)
  bool get _showsSurvivalScore => _showsTime;

  /// Width of the column after the score: Time, letters or lives, or Hit %.
  double get _thirdColumnWidth => _showsScoreAndTime
      ? 64
      : leagueEventProvider.horseScoring
      ? 60
      : 50;

  /// Survival score cell: the score, or with increasing distance the
  /// distance reached this round.
  String _survivalScoreText(LeaguePlayer player, int points) {
    if (!leagueEventProvider.survivalShowsDistance) return '$points';
    final List<String> labels = [for (final d in widget.dst) d ?? ''];
    if (_isBracketNonCornhole) {
      final int entered =
          leagueEventProvider
              .bracketHorseProgress(_matchSideForPlayer(player))
              ?.entered ??
          0;
      return leagueEventProvider.survivalDistanceText(entered, labels);
    }
    final Round? round = _storedRound(player);
    if (round == null) return '–';
    final int entered =
        leagueEventProvider
            .targetProgressFor(
              round,
              owner: player,
              roundIndex: widget.regRound,
            )
            ?.entered ??
        0;
    return leagueEventProvider.survivalDistanceText(entered, labels);
  }

  /// Team column: wide enough for a time when one shows there.
  double get _teamColumnWidth => (_showsTime || _showsScoreAndTime) ? 64 : 48;

  /// Misses [player] has on the match (a bracket keeps scores there).
  int _bracketMisses(LeaguePlayer player) {
    final List<int> hits = _rawSequenceForPlayer(player);
    final List<int> putts = _rawPuttsForPlayer(player);
    int misses = 0;
    for (int i = 0; i < putts.length; i++) {
      final int m = putts[i] - (i < hits.length ? hits[i] : 0);
      if (m > 0) misses += m;
    }
    return misses;
  }

  /// Time so far, with penalties, of [players]' rounds; '–' before anyone
  /// has started.
  String _timeText(Iterable<LeaguePlayer> players) {
    int sum = 0;
    bool any = false;
    for (final LeaguePlayer p in players) {
      final Round? r = _storedRound(p);
      if (r == null) continue;
      final int ms = leagueEventProvider.roundAdjustedTimeMs(
        r,
        misses: _isBracketNonCornhole ? _bracketMisses(p) : null,
      );
      if (ms <= 0 && r.timerStartedAt == null) continue;
      sum += ms;
      any = true;
    }
    return any ? LeagueEventProvider.formatTime(sum) : '–';
  }

  /// [_timeText] for [player]'s doubles team. A one-player team counts
  /// double, as in the results.
  String _teamTimeText(LeaguePlayer player) {
    final String myTeam = _teamKeyForPlayer(player);
    final List<LeaguePlayer> team = widget.playersInMyGroup
        .where((p) => _teamKeyForPlayer(p) == myTeam)
        .toList();
    return _timeText(team.length == 1 ? [player, player] : team);
  }

  /// HORSE: true once [player] spelled the word this round.
  bool _isKnockedOut(LeaguePlayer player) {
    if (_isBracketNonCornhole) {
      return leagueEventProvider
              .bracketHorseProgress(_matchSideForPlayer(player))
              ?.eliminated ??
          false;
    }
    final List<Round>? rounds = player.rounds;
    if (!leagueEventProvider.isHorseRound ||
        rounds == null ||
        widget.regRound >= rounds.length) {
      return false;
    }
    return leagueEventProvider.knockedOutAt(
          rounds[widget.regRound],
          owner: player,
          roundIndex: widget.regRound,
        ) !=
        null;
  }

  /// HORSE: the letters a player has so far, in red once spelled out.
  Widget _lettersCell(LeaguePlayer player) {
    final Round? round = _storedRound(player);
    // A bracket keeps the scores on the match side.
    final String letters = _isBracketNonCornhole
        ? leagueEventProvider.bracketMissesLabel(_matchSideForPlayer(player))
        : round == null
        ? ''
        : leagueEventProvider.lettersFor(
            round,
            owner: player,
            roundIndex: widget.regRound,
          );
    final bool out = _isKnockedOut(player);
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: AppText.body(
        letters.isEmpty ? '–' : letters,
        textAlign: TextAlign.center,
        fontWeight: FontWeight.bold,
        color: out ? context.appColors.error : null,
      ),
    );
  }

  Widget _buildTableHeader() {
    final bool showTeamTotal = _isDoublesNonCornhole;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 16),
      color: context.appColors.secondary.withValues(alpha: 0.15),
      child: Row(
        children: [
          Expanded(
            child: AppText.bodySmall('Player', fontWeight: FontWeight.bold),
          ),
          SizedBox(
            width: 74,
            child: AppText.bodySmall(
              // Gauntlet: everyone putts from their own station, shown by
              // their name.
              _gauntletPage ? 'Made' : _currentStationDistanceLabel(),
              textAlign: TextAlign.center,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(width: 8),
          SizedBox(
            width: _scoreColumnWidth,
            child: AppText.bodySmall(
              leagueEventProvider.horseScoring
                  ? leagueEventProvider.survivalScoreHeader
                  : _showsTime
                  ? 'Time'
                  : leagueEventProvider.isGauntletRound
                  ? 'Putts'
                  : 'Score',
              textAlign: TextAlign.center,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(width: 8),
          SizedBox(
            width: _thirdColumnWidth,
            child: AppText.bodySmall(
              _showsScoreAndTime
                  ? 'Time'
                  : leagueEventProvider.horseScoring
                  ? leagueEventProvider.horseColumnLabel
                  : _showsSurvivalScore
                  ? 'Score'
                  : 'Hit %',
              textAlign: TextAlign.end,
              fontWeight: FontWeight.bold,
            ),
          ),
          if (showTeamTotal) ...[
            const SizedBox(width: 8),
            SizedBox(
              width: _teamColumnWidth,
              child: AppText.bodySmall(
                'Team',
                textAlign: TextAlign.center,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildPlayerTile(int index, int currentRequiredPutts) {
    final LeaguePlayer player = widget.playersInMyGroup[index];
    if (!_isBracketNonCornhole &&
        (player.rounds == null || widget.regRound >= player.rounds!.length)) {
      return ListTile(
        title: AppText.body(
          _displayNameForPlayer(player, index),
          fontWeight: FontWeight.bold,
        ),
        subtitle: AppText.bodySmall('No round data'),
      );
    }
    final GlobalKey tileKey = _keyForPlayerTile(player, index);

    final List<int> seqHits = _sequenceHitsForPlayer(player);
    final List<int> seqPutts = _sequencePuttsForPlayer(player);
    final int stationHits = _currentPageHitsForPlayer(player);
    final int stationPutts = _currentPagePuttsForPlayer(player);

    final List<int> regulationHits = _isBracketNonCornhole
        ? _rawSequenceForPlayer(player)
        : seqHits;
    final List<int> regulationPutts = _isBracketNonCornhole
        ? _rawPuttsForPlayer(player)
        : seqPutts;
    final int roundHits = _isBracketNonCornhole
        ? _totalScoreForPlayer(player)
        : _weightedTotalHits(seqHits, _madeMasksForPlayer(player));
    final int teamTotal = _teamTotalScoreForPlayer(player);
    final bool showMergedTeamScore =
        !_isDoublesNonCornhole ||
        index == 0 ||
        _teamKeyForPlayer(widget.playersInMyGroup[index - 1]) !=
            _teamKeyForPlayer(player);
    final int roundPutts = regulationPutts.fold<int>(0, (sum, e) => sum + e);
    final int rawHitsForPercent = _rawTotalHits(regulationHits);
    final double roundPercent = roundPutts != 0
        ? (rawHitsForPercent / roundPutts) * 100
        : 0;

    final bool isActive = widget.value.activePlayerIndex == index;
    // Survival: the putts vary per player, so anything entered completes it.
    final bool stationComplete =
        (_survivalEntry || _losePuttsEntry || _gauntletPage || _exactEntry)
        ? stationPutts > 0
        : stationPutts == currentRequiredPutts && currentRequiredPutts > 0;

    final Color fillColor = isActive
        ? context.appColors.primary
        : stationComplete
        ? context.appColors.success.withValues(alpha: 0.3)
        : context.gameColors.stormputt.withValues(alpha: 0.5);

    return Container(
      key: tileKey,
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
      child: Row(
        children: [
          Expanded(
            child: (_gauntletPage || _exactEntry)
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      AppText.body(
                        _displayNameForPlayer(player, index),
                        fontWeight: FontWeight.bold,
                      ),
                      // Where they putt from on this attempt, or in an
                      // exact target the points to go.
                      AppText.bodySmall(
                        _exactEntry
                            ? leagueEventProvider.exactLeftLabel(
                                player,
                                widget.regRound,
                                widget.pageIndex,
                                _workingRoundForPlayer(player),
                                matchSide: _isBracketNonCornhole
                                    ? _matchSideForPlayer(player)
                                    : null,
                              )
                            : leagueEventProvider.ownStationLabel(
                                _workingRoundForPlayer(player),
                                widget.pageIndex,
                                [for (final d in widget.dst) d ?? ''],
                              ),
                        color: context.appColors.textMuted,
                      ),
                    ],
                  )
                : AppText.body(
                    _displayNameForPlayer(player, index),
                    fontWeight: FontWeight.bold,
                  ),
          ),
          SizedBox(
            width: 74,
            child: Center(
              child: InkWell(
                borderRadius: BorderRadius.circular(50),
                onTap: () {
                  // Toggles set for one player don't carry to another.
                  _activatePlayer(index);
                  // Continuous time: show the player's next station (their
                  // last one once they're done).
                  if (_continuousFlow) {
                    final List<int> putts = _sequencePuttsForPlayer(player);
                    final int next = _nextEmptyStation(putts);
                    _goToStation(
                      next < stationsCount
                          ? next
                          : (_lastScoredStation(putts) ?? 0),
                    );
                  }
                },
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 100),
                  height: 38,
                  width: 38,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: fillColor,
                    border: Border.all(
                      width: 3,
                      color: isActive
                          ? context.appColors.onSurface
                          : Colors.transparent,
                    ),
                    borderRadius: BorderRadius.circular(50),
                  ),
                  child: isActive && isLoading
                      ? const CircularProgressIndicator.adaptive()
                      : _doneBeforePage(player)
                      // Finished the round on an earlier station.
                      ? (_isKnockedOut(player)
                            // HORSE: out after spelling the word.
                            ? Icon(
                                Icons.close,
                                size: 20,
                                color: isActive
                                    ? context.appColors.onPrimary
                                    : context.appColors.error,
                              )
                            : Icon(
                                Icons.flag,
                                size: 20,
                                color: isActive
                                    ? context.appColors.onPrimary
                                    : context.appColors.success,
                              ))
                      : FittedBox(
                          child: AppText.body(
                            stationPutts == 0 ? '-' : stationHits.toString(),
                            fontWeight: FontWeight.bold,
                            color: isActive
                                ? context.appColors.onPrimary
                                : context.appColors.textPrimary,
                          ),
                        ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          SizedBox(
            width: _scoreColumnWidth,
            child: leagueEventProvider.horseScoring
                ? FittedBox(
                    fit: BoxFit.scaleDown,
                    child: AppText.body(
                      _survivalScoreText(player, roundHits),
                      textAlign: TextAlign.center,
                      fontWeight: FontWeight.bold,
                    ),
                  )
                : AppText.body(
                    _showsTime
                        ? _timeText([player])
                        : leagueEventProvider.isGauntletRound
                        // Gauntlet: putts taken so far, fewest wins.
                        ? '${leagueEventProvider.gauntletStateFor(_workingRoundForPlayer(player))?.putts ?? 0}'
                        : roundHits.toString(),
                    textAlign: TextAlign.center,
                    fontWeight: FontWeight.bold,
                  ),
          ),
          const SizedBox(width: 8),
          SizedBox(
            width: _thirdColumnWidth,
            child: leagueEventProvider.horseScoring
                ? Align(
                    alignment: Alignment.centerRight,
                    child: _lettersCell(player),
                  )
                : FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerRight,
                    child: AppText.bodySmall(
                      _showsScoreAndTime
                          ? _timeText([player])
                          : _showsSurvivalScore
                          // Time: the putts made, from the hits.
                          ? (_showsTime ? rawHitsForPercent : roundHits)
                                .toString()
                          : '${roundPercent.toStringAsFixed(0)}%',
                      textAlign: TextAlign.end,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
          ),
          if (_isDoublesNonCornhole) ...[
            const SizedBox(width: 8),
            SizedBox(
              width: _teamColumnWidth,
              child: !showMergedTeamScore
                  ? const SizedBox.shrink()
                  // HORSE: the team shares one set of letters.
                  : leagueEventProvider.horseScoring
                  ? _lettersCell(player)
                  : _showsScoreAndTime
                  // The team's score, and under it the time that orders
                  // equal scores.
                  ? FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          AppText.body(
                            teamTotal.toString(),
                            fontWeight: FontWeight.bold,
                          ),
                          AppText.label(
                            _teamTimeText(player),
                            color: context.appColors.textMuted,
                          ),
                        ],
                      ),
                    )
                  : AppText.body(
                      _showsTime ? _teamTimeText(player) : teamTotal.toString(),
                      textAlign: TextAlign.center,
                      fontWeight: FontWeight.bold,
                    ),
            ),
          ],
        ],
      ),
    );
  }
}
