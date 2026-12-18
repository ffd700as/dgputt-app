import 'package:dgputt/components/games/lives_chooser.dart';
import 'package:dgputt/components/games/exit_dialog.dart';
import 'package:dgputt/components/games/game_appbar.dart';
import 'package:dgputt/components/games/game_summary_panel.dart';
import 'package:dgputt/components/games/putt_from.dart';
import 'package:dgputt/components/games/score_buttons.dart';
import 'package:dgputt/components/games/share/share_card_data.dart';
import 'package:dgputt/components/games/summary/session_summary_view.dart';
import 'package:dgputt/providers/setting_provider.dart';
import 'package:dgputt/screens/home/home.dart';
import 'package:dgputt/screens/putt/games/game_session_mixin.dart';
import 'package:dgputt/services/data/db_service.dart';
import 'package:dgputt/services/data/finish_round.dart';
import 'package:dgputt/services/data/round_summary_service.dart';
import 'package:dgputt/services/data/session_highlight_service.dart';
import 'package:dgputt/theme/size_config.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:dgputt/models/game_identity.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:dgputt/components/games/summary/summary_guide.dart';
import 'package:dgputt/components/info_header.dart';
import 'package:dgputt/components/games/statscard.dart';
import 'package:dgputt/components/games/distance_strip.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/design_system/app_button.dart';

class Survival extends StatefulWidget {
  const Survival({super.key});

  @override
  State<Survival> createState() => _SurvivalState();
}

class _SurvivalState extends State<Survival>
    with GameSessionMixin<Survival>, GameRoundActions<Survival> {
  /// This game, as every surface it appears on refers to it.
  static const GameIdentity _game = GameIdentity.survival;

  dynamic totalGameData;
  late String uid;
  late DbService dbService;
  IconData? avgIcon;
  Color? avgIconColor;
  IconData? pbIcon;
  Color? pbIconColor;
  late final ScrollController _scrollController;
  Future<void>? loadDataFuture;

  @override
  void initState() {
    super.initState();
    dbService = DbService();
    uid = FirebaseAuth.instance.currentUser!.uid;
    _scrollController = ScrollController();
    loadSessionStats();
  }

  Future<void> _loadData() async {
    DatabaseEvent totalGameDataDbEvent = await dbService.fetchTotalGameData(
      'survival$initLives${isRienk ? 'r' : 's'}',
    );

    setState(() {
      totalGameData = totalGameDataDbEvent.snapshot.value;
      final int? scoreNum = totalGameData?['score'];
      final int? roundsNum = totalGameData?['rounds'];
      final int? pbNum = totalGameData?['pb'];

      // Generate Avg string
      if ((roundsNum ?? 0) > 0 && scoreNum != null) {
        final double valM = scoreNum / roundsNum! + 4;

        if (valM > 15) {
          final int extra = (valM - 15).round();
          avgIcon = isRienk ? Icons.circle : Icons.favorite;
          avgIconColor = isRienk
              ? context.appColors.warning
              : context.appColors.error;
          if (units == 'Meter') {
            avgString = extra <= 1 ? '15 m &' : '15 m + $extra';
          } else {
            // convert 15 meters to feet
            avgString = extra <= 1 ? '50 ft &' : '50 ft + $extra';
          }
        } else {
          if (units == 'Meter') {
            avgString = '${valM.toStringAsFixed(1)} m';
          } else {
            final double valF = valM * 3.28084;
            avgString = '${valF.toStringAsFixed(0)} ft';
          }
        }
        avgIndex = (valM.floor() - 4).clamp(0, dst.length - 1);
      } else {
        avgString = '-';
        avgIndex = -1;
      }

      // Generate PB string
      if (pbNum != null) {
        final int valM = pbNum + 4;
        if (valM > 15) {
          final int extra = (valM - 15);
          pbIcon = isRienk ? Icons.circle : Icons.favorite;
          pbIconColor = isRienk
              ? context.appColors.warning
              : context.appColors.error;
          if (units == 'Meter') {
            pbString = extra == 1 ? '15 m &' : '15 m & $extra';
          } else {
            pbString = extra == 1 ? '50 ft &' : '50 ft & $extra';
          }
        } else {
          if (units == 'Meter') {
            pbString = '${valM.toStringAsFixed(0)} m';
          } else {
            final double valF = valM * 3.28084;
            pbString = '${valF.toStringAsFixed(0)} ft';
          }
        }
        pbIndex = (valM.floor() - 4).clamp(0, dst.length - 1);
      } else {
        pbString = '-';
        pbIndex = -1;
      }
    });
  }

  List<int> hitsPerDst = [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0];
  List<int> puttsPerDst = [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0];
  List<int> missesPerDst = [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0];
  List<int> hitsPerRound = [];
  List<int> puttsPerRound = [];
  List<String?> dst = [];
  List<String?> chosableDst = [];
  List<String> chosenTags = [];

  final List<SurvivalScore> _roundData = [];
  List<SurvivalScore> get roundData {
    return [..._roundData];
  }

  List<SurvivalScore> scoresInfo = [];

  int gameInit = 0;
  int lives = 3;
  int initLives = 3;
  int windowStart = 0;
  int score = 0;
  int putts = 0;
  int hits = 0;
  int roundDst = 0;

  double percent = 0.0;

  bool isLoading = false;
  bool isShareView = false;
  bool isLivesChosen = false;
  bool isFinished = false;
  bool finishedEarly = false;
  bool isRienk = false;

  late String units;
  String avgString = '–', pbString = '–';
  int avgIndex = -1, pbIndex = -1;
  String appBarTitle = 'survival';

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();

    // Read units once from your SettingsProvider
    final settings = Provider.of<SettingsProvider>(context, listen: false);
    units = settings.units ?? 'Meter';

    // Populate dst based on the current units
    dst = settings.dst;
  }

  void chooseLives(int livesChosen, bool isRienk) {
    setState(() {
      initLives =
          livesChosen; // Directly set lives based on the chosen value (2 or 3)
      lives = initLives;
      isLivesChosen = true;
      gameInit = 1;
      roundDst = 0;
      this.isRienk = isRienk;
      appBarTitle = isRienk ? 'Rienk survival' : 'Classic survival';
    });
    loadDataFuture = _loadData();
  }

  void setScore(int btnValue) {
    setState(() {
      hits += btnValue;
      putts += isRienk ? lives : 1;
      hitsPerDst[roundDst] += btnValue;
      puttsPerDst[roundDst] += isRienk ? lives : 1;
      percent = hits / putts * 100;

      // Calculate how many lives were lost this action
      final int livesLost = isRienk ? lives - btnValue : 1 - btnValue;

      var roundData = SurvivalScore(
        hits: btnValue,
        putts: isRienk ? lives : 1,
        roundDst: roundDst,
        lives: lives,
        livesLost: livesLost,
        windowStart: windowStart,
      );
      scoresInfo.add(roundData);
      hitsPerRound.add(roundData.hits!);
      puttsPerRound.add(1);

      // Update remaining lives
      lives = lives - livesLost;
      // If no lives remain, mark the game as finished
      if (lives == 0) {
        isFinished = true;
        gameInit = 2;
      }
      // (Optional) record livesLost in your per-distance stats if you need it:
      missesPerDst[roundDst] += livesLost;
      // Advance to next distance if the game is still in progress
      if (!isFinished && btnValue > 0) {
        if (roundDst == dst.length - 1) {
          isFinished = true;
          gameInit = 2;
          // slide window if needed
        } else if (roundDst >= windowStart + 2 &&
            windowStart + 4 < dst.length - 1) {
          windowStart++;
          roundDst++;
        } else {
          roundDst++;
        }
      }
    });
    _scheduleDistanceScroll();
  }

  void goBack() {
    setState(() {
      if (putts == 0) {
        return;
      }
      // Retrieve the last recorded round state.
      var lastScore = scoresInfo.last;

      isFinished = false;
      gameInit = 1;
      hits -= lastScore.hits!;
      putts -= lastScore.putts!;

      // Restore both roundDst and windowStart to previous state.
      roundDst = lastScore.roundDst!;
      windowStart = lastScore.windowStart!;
      lives = lastScore.lives!;
      percent = putts > 0 ? (hits / putts * 100) : 0;

      // Undo per-distance stats
      missesPerDst[lastScore.roundDst!] -= lastScore.livesLost!;
      hitsPerDst[lastScore.roundDst!] -= lastScore.hits!;
      puttsPerDst[lastScore.roundDst!] -=
          (lastScore.hits! + lastScore.livesLost!);

      // Remove this round from the stored rounds.
      scoresInfo.removeLast();
      hitsPerRound.removeLast();
      puttsPerRound.removeLast();
    });
    _scheduleDistanceScroll();
  }

  /// The finished summary replaces [DistanceStrip], detaching its controller.
  /// Wait for the frame, then scroll only while the strip is still attached.
  void _scheduleDistanceScroll() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scrollController.hasClients) return;

      final double screenWidth = context.appView.logicalWidth;
      const double itemExtent = 58.0;
      final double targetOffset =
          roundDst * itemExtent - (screenWidth - itemExtent) / 2;
      final double offset = targetOffset.clamp(
        _scrollController.position.minScrollExtent,
        _scrollController.position.maxScrollExtent,
      );
      _scrollController.animateTo(
        offset,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeInOut,
      );
    });
  }

  dynamic finishEarly() {
    setState(() {
      finishedEarly = true;
      gameInit = 2;
      isFinished = true;
      chosenTags.add('Incomplete');
    });
  }

  dynamic unFinishEarly() {
    setState(() {
      finishedEarly = false;
      gameInit = 1;
      isFinished = false;
      chosenTags.remove('Incomplete');
    });
  }

  void _updateTags(List<String>? tags) {
    setState(() {
      chosenTags = tags!;
    });
  }

  dynamic canPop(dynamic canItPop) {
    if (gameInit == 0) {
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (_) => const Home(btmNavBarIndex: 2)),
        (route) => false,
      );
      return true;
    } else {
      showExitDialog(context);
    }
    return true;
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    SizeConfig().init(context);

    final appBarColor = isRienk
        ? context.appColors.warning
        : context.gameColors.survival;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        canPop(didPop);
      },
      child: Scaffold(
        appBar: GameAppBar(
          gameInit: putts,
          gameIndex: 8,
          color: appBarColor,
          title: appBarTitle,
          updateTags: _updateTags,
          summaryGuide: isFinished ? SummaryGuideKind.range : null,
        ),
        body: !isLivesChosen
            ? LivesChooser(onSelected: chooseLives)
            : isFinished
            ? GameSummaryPanel(
                header: SessionSummaryHero(
                  value: _survivalScore,
                  valueText: _scoreDistance,
                  hits: hits,
                  putts: putts,
                  // The mode is already in the app bar; the icon says which
                  // kind of counter this is without repeating it.
                  valueCaption: '$initLives',
                  captionIcon: isRienk ? Icons.circle : Icons.favorite,
                  captionIconColor: isRienk
                      ? context.appColors.warning
                      : context.appColors.error,
                  gameKey: _game.key,
                  // Rienk runs on its own colour throughout, app bar
                  // included - the hero has to match or the band breaks.
                  gameColor: appBarColor,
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
                  Flexible(
                    flex: 2,
                    child: PuttFrom(
                      dst: dst[roundDst],
                      finishedInit: lives == 0 ? gameInit : 10000000,
                      gameInit: gameInit,
                      onlyOneDst: true,
                      putts: isRienk
                          ? '$lives putt${lives == 1 ? '' : 's'}'
                          : '1 putt',
                      isJyly: false,
                    ),
                  ),
                  Row(
                    children: [
                      Expanded(
                        child: StatsCard(
                          // Average distance card
                          label: 'Average',
                          value: avgString,
                          icon: avgIcon,
                          iconColor: avgIconColor,
                          color: context.appColors.secondary,
                        ),
                      ),
                      Expanded(
                        child: StatsCard(
                          // Personal Best distance card
                          label: 'Personal Best',
                          value: pbString,
                          icon: pbIcon,
                          iconColor: pbIconColor,
                          color: context.appColors.success,
                        ),
                      ),
                    ],
                  ),
                  Flexible(
                    // The row of hearts
                    flex: 1,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: List.generate(initLives, (index) {
                        return SurvivalLives(
                          totalLives: lives,
                          lifeIndex: index,
                          isRienk: isRienk,
                        );
                      }),
                    ),
                  ),
                  Flexible(
                    // Display the distance strip
                    flex: 2,
                    child: DistanceStrip(
                      distances: dst,
                      hitsPerDst: hitsPerDst,
                      missesPerDst: missesPerDst,
                      roundDst: roundDst,
                      isFinished: isFinished,
                      isRienk: isRienk,
                      controller: _scrollController,
                      pbIndex: pbIndex,
                      avgIndex: avgIndex,
                    ),
                  ),
                  Flexible(
                    flex: 2,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        AppButton.ghost(
                          label: 'Finish Early',
                          onPressed: (isFinished || putts == 0) == true
                              ? null
                              : (finishEarly) as void Function()?,
                          icon: Icons.flag,
                          isLoading: false,
                        ),
                        const InfoHeader(
                          text: '',
                          dialogContent:
                              'Finish the round early if you reach your target distance.\n'
                              'Survival is finished when you are out of lives.\n'
                              'A round that is finished early will be saved and tagged with "Incomplete.',
                        ),
                      ],
                    ),
                  ),
                  if (isRienk) const VerticalGap.tiny(),
                  Expanded(
                    flex: 6,
                    child: ScoreButtons(
                      gameInit: gameInit,
                      finishedInit: 2,
                      crossAxisCount: isRienk && lives > 1 ? lives - 1 : 1,
                      childAspectRatio: (isRienk && lives > 1)
                          ? 6 / (lives - 1)
                          : 1,
                      maxHits: isRienk && lives > 1 ? lives.toString() : 'HIT',
                      isLoading: isLoading,
                      itemCount: (isRienk && lives > 1) ? (lives - 1) : 0,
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

  /// Reset the scoring state for another run with the same lives and mode
  /// (classic/Rienk). Drops the "Incomplete" tag an early finish added - the
  /// next round earns its own - and refreshes the avg/PB cards with the round
  /// just saved.
  @override
  void restartRound() {
    setState(() {
      hitsPerDst = List<int>.filled(12, 0);
      puttsPerDst = List<int>.filled(12, 0);
      missesPerDst = List<int>.filled(12, 0);
      hitsPerRound = [];
      puttsPerRound = [];
      scoresInfo = [];
      gameInit = 1;
      lives = initLives;
      windowStart = 0;
      score = 0;
      putts = 0;
      hits = 0;
      roundDst = 0;
      percent = 0.0;
      isFinished = false;
      finishedEarly = false;
      chosenTags.remove('Incomplete');
    });
    loadDataFuture = _loadData();
    _scheduleDistanceScroll();
  }

  @override
  Future<bool> saveRound() => finishRound(
    changeLoadingState: () {
      setState(() => isLoading = !isLoading);
    },
    uid: uid,
    game: 'survival',
    dst: initLives.toString() + (isRienk ? 'r' : 's'),
    hits: hits,
    putts: putts,
    score: _survivalScore,
    hitsPerDst: hitsPerDst,
    puttsPerDst: puttsPerDst,
    hitsPerSequence: hitsPerRound,
    puttsPerSequence: puttsPerRound,
    percentHits: percent,
    chosenTags: chosenTags,
    context: context,
  );

  int get _survivalScore => roundDst + lives;

  String get _shareTitle => isRienk ? 'Rienk Survival' : 'Classic Survival';

  Widget _summaryContent(BuildContext context) {
    return SessionSummaryView(
      summary: const RoundSummaryService().build(
        stats: sessionStats,
        statsKey: _statsKey,
        // How far up the ladder you got is the score; the distances you
        // passed through on the way are the route, not a breakdown of it.
        boxes: const [],
        stripTitle: '',
        roundPutts: putts,
        levelKeyPrefix: 'survival',
        // An absorbing walk over (distance, lives): a miss costs a life and
        // holds you, a hit moves you up. The rates come from every game the
        // player has played, since survival's own per-distance record is
        // censored by its stopping rule.
        model: ScoreModel.survivalLadder,
        survivalLives: initLives,
        survivalRienk: isRienk,
        date: sessionDate,
      ),
      score: _survivalScore,
      gameKey: _game.key,
      highlight: _highlight(),
      // The band is computed over ladder rungs; players read distances.
      formatScore: _distanceForScore,
    );
  }

  String get _statsKey => 'survival$initLives${isRienk ? 'r' : 's'}';

  /// The "best true thing" for this session - shared by the share card and
  /// the summary's compare row so both agree on the same achievement.
  String _highlight() => SessionHighlightService().describe(
    stats: sessionStats,
    game: 'survival',
    gameName: _shareTitle,
    statsKey: _statsKey,
    value: _survivalScore,
    flawless:
        isFinished &&
        !finishedEarly &&
        putts > 0 &&
        hits == putts &&
        dst.isNotEmpty &&
        roundDst == dst.length - 1,
    date: sessionDate,
  );

  @override
  ShareCardData buildShareData() {
    final distance = _scoreDistance;
    final distanceMatch = RegExp(r'^(\d+)(m|ft)(.*)$').firstMatch(distance);
    final score = distanceMatch?.group(1) ?? distance;
    final unit = distanceMatch == null
        ? null
        : '${distanceMatch.group(2)}${distanceMatch.group(3)}';

    return ShareCardData(
      gameKey: _game.key,
      title: _shareTitle,
      score: score,
      scoreUnit: unit,
      // "10m" is one value, not a number with a footnote.
      scoreUnitStyle: ShareScoreUnitStyle.attached,
      scoreSubtitle: 'I made it to:',
      stat: ShareStat('MADE', '${percent.round()}%'),
      secondaryStat: ShareStat(
        isRienk ? 'DISCS' : 'LIVES',
        '$initLives',
        icon: isRienk ? Icons.circle : Icons.favorite,
        iconColor: isRienk
            ? context.appColors.warning
            : context.appColors.error,
      ),
      flag: nationalityFlag,
      date: sessionDate,
      highlight: _highlight(),
    );
  }

  String get _scoreDistance => _distanceForScore(_survivalScore);

  /// The distance a score of [score] represents. Scores run past the end of
  /// the ladder - clearing the last rung with lives left keeps counting - so
  /// anything beyond it reads as the top distance plus the remainder.
  String _distanceForScore(int score) {
    if (dst.isEmpty) return '$score';
    if (score < 0) return dst.first ?? '$score';
    if (score < dst.length) return dst[score] ?? '$score';
    return '${dst.last} + ${score - dst.length + 1}';
  }
}

/// Displays either heart icons or disc icons based on mode and remaining lives.
class SurvivalLives extends StatelessWidget {
  final int totalLives;
  final int lifeIndex;
  final bool isRienk;

  const SurvivalLives({
    super.key,
    required this.totalLives,
    required this.lifeIndex,
    required this.isRienk,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      alignment: Alignment.center,
      width: 60,
      child: AnimatedCrossFade(
        firstCurve: Curves.bounceOut,
        duration: const Duration(seconds: 2),
        firstChild: isRienk
            ? Icon(Icons.circle, size: 40, color: context.appColors.warning)
            : Icon(Icons.favorite, size: 40, color: context.appColors.error),
        secondChild: isRienk
            ? Icon(
                Icons.circle_outlined,
                size: 40,
                color: context.appColors.textPrimary.withValues(alpha: 0.2),
              )
            : Icon(
                Icons.favorite_border,
                size: 40,
                color: context.appColors.textPrimary.withValues(alpha: 0.2),
              ),
        crossFadeState: totalLives > lifeIndex
            ? CrossFadeState.showFirst
            : CrossFadeState.showSecond,
      ),
    );
  }
}

class SurvivalScore {
  final int? roundDst, hits, putts, lives, livesLost, windowStart;

  SurvivalScore({
    this.roundDst,
    this.hits,
    this.putts,
    this.lives,
    this.livesLost,
    this.windowStart,
  });
}
