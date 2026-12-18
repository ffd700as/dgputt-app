import 'dart:async';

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
import 'package:dgputt/components/success_snackbar.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/providers/setting_provider.dart';
import 'package:dgputt/screens/home/home.dart';
import 'package:dgputt/screens/putt/games/game_session_mixin.dart';
import 'package:dgputt/services/data/finish_round.dart';
import 'package:dgputt/services/data/round_summary_service.dart';
import 'package:dgputt/services/data/session_highlight_service.dart';
import 'package:dgputt/providers/watch_connectivity_provider.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:dgputt/models/game_identity.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/app_button.dart';

class Hundred extends StatefulWidget {
  const Hundred({super.key});

  @override
  State<Hundred> createState() => _HundredState();
}

class _HundredState extends State<Hundred>
    with GameSessionMixin<Hundred>, GameRoundActions<Hundred> {
  /// This game, as every surface it appears on refers to it.
  static const GameIdentity _game = GameIdentity.hundred;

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
  bool finishedEarly = false;

  StreamSubscription<Map<String, dynamic>>? _watchScoreSub;
  StreamSubscription<Map<String, dynamic>>? _watchCompleteSub;
  WatchConnectivityProvider? _watchService;
  final Object _watchConfigOwner = Object();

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
    _sendWatchConfig();
  }

  void _sendWatchConfig() {
    final watchService = context.read<WatchConnectivityProvider>();
    _watchService = watchService;
    watchService.sendGameConfig({
      'game': 'hundred',
      'maxHits': 5,
      'dstIndex': dstIndex,
      'dstLabel': chosenDst ?? '',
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
    });
    if (hitsPerRound.length > 9 && scrollController.hasClients) {
      scrollController.animateTo(
        scrollController.position.maxScrollExtent + 40,
        duration: const Duration(milliseconds: 500),
        curve: Curves.easeOut,
      );
    }
  }

  void _onWatchComplete(Map<String, dynamic> data) {
    if (!mounted) return;
    if (data['game'] != 'Hundred') return;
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

  @override
  void didChangeDependencies() {
    SettingsProvider settings = Provider.of<SettingsProvider>(
      context,
      listen: false,
    );
    dst = settings.dst;
    super.didChangeDependencies();
  }

  bool isDstChosen = false;

  void _updateTags(List<String>? tags) {
    setState(() {
      chosenTags = tags!;
    });
  }

  ScrollController scrollController = ScrollController();

  dynamic setScore(int btnValue) {
    setState(() {
      if (score > 95) {
        putts = putts + 1;
        puttsPerRound.add(1);
      } else {
        putts = putts + 5;
        puttsPerRound.add(5);
      }

      score = score + btnValue;
      hitsPerRound.add(btnValue);
      percent = (score / putts) * 100;
      hitsPerDst[dstIndex] = score;
      puttsPerDst[dstIndex] = putts;
      gameInit++;

      if (hitsPerRound.length > 9) {
        // Scroll to the end of the list
        scrollController.animateTo(
          scrollController.position.maxScrollExtent + 40,
          duration: const Duration(milliseconds: 500),
          curve: Curves.easeOut,
        );
      }
    });
  }

  dynamic goBack() {
    if (finishedEarly) {
      unFinishEarly();
      return;
    }
    if (gameInit <= 1) {
      setState(() {
        gameInit = 0;
        score = 0;
        putts = 0;
        percent = 0.0;
        hitsPerRound[0] = 0;
        hitsPerDst[dstIndex] = 0;
        puttsPerDst[dstIndex] = 0;
        puttsPerRound = [];
        hitsPerRound = [];
      });
    } else {
      setState(() {
        if (score > 95) {
          if (puttsPerRound.last == 5) {
            putts = putts - 5;
          } else {
            putts = putts - 1;
          }
        } else {
          putts = putts - 5;
        }

        gameInit--;
        puttsPerRound.removeLast();
        hitsPerRound.removeLast();
        score = hitsPerRound.reduce((a, b) => a + b);
        percent = (score / putts) * 100;
        hitsPerDst[dstIndex] = score;
        puttsPerDst[dstIndex] = putts;
      });
    }
  }

  dynamic finishEarly() {
    setState(() {
      finishedEarly = true;
      chosenTags.add('Incomplete');
    });
  }

  dynamic unFinishEarly() {
    setState(() {
      finishedEarly = false;
      chosenTags.remove('Incomplete');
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
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        canPop(didPop);
      },
      child: Scaffold(
        appBar: GameAppBar(
          gameInit: gameInit,
          gameIndex: 5,
          color: context.gameColors.hundred,
          title: 'hundred',
          updateTags: _updateTags,
          summaryGuide: finishedEarly || score == 100
              ? SummaryGuideKind.range
              : null,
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
            : finishedEarly || score == 100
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
                  valueCaption: 'putts for 100 hits',
                  distanceLabel: chosenDst,
                  gameKey: _game.key,
                ),
                summaryContent: _summaryContent(context),
              )
            : Column(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  PuttFrom(
                    dst: chosenDst,
                    finishedInit: finishedEarly || score == 100
                        ? gameInit
                        : 10000000000,
                    gameInit: gameInit,
                    onlyOneDst: true,
                    putts: score > 95 ? '1 putt' : '5 putts',
                    isJyly: false,
                  ),
                  Flexible(
                    flex: 3,
                    child: GameData(
                      game: 'hundred$dstIndex',
                      gameInit: gameInit,
                      percent: percent,
                      score: score,
                      hits: true,
                      puttsPerSequence: 5,
                      totalPutts: 100,
                      putts: putts,
                    ),
                  ),
                  Flexible(
                    flex: 1,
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
                    child: ListView.builder(
                      scrollDirection: Axis.horizontal,
                      controller: scrollController,
                      itemCount: hitsPerRound.length,
                      itemBuilder: ((context, index) {
                        return Column(
                          children: [
                            AppText.label((index + 1).toString()),
                            ScoresheetCell(
                              color: context.appColors.successMutedStrong,
                              height: 40,
                              width: 40,
                              score: hitsPerRound[index].toString(),
                            ),
                          ],
                        );
                      }),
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
                            disabled:
                                (finishedEarly || score == 100 || putts == 0) ==
                                true,
                            onPressed: (finishEarly) as void Function()?,
                            icon: Icons.flag,
                            isLoading: false,
                          ),
                        ),
                        const InfoHeader(
                          text: '',
                          dialogContent:
                              'Finish the round early if you are unable to complete it.\n'
                              'Hundred is finished when you reach 100 hits.\n'
                              'A round that is finished early will be saved and tagged with "Incomplete."\n'
                              'The score from an incomplete round cannot count as a personal best.',
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    flex: 6,
                    child: ScoreButtons(
                      gameInit: gameInit,
                      finishedInit: finishedEarly || score == 100
                          ? gameInit
                          : 10000000000000,
                      crossAxisCount: score > 95 ? 1 : 4,
                      childAspectRatio: score > 95 ? 5 : 1,
                      maxHits: score > 95 ? '1' : '5',
                      isLoading: isLoading,
                      itemCount: score > 95 ? 0 : 4,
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

  /// Reset the scoring state for another run from the same chosen distance.
  /// Drops the "Incomplete" tag an early finish added - the next round earns
  /// its own.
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
      finishedEarly = false;
      chosenTags.remove('Incomplete');
    });
    _sendWatchConfig();
  }

  @override
  Future<bool> saveRound() => finishRound(
    changeLoadingState: () {
      setState(() => isLoading = !isLoading);
    },
    uid: FirebaseAuth.instance.currentUser!.uid,
    game: 'Hundred',
    dst: dstIndex.toString(),
    putts: putts,
    hits: score,
    score: putts,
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
        statsKey: 'hundred$dstIndex',
        // Quarters of the hundred hits - each box holds 25 of them and
        // however many putts they actually took.
        boxes: RoundBoxes.targetShares(
          hitsPerSet: hitsPerRound,
          puttsPerSet: puttsPerRound,
          distanceIndex: dstIndex,
          target: 100,
        ),
        stripTitle: 'Through the round',
        roundPutts: putts,
        levelKeyPrefix: 'hundred',
        // Scored on putts taken to reach 100 hits, so the spread is a
        // beta-negative-binomial and fewer putts is the better round.
        model: ScoreModel.puttsToTarget,
        target: 100,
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
    statsKey: 'hundred$dstIndex',
    value: putts,
    flawless: score == 100 && putts == 100,
    date: sessionDate,
  );

  @override
  ShareCardData buildShareData() {
    return ShareCardData(
      gameKey: _game.key,
      title: _game.name,
      score: '$putts',
      scoreSubtitle: '100 hits in:',
      stat: ShareStat('MADE', '${percent.round()}%'),
      secondaryStat: ShareStat('RANGE', chosenDst ?? ''),
      flag: nationalityFlag,
      date: sessionDate,
      highlight: _highlight(),
    );
  }
}
