import 'dart:async';

import 'package:dgputt/components/games/exit_dialog.dart';
import 'package:dgputt/components/games/game_appbar.dart';
import 'package:dgputt/components/games/game_summary_panel.dart';
import 'package:dgputt/components/games/gamedata.dart';
import 'package:dgputt/components/games/putt_from.dart';
import 'package:dgputt/components/games/score_buttons.dart';
import 'package:dgputt/components/games/share/share_card_data.dart';
import 'package:dgputt/components/games/summary/session_summary_view.dart';
import 'package:dgputt/components/games/summary/summary_guide.dart';
import 'package:dgputt/components/success_snackbar.dart';
import 'package:dgputt/providers/setting_provider.dart';
import 'package:dgputt/screens/home/home.dart';
import 'package:dgputt/screens/putt/games/game_session_mixin.dart';
import 'package:dgputt/services/data/finish_round.dart';
import 'package:dgputt/services/data/round_summary_service.dart';
import 'package:dgputt/services/data/session_highlight_service.dart';
import 'package:dgputt/providers/watch_connectivity_provider.dart';
import 'package:dgputt/theme/size_config.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:dgputt/models/game_identity.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';

class Froysa extends StatefulWidget {
  const Froysa({super.key});

  @override
  State<Froysa> createState() => _FroysaState();
}

class _FroysaState extends State<Froysa>
    with GameSessionMixin<Froysa>, GameRoundActions<Froysa> {
  /// This game, as every surface it appears on refers to it.
  static const GameIdentity _game = GameIdentity.froysa;

  int gameInit = 0;
  int score = 0;
  double percent = 0.0;
  int hits = 0;
  int putts = 0;

  List<int> hitsPerDst = [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0];
  List<int> puttsPerDst = [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0];
  List<String?> dst = [];
  String? nextDst;
  List<String> chosenTags = [];

  List<int> patternIndices = [0, 1, 3, 4]; // Pattern to repeat
  List<String?> repeatedDst = [];

  List<int> hitsPerRound = List.generate(20, (index) => 0);
  List<int> puttsPerRound = List.generate(20, (index) => 0);

  bool isLoading = false;
  bool classicView = false;

  StreamSubscription<Map<String, dynamic>>? _watchScoreSub;
  StreamSubscription<Map<String, dynamic>>? _watchCompleteSub;
  WatchConnectivityProvider? _watchService;
  final Object _watchConfigOwner = Object();

  @override
  void initState() {
    super.initState();
    loadSessionStats();
  }

  changeView() {
    setState(() {
      classicView = !classicView;
    });
  }

  @override
  void didChangeDependencies() {
    SettingsProvider settings = Provider.of<SettingsProvider>(context);
    dst = settings.dst;
    initializeRepeatedDst();
    _sendWatchConfig();
    super.didChangeDependencies();
  }

  void _sendWatchConfig() {
    final watchService = context.read<WatchConnectivityProvider>();
    _watchService = watchService;
    watchService.sendGameConfig({
      'game': 'froysa',
      'rounds': 20,
      'puttsPerRound': 5,
      'maxHits': 5,
      'distances': dst,
    }, owner: _watchConfigOwner);
    _watchScoreSub ??= watchService.scoreStream.listen(_onWatchScore);
    _watchCompleteSub ??= watchService.roundCompleteStream.listen(
      _onWatchComplete,
    );
  }

  void _onWatchScore(Map<String, dynamic> data) {
    if (!mounted) return;
    setState(() {
      gameInit = data['gameInit'] as int? ?? gameInit;
      score = data['score'] as int? ?? score;
      putts = data['putts'] as int? ?? putts;
      percent = (data['percent'] as num?)?.toDouble() ?? percent;
      if (data['hitsPerSequence'] != null) {
        hitsPerRound = List<int>.from(data['hitsPerSequence']);
      }
      if (data['puttsPerSequence'] != null) {
        puttsPerRound = List<int>.from(data['puttsPerSequence']);
      }
      if (data['hitsPerDst'] != null) {
        hitsPerDst = List<int>.from(data['hitsPerDst']);
      }
      if (data['puttsPerDst'] != null) {
        puttsPerDst = List<int>.from(data['puttsPerDst']);
      }
      hits = gameInit > 0 ? hitsPerRound[gameInit - 1] : 0;
    });
  }

  void _onWatchComplete(Map<String, dynamic> data) {
    if (!mounted) return;
    if (data['game'] != 'froysa') return;
    showSuccessSnackbar('Success', 'Score saved from Watch', context);
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (_) => const Home(btmNavBarIndex: 2)),
      (route) => false,
    );
  }

  @override
  void dispose() {
    _watchScoreSub?.cancel();
    _watchCompleteSub?.cancel();
    _watchService?.clearGameConfig(owner: _watchConfigOwner);
    super.dispose();
  }

  void initializeRepeatedDst() {
    repeatedDst = List.generate(5 * patternIndices.length, (index) {
      return dst[patternIndices[index % patternIndices.length]];
    });
  }

  void setScore(int btnValue) {
    setState(() {
      hits = btnValue;
      score = score + hits;
      putts = putts + 5;
      percent = score / putts * 100;
      int dstIndex;
      if (gameInit % 4 == 2) {
        dstIndex = 3;
      } else if (gameInit % 4 == 3) {
        dstIndex = 4;
      } else {
        dstIndex = gameInit % 4;
      }

      hitsPerDst[dstIndex] = hitsPerDst[dstIndex] + hits;
      puttsPerDst[dstIndex] = puttsPerDst[dstIndex] + 5;

      hitsPerRound[gameInit] = hits;
      puttsPerRound[gameInit] = 5;
      gameInit++;
    });
  }

  void goBack() {
    setState(() {
      if (gameInit == 0) {
        return;
      }
      if (gameInit > 1) {
        score = score - hitsPerRound[gameInit - 1];
        putts = putts - 5;
        percent = score / putts * 100;

        int dstIndex;
        if ((gameInit - 1) % 4 == 2) {
          dstIndex = 3;
        } else if ((gameInit - 1) % 4 == 3) {
          dstIndex = 4;
        } else {
          dstIndex = (gameInit - 1) % 4;
        }

        puttsPerDst[dstIndex] = puttsPerDst[dstIndex] - 5;
        hitsPerDst[dstIndex] =
            hitsPerDst[dstIndex] - hitsPerRound[gameInit - 1];

        hitsPerRound[gameInit - 1] = 0;
        puttsPerRound[gameInit - 1] = 0;
      } else {
        score = 0;
        percent = 0;
        hits = 0;
        putts = 0;
        percent = 0.0;
        hitsPerDst[0] = 0;
        puttsPerDst[0] = 0;
        hitsPerRound[0] = 0;
        puttsPerRound[0] = 0;
      }
      gameInit--;
    });
  }

  void _updateTags(List<String>? tags) {
    setState(() {
      chosenTags = tags!;
    });
  }

  int hitsPerSet(int set) {
    int startIndex = (set - 1) * 4;
    int sum = 0;
    for (int i = startIndex; i < startIndex + 4; i++) {
      sum += hitsPerRound[i];
    }
    return sum;
  }

  double percentPerSet(int set) {
    int totalHits = hitsPerSet(set);
    int startIndex = (set - 1) * 4;
    int totalPutts = 0;
    for (int i = startIndex; i < startIndex + 4; i++) {
      totalPutts += puttsPerRound[i];
    }

    if (totalPutts == 0) return 0; // Prevent division by zero

    return (totalHits / totalPutts) * 100;
  }

  canPop(canItPop) {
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

  /// Reset the scoring state for another run. Frøysa's distance pattern is
  /// fixed, so the next round starts from the same first station.
  @override
  void restartRound() {
    setState(() {
      hitsPerDst = List<int>.filled(12, 0);
      puttsPerDst = List<int>.filled(12, 0);
      hitsPerRound = List<int>.filled(20, 0);
      puttsPerRound = List<int>.filled(20, 0);
      gameInit = 0;
      score = 0;
      percent = 0.0;
      hits = 0;
      putts = 0;
    });
    _sendWatchConfig();
  }

  @override
  Future<bool> saveRound() => finishRound(
    changeLoadingState: () {
      setState(() {
        isLoading = !isLoading;
      });
    },
    uid: FirebaseAuth.instance.currentUser!.uid,
    game: 'froysa',
    dst: '',
    putts: 100,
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
        statsKey: 'froysa',
        // Frøysa cycles four fixed stations, so it breaks down by distance
        // like stormputt does.
        boxes: RoundBoxes.byLadder(
          hitsPerDst: hitsPerDst,
          puttsPerDst: puttsPerDst,
          labels: dst,
          firstLadderIndex: 0,
        ),
        stripTitle: 'By distance',
        roundPutts: 100,
        levelKeyPrefix: 'froysa',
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
    statsKey: 'froysa',
    value: score,
    flawless: score == 100,
    date: sessionDate,
  );

  @override
  ShareCardData buildShareData() {
    return ShareCardData(
      gameKey: _game.key,
      title: _game.name,
      score: '$score',
      scoreUnit: '/ 100',
      stat: ShareStat('MADE', '${percent.round()}%'),
      flag: nationalityFlag,
      date: sessionDate,
      highlight: _highlight(),
    );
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
          gameIndex: 4,
          color: context.gameColors.froysa,
          title: 'frøysa',
          updateTags: _updateTags,
          summaryGuide: gameInit == 20 ? SummaryGuideKind.range : null,
        ),
        body: gameInit == 20
            ? GameSummaryPanel(
                isLoading: isLoading,
                onSave: saveAndFinish,
                onSaveAndShare: saveAndShare,
                onSaveAndPlayAgain: saveAndPlayAgain,
                onGoBack: goBack,
                header: SessionSummaryHero(
                  value: score,
                  outOf: 100,
                  hits: score,
                  putts: 100,
                  gameKey: _game.key,
                ),
                summaryContent: _summaryContent(context),
              )
            : Column(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  PuttFrom(
                    dstList: repeatedDst,
                    gameInit: gameInit,
                    finishedInit: 20,
                    onlyOneDst: false,
                    putts: '5 putts',
                    isJyly: false,
                  ),
                  Flexible(
                    flex: 5,
                    child: GameData(
                      game: 'froysa',
                      gameInit: gameInit,
                      percent: percent,
                      score: score,
                      puttsPerSequence: 5,
                      totalPutts: 100,
                      putts: 0,
                    ),
                  ),
                  Flexible(
                    flex: 2,
                    child: GridView.builder(
                      physics: const NeverScrollableScrollPhysics(),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 5,
                        vertical: 0,
                      ),
                      shrinkWrap: true,
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 5,
                            childAspectRatio: 1 / 2,
                            crossAxisSpacing: 1,
                          ),
                      itemCount: 5,
                      itemBuilder: (BuildContext ctx, int index) {
                        return Column(
                          children: [
                            AppText.bodySmall(
                              'Set ${index + 1}',
                              fontWeight: FontWeight.w600,
                            ),
                            AnimatedContainer(
                              duration: const Duration(seconds: 1),
                              width: 65,
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(100),
                                color:
                                    index == 0 && gameInit < 4 ||
                                        index == 1 &&
                                            gameInit > 3 &&
                                            gameInit < 8 ||
                                        index == 2 &&
                                            gameInit > 7 &&
                                            gameInit < 12 ||
                                        index == 3 &&
                                            gameInit > 11 &&
                                            gameInit < 16 ||
                                        index == 4 &&
                                            gameInit > 15 &&
                                            gameInit < 20
                                    ? context.appColors.primary
                                    : index == 0 && gameInit > 3 ||
                                          index == 1 && gameInit > 6 ||
                                          index == 2 && gameInit > 9 ||
                                          index == 3 && gameInit > 12 ||
                                          index == 4 && gameInit > 15
                                    ? context.appColors.successMutedStrong
                                    : context.appColors.errorMuted,
                              ),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  AppText.bodySmall(
                                    '${hitsPerSet(index + 1)} / 20',
                                    fontWeight: FontWeight.bold,
                                    color: index == gameInit ~/ 4
                                        ? context.appColors.onPrimary
                                        : context.appColors.textPrimary,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        );
                      },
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
                                (100 - (gameInit * 5)).toString(),
                              ),
                              secondChild: AppText.heading2(
                                (100 - (gameInit * 5)).toString(),
                              ),
                            ),
                            AppText.label('putts left'.toUpperCase()),
                          ],
                        ),
                      ],
                    ),
                  ),
                  Flexible(
                    flex: 4,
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
                        gridDelegate:
                            const SliverGridDelegateWithFixedCrossAxisCount(
                              crossAxisCount:
                                  4, // Adjusted to 4 since only 4 distances are used
                              childAspectRatio: 1 / 2,
                              crossAxisSpacing: 5,
                            ),
                        itemCount: 4, // Adjusted to 4
                        itemBuilder: (BuildContext ctx, int index) {
                          // Map the index to the correct dst index
                          List<int> dstMapping = [0, 1, 3, 4];
                          int dstIndex = dstMapping[index];

                          return Column(
                            children: [
                              AppText.bodySmall(
                                dst[dstIndex]!,
                                fontWeight: FontWeight.bold,
                              ),
                              AnimatedContainer(
                                duration: const Duration(milliseconds: 500),
                                alignment: Alignment.center,
                                height: 50,
                                decoration: BoxDecoration(
                                  color:
                                      (index == 0 &&
                                              [
                                                0,
                                                4,
                                                8,
                                                12,
                                                16,
                                              ].contains(gameInit)) ||
                                          (index == 1 &&
                                              [
                                                1,
                                                5,
                                                9,
                                                13,
                                                17,
                                              ].contains(gameInit)) ||
                                          (index == 2 &&
                                              [
                                                2,
                                                6,
                                                10,
                                                14,
                                                18,
                                              ].contains(gameInit)) ||
                                          (index == 3 &&
                                              [
                                                3,
                                                7,
                                                11,
                                                15,
                                                19,
                                              ].contains(gameInit))
                                      ? context.appColors.primary
                                      : (index == 0 && gameInit > 16) ||
                                            (index == 1 && gameInit > 17) ||
                                            (index == 2 && gameInit > 18) ||
                                            (index == 3 && gameInit > 19)
                                      ? context.appColors.successMuted
                                      : context.appColors.errorMuted,
                                  borderRadius: BorderRadius.circular(4),
                                  border: Border.all(
                                    width: 0.5,
                                    color: context.appColors.surface,
                                  ),
                                ),
                                child: FittedBox(
                                  child: AppText.body(
                                    '${hitsPerDst[dstIndex]} / ${puttsPerDst[dstIndex]}',
                                    fontWeight: FontWeight.bold,
                                    color: index == gameInit % 4
                                        ? context.appColors.onPrimary
                                        : context.appColors.textPrimary,
                                  ),
                                ),
                              ),
                              AppText.bodySmall(
                                '${((hitsPerDst[dstIndex] / (puttsPerDst[dstIndex] == 0 ? 1 : puttsPerDst[dstIndex])) * 100).toStringAsFixed(0)}%',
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
                        gridDelegate:
                            const SliverGridDelegateWithFixedCrossAxisCount(
                              crossAxisCount: 10,
                              childAspectRatio: 0.7,
                              crossAxisSpacing: 1,
                            ),
                        itemCount: 20, // 20 rounds
                        itemBuilder: (BuildContext ctx, int index) {
                          int dstIndex;
                          if (index % 4 == 2) {
                            dstIndex = 3;
                          } else if (index % 4 == 3) {
                            dstIndex = 4;
                          } else {
                            dstIndex = index % 4;
                          }
                          return Column(
                            children: [
                              AppText.bodySmall(
                                dst[dstIndex]!,
                                fontWeight: FontWeight.bold,
                              ),
                              AnimatedContainer(
                                duration: const Duration(milliseconds: 500),
                                alignment: Alignment.center,
                                height: 30,
                                decoration: BoxDecoration(
                                  color: index == gameInit
                                      ? context.appColors.primary
                                      : gameInit > index
                                      ? context.appColors.successMutedStrong
                                      : context.appColors.errorMuted,
                                  borderRadius: BorderRadius.circular(4),
                                  border: Border.all(
                                    width: 0.5,
                                    color: context.appColors.surface,
                                  ),
                                ),
                                child: AppText.body(
                                  gameInit <= index
                                      ? ''
                                      : hitsPerRound[index].toString(),
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          );
                        },
                      ),
                    ),
                  ),
                  Expanded(
                    flex: 10,
                    child: ScoreButtons(
                      gameInit: gameInit,
                      finishedInit: 20,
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
}
