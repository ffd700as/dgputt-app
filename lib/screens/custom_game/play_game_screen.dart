import 'package:dgputt/components/games/exit_dialog.dart';
import 'package:dgputt/components/games/game_description.dart';
import 'package:dgputt/components/games/game_summary_panel.dart';
import 'package:dgputt/components/games/putt_from.dart';
import 'package:dgputt/components/games/score_buttons.dart';
import 'package:dgputt/components/games/share/share_card_data.dart';
import 'package:dgputt/components/games/summary/session_summary_view.dart';
import 'package:dgputt/components/games/summary/summary_guide.dart';
import 'package:dgputt/components/games/tag_sheet.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/models/custom_game.dart';
import 'package:dgputt/models/format_config.dart';
import 'package:dgputt/models/round.dart';
import 'package:dgputt/models/station_variant.dart';
import 'package:dgputt/providers/setting_provider.dart';
import 'package:dgputt/screens/custom_game/edit_game_screen.dart';
import 'package:dgputt/screens/custom_game/widgets/station_scoresheet.dart';
import 'package:dgputt/screens/putt/games/game_session_mixin.dart';
import 'package:dgputt/services/data/finish_round.dart';
import 'package:dgputt/services/data/round_summary_service.dart';
import 'package:dgputt/services/data/session_highlight_service.dart';
import 'package:dgputt/services/league/stations/stations_stats_round.dart';
import 'package:dgputt/utils/custom_game_round.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// Plays a game the player made: every station once, for points.
class PlayGameScreen extends StatefulWidget {
  const PlayGameScreen({super.key, required this.game});

  final CustomGame game;

  @override
  State<PlayGameScreen> createState() => _PlayGameScreenState();
}

class _PlayGameScreenState extends State<PlayGameScreen>
    with GameSessionMixin<PlayGameScreen>, GameRoundActions<PlayGameScreen> {
  late CustomGame _game = widget.game;

  /// Hits per station played so far.
  final List<int> _hits = [];
  List<String> _tags = [];
  bool _saving = false;

  FormatConfig get _config => _game.config;
  List<StationDef> get _stations => _config.stations;
  bool get _finished => _hits.length == _stations.length;
  int get _score => _config.roundPoints(_hits);
  int get _made => _hits.fold(0, (a, b) => a + b);
  int get _taken =>
      _stations.take(_hits.length).fold(0, (sum, s) => sum + s.putts);
  String get _statsKey => StationVariant.gameKeyFor(_config);

  @override
  void initState() {
    super.initState();
    loadSessionStats();
  }

  void _setScore(int hits) => setState(() => _hits.add(hits));

  void _goBack() {
    if (_hits.isNotEmpty) setState(_hits.removeLast);
  }

  void _leave() {
    if (_hits.isEmpty) {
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
      setState(() => _game = game);
    }
  }

  /// The round as the statistics store it.
  StationsStatsRound get _statsRound => StationsStatsRound.from(
    cfg: _config,
    round: Round(
      hitsPerSequence: _hits,
      puttsPerSequence: [for (final s in _stations) s.putts],
    ),
    roundIndex: 0,
  )!;

  @override
  Future<bool> saveRound() {
    final stats = _statsRound;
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
      hitsPerSequence: [..._hits],
      puttsPerSequence: [for (final s in _stations) s.putts],
      percentHits: _made / _taken * 100,
      chosenTags: _tags,
      extraFields: {
        StationsStatsRound.detailsField: stats.details,
        ...customGameRoundFields(_game),
      },
      context: context,
    );
  }

  @override
  void restartRound() => setState(_hits.clear);

  String _highlight() => SessionHighlightService().describe(
    stats: sessionStats,
    game: _statsKey,
    gameName: _game.name,
    statsKey: _statsKey,
    value: _score,
    flawless: _score == _game.maxScore,
    date: sessionDate,
  );

  @override
  ShareCardData buildShareData() => ShareCardData(
    gameKey: _statsKey,
    title: _game.name,
    iconData: _game.icon.data,
    score: '$_score',
    scoreUnit: '/ ${_game.maxScore}',
    stat: ShareStat('MADE', '${(_made / _taken * 100).round()}%'),
    flag: nationalityFlag,
    date: sessionDate,
    highlight: _highlight(),
  );

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final distances = context.watch<SettingsProvider>().dst;
    return PopScope(
      canPop: _hits.isEmpty,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _leave();
      },
      child: Scaffold(
        appBar: AppBar(
          // Solid, so the status bar gets dark icons in light mode.
          backgroundColor: Color.alphaBlend(
            colors.ctaPrimary.withAlpha(20),
            colors.background,
          ),
          centerTitle: true,
          leading: IconButton(
            icon: Icon(Icons.adaptive.arrow_back, color: colors.textPrimary),
            onPressed: _leave,
          ),
          title: AppText.heading2(
            _game.name.toLowerCase(),
            color: colors.ctaPrimary,
          ),
          actions: [
            if (_hits.isEmpty)
              IconButton(
                tooltip: 'Edit game',
                icon: const Icon(Icons.edit),
                onPressed: _edit,
              ),
            if (_finished)
              GameDescriptionSheet(
                summaryGuide: SummaryGuideKind.range,
                gameColor: colors.ctaPrimary,
              ),
            TagSheet(update: (tags) => _tags = tags ?? []),
          ],
        ),
        body: _finished ? _summary(distances) : _playing(distances),
      ),
    );
  }

  Widget _playing(List<String> distances) {
    final station = _stations[_hits.length];
    final putts = station.putts;
    return Column(
      children: [
        Padding(
          padding: context.appDimensions.paddingPage,
          child: PuttFrom(
            dstList: [for (final s in _stations) distances[s.distanceIndex!]],
            gameInit: _hits.length,
            finishedInit: _stations.length,
            onlyOneDst: false,
            isJyly: false,
            putts: '$putts ${putts == 1 ? 'putt' : 'putts'}',
          ),
        ),
        _ScoreLine(
          score: _score,
          maxScore: _game.maxScore,
          station: _hits.length + 1,
          stations: _stations.length,
        ),
        Expanded(
          child: StationScoresheet(
            distances: [for (final s in _stations) distances[s.distanceIndex!]],
            hits: _hits,
          ),
        ),
        // One number button per hit below the maximum, which has its own.
        ScoreButtons(
          gameInit: _hits.length,
          finishedInit: _stations.length,
          crossAxisCount: putts > 1 ? putts - 1 : 1,
          childAspectRatio: putts > 1 ? 6 / (putts - 1) : 1,
          itemCount: putts - 1,
          maxHits: '$putts',
          isLoading: _saving,
          setScore: _setScore,
          goBack: _goBack,
        ),
      ],
    );
  }

  Widget _summary(List<String> distances) {
    final stats = _statsRound;
    return GameSummaryPanel(
      isLoading: _saving,
      onSave: saveAndFinish,
      onSaveAndShare: saveAndShare,
      onSaveAndPlayAgain: saveAndPlayAgain,
      onGoBack: _goBack,
      header: SessionSummaryHero(
        value: _score,
        outOf: _game.maxScore,
        hits: stats.hits,
        putts: stats.putts,
        gameKey: _statsKey,
        gameIcon: _game.icon.data,
      ),
      summaryContent: SessionSummaryView(
        summary: const RoundSummaryService().build(
          stats: sessionStats,
          statsKey: _statsKey,
          boxes: RoundBoxes.byLadder(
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
        score: _score,
        gameKey: _statsKey,
        gameName: _game.name,
        highlight: _highlight(),
        showMilestones: _game.countInTotals,
      ),
    );
  }
}

class _ScoreLine extends StatelessWidget {
  const _ScoreLine({
    required this.score,
    required this.maxScore,
    required this.station,
    required this.stations,
  });

  final int score;
  final int maxScore;
  final int station;
  final int stations;

  @override
  Widget build(BuildContext context) {
    final muted = context.appColors.textMuted;
    return Padding(
      padding: context.appDimensions.paddingPage,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          AppText.body('Station $station of $stations', color: muted),
          AppText.heading2('$score / $maxScore'),
        ],
      ),
    );
  }
}
