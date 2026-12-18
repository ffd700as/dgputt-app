import 'package:dgputt/components/games/distance_chooser.dart';
import 'package:dgputt/components/games/exit_dialog.dart';
import 'package:dgputt/components/games/game_appbar.dart';
import 'package:dgputt/components/games/game_summary_panel.dart';
import 'package:dgputt/components/games/gamedata.dart';
import 'package:dgputt/components/games/putt_from.dart';
import 'package:dgputt/components/games/score_buttons.dart';
import 'package:dgputt/components/games/share/share_card_data.dart';
import 'package:dgputt/components/games/summary/session_summary_view.dart';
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
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/components/games/summary/summary_guide.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';

class Shuffle extends StatefulWidget {
  const Shuffle({super.key});

  @override
  State<Shuffle> createState() => _ShuffleState();
}

class _ShuffleState extends State<Shuffle>
    with GameSessionMixin<Shuffle>, GameRoundActions<Shuffle> {
  /// This game, as every surface it appears on refers to it.
  static const GameIdentity _game = GameIdentity.shuffle;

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
  List<int> amountOfPutts = [18, 36];
  int chosenPutts = 18;
  String? roundDst;

  bool finished = false;
  bool isLoading = false;
  bool classicView = false;

  @override
  void initState() {
    super.initState();
    loadSessionStats();
  }

  dynamic changeView() {
    setState(() {
      classicView = !classicView;
    });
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
      chosenDst = startingDst[index + 2];
      gameDst = List.generate(3, (index) => dst[index + dstIndex!]);
      if (chosenPutts == 18) {
        for (var i = 0; i < 6; i++) {
          allDst.addAll(gameDst);
        }
      } else {
        for (var i = 0; i < 12; i++) {
          allDst.addAll(gameDst);
        }
      }
    });
    allDst.shuffle();
    roundDst = allDst[gameInit];
    isDstChosen = true;
    didChangeDependencies();
  }

  void chooseDst2(int index) {
    setState(() {
      dstIndex = index;
      chosenDst = startingDst[index];
      gameDst = List.generate(6, (index) => dst[index + dstIndex! + 1]);
      if (chosenPutts == 18) {
        for (var i = 0; i < 3; i++) {
          allDst.addAll(gameDst);
        }
      } else {
        for (var i = 0; i < 6; i++) {
          allDst.addAll(gameDst);
        }
      }
    });
    allDst.shuffle();
    dstIndex = index + 3;
    roundDst = allDst[gameInit];
    isDstChosen = true;
    didChangeDependencies();
  }

  void choosePutts(int index) {
    setState(() {
      chosenPutts = amountOfPutts[index];
    });
  }

  dynamic setScore(int btnValue) {
    setState(() {
      hitsPerRound.add(btnValue);
      puttsPerRound.add(1);
      score = hitsPerRound.reduce((a, b) => a + b);
      putts = putts + 1;
      percent = score / putts * 100;
      int index = dst.indexOf(allDst[gameInit]);
      if (index < 0) {
        gameInit = allDst.length;
        finished = true;
        return;
      }
      hitsPerDst[index] = hitsPerDst[index] + btnValue;
      puttsPerDst[index] = puttsPerDst[index] + 1;
      gameInit = gameInit + 1;
      if (gameInit == allDst.length) {
        finished = true;
        return;
      } else {
        roundDst = allDst[gameInit];
      }
    });
  }

  dynamic goBack() {
    setState(() {
      if (gameInit <= 1) {
        putts = 0;
        if (hitsPerRound.isNotEmpty) {
          hitsPerRound.removeLast();
          puttsPerRound.removeLast();
        }
        hitsPerDst = [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0];
        puttsPerDst = [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0];
        score = 0;
        gameInit = 0;
        percent = 0;
        roundDst = allDst[gameInit];
      } else {
        if (gameInit == chosenPutts) {
          finished = false;
        }
        gameInit--;
        roundDst = allDst[gameInit];

        int index = dst.indexOf(roundDst);
        if (index < 0) {
          return;
        }
        hitsPerDst[index] = hitsPerDst[index] - hitsPerRound[gameInit];
        puttsPerDst[index] = puttsPerDst[index] - 1;
        score = score - hitsPerRound.last;
        putts--;
        percent = score / putts * 100;
        hitsPerRound.removeLast();
        puttsPerRound.removeLast();
      }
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
          gameInit: gameInit,
          gameIndex: 7,
          color: context.gameColors.shuffle,
          title: 'shuffle',
          updateTags: _updateTags,
          summaryGuide: finished ? SummaryGuideKind.range : null,
        ),
        body: !isDstChosen
            ? Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Column(
                    children: [
                      AppText.heading2('Choose number of putts'),
                      const VerticalGap.small(),
                      ToggleButtons(
                        isSelected: [
                          chosenPutts == amountOfPutts[0],
                          chosenPutts == amountOfPutts[1],
                        ],
                        onPressed: (int index) {
                          choosePutts(index);
                        },
                        children: [
                          Text(amountOfPutts[0].toString()),
                          Text(amountOfPutts[1].toString()),
                        ],
                      ),
                    ],
                  ),
                  const VerticalGap.large(),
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
                  value: score,
                  outOf: chosenPutts,
                  hits: score,
                  putts: chosenPutts,
                  gameKey: _game.key,
                ),
                summaryContent: _summaryContent(context),
              )
            : Column(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  PuttFrom(
                    gameInit: gameInit,
                    finishedInit: chosenPutts,
                    onlyOneDst: false,
                    dstList: allDst,
                    putts: '1 putt',
                    isJyly: false,
                  ),
                  Flexible(
                    flex: 3,
                    child: GameData(
                      game:
                          'shuffle'
                          '$dstIndex$chosenPutts',
                      gameInit: gameInit,
                      percent: percent,
                      score: score,
                      puttsPerSequence: 1,
                      totalPutts: chosenPutts,
                      putts: 0,
                    ),
                  ),
                  Flexible(
                    flex: 2,
                    child: Stack(
                      fit: StackFit.expand,
                      alignment: Alignment.center,
                      children: [
                        Positioned(
                          right: 0,
                          child: IconButton(
                            tooltip: classicView
                                ? 'Change view to see hits per distance'
                                : 'Change view to see hits per round',
                            onPressed: changeView,
                            icon: Icon(
                              Icons.swap_horiz,
                              size: 30,
                              color: context.appColors.secondary,
                            ),
                          ),
                        ),
                        Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            AnimatedCrossFade(
                              firstCurve: Curves.fastOutSlowIn,
                              crossFadeState: gameInit.isEven
                                  ? CrossFadeState.showSecond
                                  : CrossFadeState.showFirst,
                              duration: const Duration(milliseconds: 500),
                              firstChild: AppText.heading2(
                                (chosenPutts - (gameInit)).toString(),
                              ),
                              secondChild: AppText.heading2(
                                (chosenPutts - (gameInit)).toString(),
                              ),
                            ),
                            AppText.label('putts left'.toUpperCase()),
                          ],
                        ),
                      ],
                    ),
                  ),
                  Flexible(
                    flex: 5,
                    child: AnimatedCrossFade(
                      crossFadeState: classicView
                          ? CrossFadeState.showSecond
                          : CrossFadeState.showFirst,
                      duration: const Duration(milliseconds: 500),
                      firstCurve: Curves.easeInOutCubicEmphasized,
                      firstChild: GridView.builder(
                        physics: const NeverScrollableScrollPhysics(),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 5,
                          vertical: 0,
                        ),
                        shrinkWrap: true,
                        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: gameDst.length,
                          childAspectRatio: 0.3,
                          crossAxisSpacing: 5,
                        ),
                        itemCount: gameDst.length,
                        itemBuilder: (BuildContext ctx, index) {
                          return Column(
                            children: [
                              AppText.bodySmall(
                                gameDst[index]!,
                                fontWeight: FontWeight.bold,
                              ),
                              AnimatedContainer(
                                duration: const Duration(milliseconds: 500),
                                alignment: Alignment.center,
                                height: 50,
                                decoration: BoxDecoration(
                                  color: roundDst == gameDst[index] && !finished
                                      ? context.appColors.primary
                                      : finished ||
                                            ((chosenPutts == 18 &&
                                                    dstIndex! < 3) &&
                                                puttsPerDst[index +
                                                        dstIndex!] ==
                                                    6) ||
                                            ((chosenPutts == 18 &&
                                                    dstIndex! > 2) &&
                                                puttsPerDst[index +
                                                        dstIndex! -
                                                        2] ==
                                                    3) ||
                                            ((chosenPutts == 36 &&
                                                    dstIndex! < 3) &&
                                                puttsPerDst[index +
                                                        dstIndex!] ==
                                                    12) ||
                                            ((chosenPutts == 36 &&
                                                    dstIndex! > 2) &&
                                                puttsPerDst[index +
                                                        dstIndex! -
                                                        2] ==
                                                    6)
                                      ? context.appColors.successMuted
                                      : context.appColors.errorMuted,
                                  borderRadius: BorderRadius.circular(4),
                                  border: Border.all(
                                    width: 0.5,
                                    color: context.appColors.surface,
                                  ),
                                ),
                                child: AppText.body(
                                  '${hitsPerDst[gameDst.length == 3 ? index + dstIndex! : index + dstIndex! - 2]} / ${puttsPerDst[gameDst.length == 3 ? index + dstIndex! : index + dstIndex! - 2]}',
                                  fontWeight: FontWeight.bold,
                                  color: roundDst == gameDst[index] && !finished
                                      ? context.appColors.onPrimary
                                      : finished ||
                                            ((chosenPutts == 18 &&
                                                    dstIndex! < 3) &&
                                                puttsPerDst[index +
                                                        dstIndex!] ==
                                                    6) ||
                                            ((chosenPutts == 18 &&
                                                    dstIndex! > 2) &&
                                                puttsPerDst[index +
                                                        dstIndex! -
                                                        2] ==
                                                    3) ||
                                            ((chosenPutts == 36 &&
                                                    dstIndex! < 3) &&
                                                puttsPerDst[index +
                                                        dstIndex!] ==
                                                    12) ||
                                            ((chosenPutts == 36 &&
                                                    dstIndex! > 2) &&
                                                puttsPerDst[index +
                                                        dstIndex! -
                                                        2] ==
                                                    6)
                                      ? context.appColors.success
                                      : context.appColors.error,
                                ),
                              ),
                              AppText.bodySmall(
                                ((hitsPerDst[gameDst.length == 3
                                                    ? index + dstIndex!
                                                    : index + dstIndex! - 2] /
                                                puttsPerDst[gameDst.length == 3
                                                    ? index + dstIndex!
                                                    : index + dstIndex! - 2]) *
                                            100)
                                        .isNaN
                                    ? '-'
                                    : '${((hitsPerDst[gameDst.length == 3 ? index + dstIndex! : index + dstIndex! - 2] / puttsPerDst[gameDst.length == 3 ? index + dstIndex! : index + dstIndex! - 2]) * 100).toStringAsFixed(0)}%',
                              ),
                            ],
                          );
                        },
                      ),
                      secondChild: GridView.builder(
                        physics: const NeverScrollableScrollPhysics(),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 5,
                          vertical: 0,
                        ),
                        shrinkWrap: true,
                        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 9,
                          childAspectRatio: chosenPutts == 36 ? 0.8 : 0.5,
                          crossAxisSpacing: 1,
                          mainAxisSpacing: 0,
                        ),
                        itemCount: chosenPutts,
                        itemBuilder: (BuildContext ctx, index) {
                          final hasDst = index < allDst.length;
                          final hasHit = index < hitsPerRound.length;
                          return Column(
                            children: [
                              AppText.bodySmall(
                                hasDst ? allDst[index] : '-',
                                fontWeight: FontWeight.bold,
                              ),
                              AnimatedContainer(
                                duration: const Duration(milliseconds: 500),
                                alignment: Alignment.center,
                                height: 30,
                                decoration: BoxDecoration(
                                  color: index == gameInit
                                      ? context.appColors.primary
                                      : gameInit < index
                                      ? context.appColors.errorMuted
                                      : hasHit && hitsPerRound[index] == 0
                                      ? context.appColors.errorMuted
                                      : context.appColors.successMutedStrong,
                                  borderRadius: BorderRadius.circular(4),
                                  border: Border.all(
                                    width: 0.5,
                                    color: context.appColors.surface,
                                  ),
                                ),
                              ),
                            ],
                          );
                        },
                      ),
                    ),
                  ),
                  Expanded(
                    flex: 4,
                    child: ScoreButtons(
                      gameInit: gameInit,
                      finishedInit: chosenPutts,
                      crossAxisCount: 1,
                      childAspectRatio: 3,
                      maxHits: 'HIT',
                      isLoading: isLoading,
                      itemCount: 0,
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

  /// Reset the scoring state for another run over the same distances and putt
  /// count. The order is drawn again - a fresh shuffle is the point of the game.
  @override
  void restartRound() {
    setState(() {
      allDst.shuffle();
      hitsPerDst = List<int>.filled(12, 0);
      puttsPerDst = List<int>.filled(12, 0);
      hitsPerRound = [];
      puttsPerRound = [];
      gameInit = 0;
      putts = 0;
      score = 0;
      percent = 0.0;
      finished = false;
      roundDst = allDst.isEmpty ? null : allDst[0];
    });
  }

  @override
  Future<bool> saveRound() => finishRound(
    changeLoadingState: () {
      setState(() => isLoading = !isLoading);
    },
    uid: FirebaseAuth.instance.currentUser!.uid,
    game: 'Shuffle',
    dst: '$dstIndex$chosenPutts',
    hits: score,
    putts: chosenPutts,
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
        // The order is drawn at random but the tally per distance is fixed,
        // so the round still breaks down by distance.
        boxes: RoundBoxes.byLadder(
          hitsPerDst: hitsPerDst,
          puttsPerDst: puttsPerDst,
          labels: dst,
          firstLadderIndex: 0,
        ),
        stripTitle: 'By distance',
        roundPutts: chosenPutts,
        levelKeyPrefix: 'shuffle',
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
    statsKey: _statsKey,
    value: score,
    flawless: score == chosenPutts,
    date: sessionDate,
  );

  @override
  ShareCardData buildShareData() {
    return ShareCardData(
      gameKey: _game.key,
      title: _game.name,
      score: '$score',
      scoreUnit: '/ $chosenPutts',
      stat: ShareStat('MADE', '${percent.round()}%'),
      secondaryStat: ShareStat('RANGE', _shareRange),
      flag: nationalityFlag,
      date: sessionDate,
      highlight: _highlight(),
    );
  }

  String get _statsKey => 'shuffle$dstIndex$chosenPutts';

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
