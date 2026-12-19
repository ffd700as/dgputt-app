import 'package:dgputt/components/games/distance_chooser.dart';
import 'package:dgputt/components/games/exit_dialog.dart';
import 'package:dgputt/components/games/game_appbar.dart';
import 'package:dgputt/components/games/game_data_cards.dart';
import 'package:dgputt/components/games/game_summary_panel.dart';
import 'package:dgputt/components/games/progress_bar.dart';
import 'package:dgputt/components/games/putt_from.dart';
import 'package:dgputt/components/games/score_buttons.dart';
import 'package:dgputt/components/games/scoresheet.dart';
import 'package:dgputt/components/games/share/share_card_data.dart';
import 'package:dgputt/components/games/summary/session_summary_view.dart';
import 'package:dgputt/components/games/summary/summary_guide.dart';
import 'package:dgputt/components/info_header.dart';
import 'package:dgputt/design_system/app_button.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/providers/setting_provider.dart';
import 'package:dgputt/screens/home/home.dart';
import 'package:dgputt/screens/putt/games/game_session_mixin.dart';
import 'package:dgputt/services/data/db_service.dart';
import 'package:dgputt/services/data/finish_round.dart';
import 'package:dgputt/services/data/round_summary_service.dart';
import 'package:dgputt/services/data/session_highlight_service.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:dgputt/models/game_identity.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

class Streak extends StatefulWidget {
  const Streak({super.key});

  @override
  State<Streak> createState() => _StreakState();
}

class _StreakState extends State<Streak>
    with GameSessionMixin<Streak>, GameRoundActions<Streak> {
  /// This game, as every surface it appears on refers to it.
  static const GameIdentity _game = GameIdentity.streak;

  List<int> hitsPerRound = [];
  List<int> puttsPerRound = [];
  List<String?> dst = [];

  List<int> hitsPerDst = [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0];
  List<int> puttsPerDst = [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0];

  String? chosenDst = '';
  late int dstIndex;
  List<String> chosenTags = [];
  bool isLoading = false;

  int gameInit = 0;
  int putts = 0;
  int score = 0;
  double percent = 0.0;
  bool streakEnded = false;
  bool finishedEarly = false;

  bool isDstChosen = false;

  ScrollController scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    loadSessionStats();
  }

  void chooseDst(int index) {
    setState(() {
      chosenDst = dst[index];
      dstIndex = index;
      isDstChosen = true;
    });
    didChangeDependencies();
  }

  @override
  void didChangeDependencies() {
    final settings = Provider.of<SettingsProvider>(context, listen: false);
    dst = settings.dst;
    super.didChangeDependencies();
  }

  void _updateTags(List<String>? tags) {
    setState(() {
      chosenTags = tags!;
    });
  }

  bool get _isOver => streakEnded || finishedEarly;

  void setScore(int btnValue) {
    if (_isOver) return;
    setState(() {
      final bool isMiss = btnValue < 5;
      final int roundPutts = isMiss ? btnValue + 1 : 5;
      putts += roundPutts;
      puttsPerRound.add(roundPutts);
      hitsPerRound.add(btnValue);
      score += btnValue;
      percent = (score / putts) * 100;
      hitsPerDst[dstIndex] = score;
      puttsPerDst[dstIndex] = putts;
      gameInit++;

      if (isMiss) {
        streakEnded = true;
      }

      if (hitsPerRound.length > 9) {
        scrollController.animateTo(
          scrollController.position.maxScrollExtent + 40,
          duration: const Duration(milliseconds: 500),
          curve: Curves.easeOut,
        );
      }
    });
  }

  void goBack() {
    if (finishedEarly) {
      setState(() => finishedEarly = false);
      return;
    }
    if (gameInit <= 1) {
      setState(() {
        gameInit = 0;
        score = 0;
        putts = 0;
        percent = 0.0;
        hitsPerRound = [];
        puttsPerRound = [];
        hitsPerDst[dstIndex] = 0;
        puttsPerDst[dstIndex] = 0;
        streakEnded = false;
      });
    } else {
      setState(() {
        putts -= puttsPerRound.last;
        puttsPerRound.removeLast();
        hitsPerRound.removeLast();
        score = hitsPerRound.reduce((a, b) => a + b);
        percent = (score / putts) * 100;
        hitsPerDst[dstIndex] = score;
        puttsPerDst[dstIndex] = putts;
        gameInit--;
        streakEnded = false;
      });
    }
  }

  void finishEarly() {
    setState(() {
      finishedEarly = true;
    });
  }

  void canPop(bool didPop) {
    if (gameInit == 0) {
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (_) => const Home(btmNavBarIndex: 2)),
        (route) => false,
      );
    } else {
      showExitDialog(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        canPop(didPop);
      },
      child: Scaffold(
        appBar: GameAppBar(
          gameInit: gameInit,
          gameIndex: 10,
          color: context.gameColors.streak,
          title: 'streak',
          updateTags: _updateTags,
          summaryGuide: _isOver ? SummaryGuideKind.range : null,
        ),
        body: !isDstChosen
            ? Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  AppText.heading2('Choose distance'),
                  const VerticalGap.small(),
                  DistanceChooser(
                    dst: dst,
                    range: false,
                    crossAxisCount: 3,
                    itemCount: 12,
                    press: chooseDst,
                  ),
                ],
              )
            : _isOver
            ? GameSummaryPanel(
                header: SessionSummaryHero(
                  value: score,
                  hits: score,
                  putts: putts,
                  valueCaption: 'in a row',
                  distanceLabel: chosenDst,
                  // A streak ends on its one miss, so the hit rate is always
                  // n/(n+1) and says nothing about the round.
                  showHitRate: false,
                  gameKey: _game.key,
                ),
                isLoading: isLoading,
                onSave: saveAndFinish,
                onSaveAndShare: saveAndShare,
                onSaveAndPlayAgain: saveAndPlayAgain,
                onGoBack: goBack,
                summaryContent: _summaryContent(context),
              )
            : Column(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  PuttFrom(
                    dst: chosenDst,
                    finishedInit: _isOver ? gameInit : 10000000000,
                    gameInit: gameInit,
                    onlyOneDst: true,
                    putts: '5 putts',
                    isJyly: false,
                  ),
                  Flexible(
                    flex: 3,
                    child: _StreakStatsSection(
                      game: 'streak$dstIndex',
                      score: score,
                      percent: percent,
                    ),
                  ),
                  Flexible(
                    flex: 1,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        AppText.heading2('hits: '.toUpperCase()),
                        TweenAnimationBuilder(
                          tween: Tween<double>(begin: 0, end: score.toDouble()),
                          duration: const Duration(milliseconds: 400),
                          builder: (context, double value, child) {
                            return AppText.heading2(value.toInt().toString());
                          },
                        ),
                      ],
                    ),
                  ),
                  Flexible(
                    flex: 2,
                    child: ListView.builder(
                      scrollDirection: Axis.horizontal,
                      controller: scrollController,
                      itemCount: hitsPerRound.length,
                      itemBuilder: (context, index) {
                        final hits = hitsPerRound[index];
                        return Column(
                          children: [
                            AppText.label((index + 1).toString()),
                            ScoresheetCell(
                              color: hits == 5
                                  ? context.appColors.successMutedStrong
                                  : context.appColors.errorMuted,
                              height: 40,
                              width: 40,
                              score: hits.toString(),
                            ),
                          ],
                        );
                      },
                    ),
                  ),
                  Flexible(
                    flex: 1,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Flexible(
                          child: AppButton.ghost(
                            label: 'Finish Early',
                            disabled: _isOver || putts == 0,
                            onPressed: finishEarly,
                            icon: Icons.flag,
                            isLoading: false,
                          ),
                        ),
                        const InfoHeader(
                          text: '',
                          dialogContent:
                              'Finish the round early to save your current streak.\n'
                              'Your score will be saved as-is - no miss recorded.\n'
                              'An early finish can still count as a personal best.',
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    flex: 6,
                    child: ScoreButtons(
                      gameInit: gameInit,
                      finishedInit: _isOver ? gameInit : 10000000000000,
                      crossAxisCount: 4,
                      childAspectRatio: 1,
                      maxHits: '5',
                      isLoading: isLoading,
                      itemCount: 4,
                      setScore: setScore,
                      goBack: goBack,
                      updateTags: _updateTags,
                      finishGame: saveAndFinish,
                    ),
                  ),
                ],
              ),
      ),
    );
  }

  /// Reset the scoring state for another streak from the same chosen distance.
  @override
  void restartRound() {
    setState(() {
      hitsPerRound = [];
      puttsPerRound = [];
      hitsPerDst = List<int>.filled(12, 0);
      puttsPerDst = List<int>.filled(12, 0);
      gameInit = 0;
      putts = 0;
      score = 0;
      percent = 0.0;
      streakEnded = false;
      finishedEarly = false;
    });
  }

  @override
  Future<bool> saveRound() => finishRound(
    changeLoadingState: () {
      setState(() => isLoading = !isLoading);
    },
    uid: FirebaseAuth.instance.currentUser!.uid,
    game: 'Streak',
    dst: dstIndex.toString(),
    putts: putts,
    hits: score,
    score: score,
    hitsPerDst: hitsPerDst,
    puttsPerDst: puttsPerDst,
    hitsPerSequence: hitsPerRound,
    puttsPerSequence: puttsPerRound,
    percentHits: percent,
    chosenTags: chosenTags,
    finishedEarly: finishedEarly,
    context: context,
  );

  Widget _summaryContent(BuildContext context) {
    return SessionSummaryView(
      summary: const RoundSummaryService().build(
        stats: sessionStats,
        statsKey: 'streak$dstIndex',
        // One distance, one unbroken run of putts - there is nothing to break
        // the round into, so no strip.
        boxes: const [],
        stripTitle: '',
        roundPutts: putts,
        levelKeyPrefix: 'streak',
        // Nothing is fixed but the stopping rule, so the streak length is a
        // geometric count rather than hits out of N.
        model: ScoreModel.streakLength,
        scoreDistanceIndex: dstIndex,
        date: sessionDate,
      ),
      score: score,
      gameKey: _game.key,
      highlight: _highlight(),
    );
  }

  /// The "best true thing" for this session - shared by the share card and
  /// the summary's compare row so both agree on the same achievement.
  String _highlight() => SessionHighlightService().describe(
    stats: sessionStats,
    game: _game.key,
    gameName: _game.name,
    statsKey: 'streak$dstIndex',
    value: score,
    flawless: false,
    date: sessionDate,
  );

  @override
  ShareCardData buildShareData() {
    return ShareCardData(
      gameKey: _game.key,
      title: _game.name,
      score: '$score',
      scoreSubtitle: 'Hits in a row',
      stat: ShareStat('MADE', '${percent.round()}%'),
      secondaryStat: ShareStat('RANGE', chosenDst ?? ''),
      flag: nationalityFlag,
      date: sessionDate,
      highlight: _highlight(),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Streak-specific stats section with custom progress bar logic
// ─────────────────────────────────────────────────────────────────────────────

class _StreakStatsSection extends StatefulWidget {
  final String game;
  final int score;
  final double percent;

  const _StreakStatsSection({
    required this.game,
    required this.score,
    required this.percent,
  });

  @override
  State<_StreakStatsSection> createState() => _StreakStatsSectionState();
}

class _StreakStatsSectionState extends State<_StreakStatsSection> {
  late Future<DatabaseEvent> _future;

  @override
  void initState() {
    super.initState();
    _future = DbService().fetchTotalGameData(widget.game);
  }

  @override
  Widget build(BuildContext context) {
    final screenWidth = context.appView.logicalWidth;

    return FutureBuilder<DatabaseEvent>(
      future: _future,
      builder: (context, snapshot) {
        int gamePb = 0;
        double avgStreak = 0;
        double avgPercent = 0;
        double pbPercent = 0;

        if (snapshot.connectionState == ConnectionState.done) {
          final statsData = snapshot.data?.snapshot.value as Map?;
          if (statsData != null) {
            final int gameHits = statsData['hits'] ?? 0;
            final int gamePutts = statsData['putts'] ?? 0;
            final int gameRounds = statsData['rounds'] ?? 0;
            gamePb = statsData['pb'] ?? 0;
            if (gameRounds > 0) {
              avgStreak = gameHits / gameRounds;
            }
            if (gamePb > 0) {
              avgPercent = gamePutts > 0 ? (gameHits / gamePutts) * 100 : 0.0;
              final bool pbFinishedEarly =
                  statsData['pbFinishedEarly'] as bool? ?? false;
              pbPercent = pbFinishedEarly
                  ? 100.0
                  : (gamePb / (gamePb + 1)) * 100;
            }
          }
        }

        // Progress bar logic:
        // Phase 1 (score <= pb): pb anchored at far right, score fills left→right
        // Phase 2 (score > pb): score is the new right edge, pb and avg markers slide left
        final int progressScore;
        final int progressTotal;
        double pbMarkerWidth;
        double avgMarkerWidth;

        if (gamePb == 0 || widget.score == 0) {
          progressScore = widget.score;
          progressTotal = widget.score == 0 ? 1 : widget.score;
          pbMarkerWidth = 0;
          avgMarkerWidth = 0;
        } else if (widget.score <= gamePb) {
          progressScore = widget.score;
          progressTotal = gamePb;
          pbMarkerWidth = screenWidth;
          avgMarkerWidth = avgStreak > 0
              ? screenWidth * (avgStreak / gamePb)
              : 0;
        } else {
          // score has exceeded PB
          progressScore = widget.score;
          progressTotal = widget.score;
          pbMarkerWidth = screenWidth * (gamePb / widget.score);
          avgMarkerWidth = avgStreak > 0
              ? screenWidth * (avgStreak / widget.score)
              : 0;
        }

        return Column(
          children: [
            GameDataCards(
              avg: avgStreak,
              pb: gamePb,
              percent: widget.percent,
              score: widget.score,
              hits: true,
              jyly: false,
              avgPercent: avgPercent,
              pbPercent: pbPercent,
            ),
            const VerticalGap.small(),
            ProgressBar(
              halfWay: false,
              avgMarkerlineWidth: avgMarkerWidth,
              ghostMarkerlineWidth: 0,
              pbMarkerlineWidth: pbMarkerWidth,
              percent: widget.percent,
              score: progressScore,
              putts: progressTotal,
            ),
          ],
        );
      },
    );
  }
}
