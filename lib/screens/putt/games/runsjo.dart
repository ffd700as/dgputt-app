import 'package:dgputt/components/games/distance_chooser.dart';
import 'package:dgputt/components/games/exit_dialog.dart';
import 'package:dgputt/components/games/game_appbar.dart';
import 'package:dgputt/components/games/game_summary_panel.dart';
import 'package:dgputt/components/games/gamedata.dart';
import 'package:dgputt/components/games/putt_from.dart';
import 'package:dgputt/components/games/score_buttons.dart';
import 'package:dgputt/components/games/scoresheet.dart';
import 'package:dgputt/components/games/share/share_card_data.dart';
import 'package:dgputt/components/games/summary/session_summary_view.dart';
import 'package:dgputt/components/games/summary/summary_guide.dart';
import 'package:dgputt/components/info_header.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/providers/setting_provider.dart';
import 'package:dgputt/screens/home/home.dart';
import 'package:dgputt/screens/putt/games/game_session_mixin.dart';
import 'package:dgputt/services/data/finish_round.dart';
import 'package:dgputt/services/data/round_summary_service.dart';
import 'package:dgputt/services/data/session_highlight_service.dart';
import 'package:dgputt/theme/size_config.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:dgputt/models/game_identity.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/app_button.dart';

class Runsjo extends StatefulWidget {
  const Runsjo({super.key});

  @override
  State<Runsjo> createState() => _RunsjoState();
}

class _RunsjoState extends State<Runsjo>
    with GameSessionMixin<Runsjo>, GameRoundActions<Runsjo> {
  /// This game, as every surface it appears on refers to it.
  static const GameIdentity _game = GameIdentity.runsjo;

  String chosenDst = '';
  int gameInit = 0;
  int putts = 0;
  int score = 0;
  double percent = 0.0;
  int? dstIndex;
  bool isDstChosen = false;
  List<int> hitsPerDst = [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0];
  List<int> puttsPerDst = [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0];
  List<int> hitsPerRound = [];
  List<int> puttsPerRound = [];

  List<String> startingDst = [];
  List<String?> dst = [];
  List<String?> gameDst = [];
  List<String> chosenTags = [];
  List allDst = [];

  final List<RunsjoScore> _roundData = [];
  List<RunsjoScore> get roundData {
    return [..._roundData];
  }

  List<RunsjoScore> scoresInfo = [];

  bool? goingUp = true;
  bool finished = false;
  bool shortMode = false;
  bool finishedEarly = false;
  int roundDst = 0;

  bool isLoading = false;

  ScrollController scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    loadSessionStats();
  }

  @override
  void didChangeDependencies() {
    SettingsProvider settings = Provider.of<SettingsProvider>(
      context,
      listen: false,
    );
    startingDst = settings.dstNormal;
    dst = settings.dst;
    super.didChangeDependencies();
  }

  void chooseDst1(int index) {
    setState(() {
      dstIndex = index;
      gameDst = List.generate(3, (index) => dst[index + dstIndex!]);
      shortMode = true;
      isDstChosen = true;
      gameInit = 1;
    });
    didChangeDependencies();
  }

  void chooseDst2(int index) {
    setState(() {
      dstIndex = index + 1;
      gameDst = List.generate(6, (index) => dst[index + dstIndex!]);
      shortMode = false;
      isDstChosen = true;
      gameInit = 1;
    });
    didChangeDependencies();
  }

  dynamic setScore(int btnValue) {
    setState(() {
      if (putts == 98) {
        gameInit = 2;
        finished = true;
      }
      hitsPerRound.add(btnValue);
      puttsPerRound.add(2);
      score = score + btnValue;
      putts = putts + 2;
      hitsPerDst[dstIndex! + roundDst] =
          hitsPerDst[dstIndex! + roundDst] + btnValue;
      puttsPerDst[dstIndex! + roundDst] = puttsPerDst[dstIndex! + roundDst] + 2;
      percent = score / putts * 100;

      var roundData = RunsjoScore(
        hits: btnValue,
        roundDst: roundDst,
        goingUp: goingUp,
      );
      scoresInfo.add(roundData);

      if (shortMode) {
        if (btnValue == 0) {
          if (goingUp! && roundDst != 0) {
            roundDst--;
          } else if (!goingUp! && roundDst < 2) {
            roundDst++;
          }
        } else if (btnValue == 1) {
          roundDst = roundDst;
        } else if (btnValue == 2) {
          if (goingUp! && roundDst < 2) {
            roundDst++;
          } else if (!goingUp! && roundDst != 0) {
            roundDst--;
          } else if (goingUp! && roundDst == 2) {
            goingUp = false;
            roundDst--;
          } else if (!goingUp! && roundDst == 0) {
            finished = true;
            gameInit = 2;
          }
        }
      } else if (!shortMode) {
        if (btnValue == 0) {
          if (goingUp! && roundDst != 0) {
            roundDst--;
          } else if (!goingUp! && roundDst < 5) {
            roundDst++;
          }
        } else if (btnValue == 1) {
          roundDst = roundDst;
        } else if (btnValue == 2) {
          if (goingUp! && roundDst < 5) {
            roundDst++;
          } else if (!goingUp! && roundDst != 0) {
            roundDst--;
          } else if (goingUp! && roundDst == 5) {
            goingUp = false;
            roundDst--;
          } else if (!goingUp! && roundDst == 0) {
            finished = true;
            gameInit = 2;
          }
        }
      }

      if (scoresInfo.length > 10) {
        scrollController.animateTo(
          scrollController.position.maxScrollExtent + 30,
          duration: const Duration(milliseconds: 500),
          curve: Curves.easeOut,
        );
      }
    });
  }

  dynamic goBack() {
    setState(() {
      if (putts == 0) {
        return;
      }
      if (finishedEarly) {
        unFinishEarly();
        return;
      }
      puttsPerRound.removeLast();
      hitsPerRound.removeLast();
      finished = false;
      gameInit = 1;
      score = score - scoresInfo.last.hits!;
      putts = putts - 2;
      roundDst = scoresInfo.last.roundDst!;
      goingUp = scoresInfo.last.goingUp;
      percent = putts == 0 ? 0.0 : score / putts * 100;

      hitsPerDst[dstIndex! + scoresInfo.last.roundDst!] =
          hitsPerDst[dstIndex! + scoresInfo.last.roundDst!] -
          scoresInfo.last.hits!;
      puttsPerDst[dstIndex! + scoresInfo.last.roundDst!] =
          puttsPerDst[dstIndex! + scoresInfo.last.roundDst!] - 2;

      scoresInfo.removeLast();
    });
  }

  dynamic finishEarly() {
    setState(() {
      finishedEarly = true;
      gameInit = 2;
      finished = true;
      chosenTags.add('Incomplete');
    });
  }

  dynamic unFinishEarly() {
    setState(() {
      finishedEarly = false;
      gameInit = 1;
      finished = false;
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
  Widget build(BuildContext context) {
    SizeConfig().init(context);
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        canPop(didPop);
      },
      child: Scaffold(
        appBar: GameAppBar(
          putts: putts,
          gameInit: gameInit,
          gameIndex: 6,
          color: context.gameColors.runsjo,
          title: 'runsjø',
          updateTags: _updateTags,
          summaryGuide: finished ? SummaryGuideKind.range : null,
        ),
        body: !isDstChosen
            ? Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  AppText.heading2('Choose distance'),
                  const VerticalGap.small(),
                  DistanceChooser(
                    dst: dst,
                    fullDst: dst,
                    range: true,
                    maxDstHelper: 2,
                    crossAxisCount: 3,
                    itemCount: 3,
                    press: chooseDst1,
                  ),
                  const VerticalGap.small(),
                  DistanceChooser(
                    dst: startingDst,
                    fullDst: dst,
                    range: true,
                    maxDstHelper: 6,
                    crossAxisCount: 3,
                    itemCount: 6,
                    press: chooseDst2,
                  ),
                ],
              )
            : finished
            ? GameSummaryPanel(
                isLoading: isLoading,
                onSave: saveAndFinish,
                onSaveAndShare: saveAndShare,
                onSaveAndPlayAgain: saveAndPlayAgain,
                onGoBack: goBack,
                header: SessionSummaryHero(
                  value: putts,
                  hits: score,
                  putts: putts,
                  valueCaption: 'putts on the ladder',
                  gameKey: _game.key,
                ),
                summaryContent: _summaryContent(context),
              )
            : Column(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  PuttFrom(
                    dst: gameDst[roundDst],
                    finishedInit: score == 100 ? gameInit : 2,
                    gameInit: gameInit,
                    onlyOneDst: true,
                    putts: '2 putts',
                    isJyly: false,
                  ),
                  Flexible(
                    flex: 10,
                    child: GameData(
                      game: shortMode
                          ? 'runsjo$dstIndex'
                          : 'runsjo${dstIndex! + 2}',
                      gameInit: gameInit,
                      runsjo: true,
                      shortMode: shortMode,
                      goingUp: goingUp!,
                      finished: finished,
                      roundDst: roundDst,
                      percent: percent,
                      score: score,
                      hits: true,
                      puttsPerSequence: 2,
                      totalPutts: 100,
                      putts: putts,
                    ),
                  ),
                  Flexible(
                    flex: 2,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        AppText.heading2('putts: '.toUpperCase()),
                        TweenAnimationBuilder(
                          tween: Tween<double>(
                            begin: 0,
                            end: double.parse(putts.toString()),
                          ),
                          duration: const Duration(milliseconds: 400),
                          builder:
                              (
                                BuildContext context,
                                double value,
                                Widget? child,
                              ) {
                                return AppText.heading2(
                                  value.toInt().toString(),
                                );
                              },
                        ),
                      ],
                    ),
                  ),
                  Flexible(
                    flex: 2,
                    child: AnimatedCrossFade(
                      duration: const Duration(milliseconds: 1000),
                      reverseDuration: const Duration(milliseconds: 1000),
                      firstCurve: Curves.decelerate,
                      secondCurve: Curves.decelerate,
                      crossFadeState: goingUp! || finished
                          ? CrossFadeState.showFirst
                          : CrossFadeState.showSecond,
                      firstChild: AppText.body(
                        finished
                            ? 'finished'.toUpperCase()
                            : 'going up'.toUpperCase(),
                        fontWeight: FontWeight.bold,
                      ),
                      secondChild: AppText.body(
                        'going down'.toUpperCase(),
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  Flexible(
                    flex: 6,
                    child: GridView.builder(
                      physics: const NeverScrollableScrollPhysics(),
                      shrinkWrap: true,
                      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: gameDst.length,
                        childAspectRatio: 1 / 2,
                      ),
                      itemCount: gameDst.length,
                      itemBuilder: (BuildContext ctx, index) {
                        double percent = puttsPerDst[index + dstIndex!] == 0
                            ? 0.0
                            : (hitsPerDst[index + dstIndex!] /
                                  puttsPerDst[index + dstIndex!] *
                                  100);
                        return Column(
                          children: [
                            AppText.bodySmall(
                              gameDst[index]!,
                              fontWeight: FontWeight.bold,
                            ),
                            AnimatedContainer(
                              duration: const Duration(milliseconds: 500),
                              height: 50,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: roundDst == index && !finished
                                    ? context.appColors.primary
                                    : finished
                                    ? context.appColors.successMuted
                                    : context.appColors.errorMuted,
                                borderRadius: BorderRadius.circular(4),
                                border: Border.all(
                                  width: 0.5,
                                  color: context.appColors.surface,
                                ),
                              ),
                              child: FittedBox(
                                child: Column(
                                  children: [
                                    AppText.body(
                                      '${hitsPerDst[index + dstIndex!]} / ${puttsPerDst[index + dstIndex!]}',
                                      fontWeight: FontWeight.bold,
                                      color: roundDst == index && !finished
                                          ? context.appColors.onPrimary
                                          : context.appColors.textPrimary,
                                    ),
                                    AppText.label(
                                      '${percent.toStringAsFixed(0)}%',
                                      color: roundDst == index && !finished
                                          ? context.appColors.onPrimary
                                          : context.appColors.textPrimary,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        );
                      },
                    ),
                  ),
                  Flexible(
                    flex: 4,
                    child: ListView.builder(
                      scrollDirection: Axis.horizontal,
                      controller: scrollController,
                      itemCount: scoresInfo.length,
                      itemBuilder: ((context, index) {
                        return Column(
                          children: [
                            AppText.label((index + 1).toString()),
                            ScoresheetCell(
                              color: context.appColors.successMutedStrong,
                              height: 30,
                              width: 30,
                              score: scoresInfo[index].hits.toString(),
                            ),
                          ],
                        );
                      }),
                    ),
                  ),
                  Flexible(
                    flex: 4,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        AppButton.ghost(
                          label: 'Finish Early',
                          onPressed: (finished || putts == 0) == true
                              ? null
                              : (finishEarly) as void Function()?,
                          icon: Icons.flag,
                          isLoading: false,
                        ),
                        const InfoHeader(
                          text: '',
                          dialogContent:
                              'Finish the round early if you are unable to complete it.\n'
                              'Runsjo is either finished by completing 2 putts from the shortest distance while going down, or by reaching 100 putts.\n'
                              'A round that is finished early will be saved and tagged with "Incomplete."\n'
                              'The score from an incomplete round cannot count as a personal best.',
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    flex: 18,
                    child: ScoreButtons(
                      gameInit: gameInit,
                      finishedInit: 2,
                      crossAxisCount: 1,
                      childAspectRatio: 6,
                      maxHits: '2',
                      isLoading: isLoading,
                      itemCount: 1,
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

  /// Reset the scoring state for another ladder from the same starting
  /// distance and mode (short/long). Drops the "Incomplete" tag an early finish
  /// added - the next round earns its own.
  @override
  void restartRound() {
    setState(() {
      hitsPerDst = List<int>.filled(12, 0);
      puttsPerDst = List<int>.filled(12, 0);
      hitsPerRound = [];
      puttsPerRound = [];
      scoresInfo = [];
      gameInit = 1;
      putts = 0;
      score = 0;
      percent = 0.0;
      roundDst = 0;
      goingUp = true;
      finished = false;
      finishedEarly = false;
      chosenTags.remove('Incomplete');
    });
  }

  @override
  Future<bool> saveRound() => finishRound(
    changeLoadingState: () {
      setState(() => isLoading = !isLoading);
    },
    uid: FirebaseAuth.instance.currentUser!.uid,
    game: 'runsjo',
    dst: shortMode ? dstIndex.toString() : (dstIndex! + 2).toString(),
    putts: putts,
    hits: score,
    score: score,
    hitsPerDst: hitsPerDst,
    puttsPerDst: puttsPerDst,
    hitsPerSequence: hitsPerRound,
    puttsPerSequence: puttsPerRound,
    percentHits: percent,
    chosenTags: chosenTags,
    context: context,
  );

  Widget _summaryContent(BuildContext context) {
    return SessionSummaryView(
      summary: const RoundSummaryService().build(
        stats: sessionStats,
        statsKey: _statsKey,
        boxes: RoundBoxes.byLadder(
          hitsPerDst: hitsPerDst,
          puttsPerDst: puttsPerDst,
          labels: dst,
          firstLadderIndex: 0,
        ),
        stripTitle: 'By distance',
        roundPutts: putts,
        levelKeyPrefix: 'runsjo',
        // Scored by how long the ladder took, so the band is a first-passage
        // walk rather than a count of made putts, with the 100-putt cap as a
        // real outcome: a round that runs out scores 100 and still counts.
        model: ScoreModel.ladderLength,
        ladderLevel: _ladderLevel,
        date: sessionDate,
      ),
      score: putts,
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
    statsKey: _statsKey,
    value: putts,
    flawless: finished && !finishedEarly && putts > 0 && score == putts,
    date: sessionDate,
  );

  @override
  ShareCardData buildShareData() {
    return ShareCardData(
      gameKey: _game.key,
      title: _game.name,
      score: '$putts',
      scoreSubtitle: 'Ladder cleared in:',
      stat: ShareStat('MADE', '${percent.round()}%'),
      secondaryStat: ShareStat('RANGE', _shareRange),
      flag: nationalityFlag,
      date: sessionDate,
      highlight: _highlight(),
    );
  }

  String get _statsKey => 'runsjo$_ladderLevel';

  /// The ladder configuration played: 0–2 are the three-rung short ladders,
  /// 3+ the six-rung long ones. Drives both the stats key and which spread
  /// model applies.
  int get _ladderLevel => shortMode ? dstIndex! : dstIndex! + 2;

  String get _shareRange {
    final values = gameDst.whereType<String>().toList();
    if (values.isEmpty) return '';

    final first = values.first;
    final last = values.last;
    final unit = first.endsWith('ft') ? 'ft' : 'm';
    String stripUnit(String value) =>
        value.replaceFirst(RegExp(r'\s*(?:ft|m)\s*$'), '').trim();
    return '${stripUnit(first)}-${stripUnit(last)}$unit';
  }
}

class RunsjoScore {
  final int? roundDst;
  final int? hits;
  final bool? goingUp;

  RunsjoScore({this.roundDst, this.hits, this.goingUp});
}
