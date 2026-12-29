import 'dart:async';

import 'package:dgputt/components/games/exit_dialog.dart';
import 'package:dgputt/components/games/game_description.dart';
import 'package:dgputt/components/games/game_summary_panel.dart';
import 'package:dgputt/components/games/share/share_card_data.dart';
import 'package:dgputt/components/games/summary/session_summary_view.dart';
import 'package:dgputt/components/games/summary/summary_guide.dart';
import 'package:dgputt/components/games/tag_sheet.dart';
import 'package:dgputt/components/start_countdown.dart';
import 'package:dgputt/design_system/app_button.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/horizontal_gap.dart';
import 'package:dgputt/models/custom_game.dart';
import 'package:dgputt/models/format_config.dart';
import 'package:dgputt/models/station_variant.dart';
import 'package:dgputt/providers/setting_provider.dart';
import 'package:dgputt/screens/custom_game/edit_game_screen.dart';
import 'package:dgputt/screens/custom_game/widgets/clock_panel.dart';
import 'package:dgputt/screens/custom_game/widgets/distance_prompt.dart';
import 'package:dgputt/screens/custom_game/widgets/game_result.dart';
import 'package:dgputt/screens/custom_game/widgets/score_board.dart';
import 'package:dgputt/screens/custom_game/widgets/score_entry.dart';
import 'package:dgputt/screens/putt/games/game_session_mixin.dart';
import 'package:dgputt/services/custom_game/own_game_rounds.dart';
import 'package:dgputt/services/custom_game/own_game_rules.dart';
import 'package:dgputt/services/data/finish_round.dart';
import 'package:dgputt/services/data/round_summary_service.dart';
import 'package:dgputt/services/data/session_highlight_service.dart';
import 'package:dgputt/services/league/stations/stations_stats_round.dart';
import 'package:dgputt/services/sound_effects_service.dart';
import 'package:dgputt/utils/custom_game_round.dart';
import 'package:dgputt/utils/custom_game_session.dart';
import 'package:dgputt/utils/own_game_stats.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/services.dart' show HapticFeedback;
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// Plays a game the player made, whichever way it is played.
class PlayGameScreen extends StatefulWidget {
  const PlayGameScreen({
    super.key,
    required this.game,
    this.loadRounds = loadOwnGameRounds,
  });

  final CustomGame game;

  final LoadGameRounds loadRounds;

  @override
  State<PlayGameScreen> createState() => _PlayGameScreenState();
}

class _PlayGameScreenState extends State<PlayGameScreen>
    with GameSessionMixin<PlayGameScreen>, GameRoundActions<PlayGameScreen> {
  late CustomGame _game = widget.game;
  late CustomGameSession _session = CustomGameSession(_game.config);
  List<String> _tags = [];
  bool _saving = false;

  /// The player's earlier rounds of this setup, or null until loaded.
  OwnGameStats? _stats;

  /// The rounds behind [_stats].
  List<Map<Object?, Object?>>? _rounds;

  /// Repaints a running clock.
  Timer? _ticker;

  /// Runs just after Stop or a chosen distance. Score taps are dropped meanwhile, so a double tap
  /// can't land on the score button that takes its place.
  Timer? _justStopped;
  static const Duration _stopTapGuard = Duration(milliseconds: 400);

  FormatConfig get _config => _game.config;
  String get _statsKey => StationVariant.gameKeyFor(_config);

  @override
  void initState() {
    super.initState();
    loadSessionStats();
    if (_config.isTimed) {
      unawaited(
        SoundEffectsService.instance.preload([
          ...StartCountdown.sounds,
          SoundEffect.timeUp,
        ]),
      );
    }
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _justStopped?.cancel();
    super.dispose();
  }

  @override
  Future<void> loadSessionStats() =>
      Future.wait([super.loadSessionStats(), _loadOwnStats()]);

  /// From the rounds themselves, so games kept out of the totals have an
  /// average and a best too.
  Future<void> _loadOwnStats() async {
    final key = _statsKey;
    try {
      final rounds = await widget.loadRounds(key);
      if (!mounted || key != _statsKey) return;
      setState(() {
        _rounds = rounds;
        _stats = OwnGameStats.of(key, rounds);
      });
    } catch (error) {
      debugPrint('Earlier rounds not loaded: $error');
    }
  }

  void _newSession() {
    _ticker?.cancel();
    _session = CustomGameSession(_config);
  }

  void _undo() => setState(() {
    _session.undo();
    if (!_session.running) _ticker?.cancel();
  });

  void _startClock() {
    setState(_session.startClock);
    _ticker?.cancel();
    _ticker = Timer.periodic(const Duration(milliseconds: 100), (_) => _tick());
  }

  void _tick() {
    if (!_session.running) {
      _ticker?.cancel();
      return;
    }
    if (_session.timeIsUp) {
      _stopClock();
      unawaited(SoundEffectsService.instance.play(SoundEffect.timeUp));
      unawaited(HapticFeedback.heavyImpact());
    } else {
      setState(() {});
    }
  }

  void _stopClock() {
    _ticker?.cancel();
    setState(() {
      _session.stopClock();
      _guardScoreTaps();
    });
  }

  void _chooseDistance(int index) => setState(() {
    _session.chooseDistance(index);
    _guardScoreTaps();
  });

  void _guardScoreTaps() {
    _justStopped?.cancel();
    _justStopped = Timer(_stopTapGuard, () => setState(() {}));
  }

  void _leave() {
    if (_session.isFresh) {
      Navigator.of(context).pop();
    } else {
      showExitDialog(context);
    }
  }

  Future<void> _edit() async {
    final result = await Navigator.of(context).push<EditGameResult>(
      MaterialPageRoute(builder: (_) => EditGameScreen(game: _game)),
    );
    if (result == null || !mounted) return;
    final game = result.game;
    if (game == null) {
      Navigator.of(context).pop();
    } else {
      setState(() {
        _game = game;
        _stats = null;
        _rounds = null;
        _newSession();
      });
      // The rules may have changed, and with them which rounds compare.
      await loadSessionStats();
    }
  }

  @override
  Future<bool> saveRound() {
    final stats = _session.statsRound!;
    return finishRound(
      changeLoadingState: () => setState(() => _saving = !_saving),
      uid: FirebaseAuth.instance.currentUser!.uid,
      game: stats.game,
      dst: '',
      score: stats.score,
      hits: stats.hits,
      putts: stats.putts,
      hitsPerDst: stats.hitsPerDst,
      puttsPerDst: stats.puttsPerDst,
      hitsPerSequence: [..._session.hits],
      puttsPerSequence: [..._session.putts],
      percentHits: _percentMade,
      chosenTags: [
        ..._tags,
        if (stats.incomplete) StationsStatsRound.incompleteTag,
      ],
      extraFields: {
        StationsStatsRound.detailsField: stats.details,
        ...customGameRoundFields(_game),
      },
      context: context,
    );
  }

  double get _percentMade => _session.made / _session.taken * 100;

  @override
  void restartRound() => setState(_newSession);

  /// A round without a result, such as a target not reached, is never a best.
  String _highlight(GameResult result) => _session.statsRound!.incomplete
      ? SessionHighlightService.fallback
      : SessionHighlightService().describe(
          stats: switch (_rounds) {
            final rounds? => OwnGameStats.asTotals(
              _statsKey,
              rounds,
              sessionDate,
            ),
            null => sessionStats,
          },
          game: _statsKey,
          gameName: _game.name,
          statsKey: _statsKey,
          value: result.value,
          flawless: result.flawless,
          date: sessionDate,
        );

  @override
  ShareCardData buildShareData() {
    final result = gameResultOf(_session);
    return ShareCardData(
      gameKey: _statsKey,
      title: _game.name,
      iconData: _game.icon.data,
      color: _game.color.of(context),
      score: result.text ?? '${result.value}',
      scoreUnit: result.outOf != null
          ? '/ ${result.outOf}'
          : result.caption ?? '',
      stat: ShareStat('MADE', '${_percentMade.round()}%'),
      flag: nationalityFlag,
      date: sessionDate,
      highlight: _highlight(result),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final gameColor = _game.color.of(context);
    final distances = context.watch<SettingsProvider>().dst;
    return PopScope(
      canPop: _session.isFresh,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _leave();
      },
      child: Scaffold(
        appBar: AppBar(
          // Solid, so the status bar gets dark icons in light mode.
          backgroundColor: Color.alphaBlend(
            gameColor.withAlpha(20),
            colors.background,
          ),
          centerTitle: true,
          leading: IconButton(
            icon: Icon(Icons.adaptive.arrow_back, color: colors.textPrimary),
            onPressed: _leave,
          ),
          title: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(_game.icon.data, color: gameColor),
              const HorizontalGap.small(),
              Flexible(
                child: AppText.heading2(
                  _game.name.toLowerCase(),
                  color: gameColor,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          actions: [
            if (_session.isFresh)
              IconButton(
                tooltip: 'Edit game',
                icon: const Icon(Icons.edit),
                onPressed: _edit,
              ),
            GameDescriptionSheet(
              description: _game.description,
              steps: ownGameRules(_config, distances),
              summaryGuide: _session.finished ? SummaryGuideKind.range : null,
              gameColor: gameColor,
            ),
            TagSheet(update: (tags) => _tags = tags ?? []),
          ],
        ),
        body: _session.finished ? _summary(distances) : _playing(distances),
      ),
    );
  }

  Widget _playing(List<String> distances) => Column(
    children: [
      Expanded(
        child: _session.needsDistance
            ? DistancePrompt(
                session: _session,
                distances: distances,
                onChoose: _chooseDistance,
                onUndo: _session.canUndo ? _undo : null,
              )
            : SingleChildScrollView(
                padding: context.appDimensions.paddingPage,
                child: ScoreBoard(
                  session: _session,
                  color: _game.color.of(context),
                  distances: distances,
                  stats: _stats,
                ),
              ),
      ),
      if (_session.canPause && _session.running && !_session.needsStop)
        AppButton.text(
          label: 'Pause',
          icon: Icons.pause,
          onPressed: _stopClock,
        ),
      if (!_session.needsDistance) SafeArea(top: false, child: _entry()),
    ],
  );

  /// The score buttons, or the clock when it has to be used first.
  Widget _entry() {
    final onUndo = _session.canUndo ? _undo : null;
    if (_session.needsStart || _session.paused) {
      return ClockPanel.start(
        // A new station starts without a countdown left over.
        key: ValueKey('start_${_session.played}'),
        label: _session.paused ? 'Resume' : 'Start',
        onStart: _startClock,
        onUndo: onUndo,
      );
    }
    if (_session.needsStop) {
      return ClockPanel.stop(onStop: _stopClock, onUndo: onUndo);
    }
    return AbsorbPointer(
      absorbing: _justStopped?.isActive ?? false,
      child: ScoreEntry(
        key: ValueKey('entry_${_session.played}'),
        session: _session,
        onChanged: () => setState(() {}),
        onUndo: _undo,
      ),
    );
  }

  Widget _summary(List<String> distances) {
    final stats = _session.statsRound!;
    final result = gameResultOf(_session);
    return GameSummaryPanel(
      isLoading: _saving,
      onSave: saveAndFinish,
      onSaveAndShare: saveAndShare,
      onSaveAndPlayAgain: saveAndPlayAgain,
      onGoBack: _undo,
      header: SessionSummaryHero(
        value: result.value,
        valueText: result.text,
        outOf: result.outOf,
        valueCaption: result.caption,
        hits: stats.hits,
        putts: stats.putts,
        gameKey: _statsKey,
        gameIcon: _game.icon.data,
        gameColor: _game.color.of(context),
      ),
      summaryContent: SessionSummaryView(
        summary: const RoundSummaryService().build(
          stats: sessionStats,
          statsKey: _statsKey,
          // Survival can go on for more distances than there is room for.
          boxes: _config.roundEnd == RoundEnd.survival
              ? const []
              : RoundBoxes.byLadder(
                  hitsPerDst: stats.hitsPerDst,
                  puttsPerDst: stats.puttsPerDst,
                  labels: distances,
                  firstLadderIndex: 0,
                ),
          stripTitle: 'By distance',
          roundPutts: stats.putts,
          date: sessionDate,
          // The usual range is worked out from hits, so it says nothing
          // about a score where a hit can be worth more than one point.
          model: _game.scoreIsHits ? ScoreModel.made : ScoreModel.none,
        ),
        score: result.value,
        gameKey: _statsKey,
        gameName: _game.name,
        gameColor: _game.color.of(context),
        highlight: _highlight(result),
        showMilestones: _game.countInTotals,
      ),
    );
  }
}
