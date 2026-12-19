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
import 'package:dgputt/components/info_header.dart';
import 'package:dgputt/components/success_snackbar.dart';
import 'package:dgputt/design_system/app_button.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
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

// 1) If user picks "Long", we go to jylylong immediately
// 2) If user picks "Normal", we proceed with the normal Jyly game code

class Jyly extends StatefulWidget {
  const Jyly({super.key});

  @override
  State<Jyly> createState() => _JylyState();
}

class _JylyState extends State<Jyly>
    with GameSessionMixin<Jyly>, GameRoundActions<Jyly> {
  // Pre-game chooser
  bool isDstChosen = false; // Once user taps "Start"
  bool isNormal = true; // Default distance mode
  bool isRated = true; // Only relevant if isNormal = true

  // Original Jyly variables
  int gameInit = 0;
  int score = 0;
  double percent = 0.0;
  int hits = 0;
  int totalHits = 0;
  List<int> hitsPerDst = [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0];
  List<int> puttsPerDst = [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0];
  List<String> dst = [];
  int? roundDst = 10;
  String? nextDst;
  int dstIndex = 0;
  String gamename = 'jyly';
  List<String> chosenTags = [];
  List<JylyScore> scoresInfo = [];
  List<int> hitsPerRound = List.generate(20, (index) => 0);
  List<int> puttsPerRound = List.generate(20, (index) => 5);
  bool isLoading = false;
  bool classicView = false;

  StreamSubscription<Map<String, dynamic>>? _watchScoreSub;
  StreamSubscription<Map<String, dynamic>>? _watchCompleteSub;
  WatchConnectivityProvider? _watchService;
  final Object _watchConfigOwner = Object();

  // ----- PRE-GAME PICKERS -----

  void chooseDst(int index) {
    setState(() {
      dstIndex = index;
      gamename = (index == 0) ? 'jyly' : 'jylylong';
      if (gamename == 'jylylong') {
        isRated = true;
      }
      roundDst = 10 + index * 5;
      isDstChosen = true;
    });
    didChangeDependencies();
    _sendWatchConfig();
  }

  // ----- END OF PRE-GAME PICKERS -----

  void _sendWatchConfig() {
    final watchService = context.read<WatchConnectivityProvider>();
    _watchService = watchService;
    watchService.sendGameConfig({
      'game': 'jyly',
      'rounds': 20,
      'puttsPerRound': 5,
      'maxHits': 5,
      'dstIndex': dstIndex,
      'rated': isRated,
      'distances': dst,
    }, owner: _watchConfigOwner);
    _watchScoreSub ??= watchService.scoreStream.listen(_onWatchScore);
    _watchCompleteSub ??= watchService.roundCompleteStream.listen(
      _onWatchComplete,
    );
  }

  /// Mirror live watch state into this screen.
  ///
  /// scoresInfo is rebuilt from hitsPerSequence by replaying the rounds,
  /// since the watch only sends flat lists.
  void _onWatchScore(Map<String, dynamic> data) {
    if (!mounted) return;
    setState(() {
      gameInit = data['gameInit'] as int? ?? gameInit;
      score = data['score'] as int? ?? score;
      totalHits = data['totalHits'] as int? ?? totalHits;
      percent = (data['percent'] as num?)?.toDouble() ?? percent;
      if (data['hitsPerSequence'] != null) {
        hitsPerRound = List<int>.from(data['hitsPerSequence']);
      }
      if (data['hitsPerDst'] != null) {
        hitsPerDst = List<int>.from(data['hitsPerDst']);
      }
      if (data['puttsPerDst'] != null) {
        puttsPerDst = List<int>.from(data['puttsPerDst']);
      }

      scoresInfo = [];
      int rd = 10 + 5 * dstIndex;
      for (int i = 0; i < gameInit && i < hitsPerRound.length; i++) {
        final h = hitsPerRound[i];
        final next = h + 5 * (1 + dstIndex);
        scoresInfo.add(
          JylyScore(
            round: i + 1,
            roundDst: rd,
            hits: h,
            nextDst: h < dst.length ? dst[h] : null,
            percent: percent,
            roundDstIndex: rd - 4,
          ),
        );
        rd = next;
      }
      roundDst = data['roundDst'] as int? ?? rd;
      hits = gameInit > 0 ? hitsPerRound[gameInit - 1] : 0;
      nextDst = roundDst! - 5 - 5 * dstIndex < dst.length
          ? dst[roundDst! - 5 - 5 * dstIndex]
          : null;
    });
  }

  void _onWatchComplete(Map<String, dynamic> data) {
    if (!mounted) return;
    if (data['game'] != gamename) return;
    showSuccessSnackbar('Success', 'Score saved from Watch', context);
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (_) => const Home(btmNavBarIndex: 2)),
      (route) => false,
    );
  }

  @override
  void initState() {
    super.initState();
    loadSessionStats();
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
    if (settings.units == 'Meter') {
      dstIndex == 0
          ? dst = settings.meterDstNormal
          : dst = settings.meterDstLong;
    } else {
      dstIndex == 0 ? dst = settings.feetDstNormal : dst = settings.feetDstLong;
    }
    super.didChangeDependencies();
  }

  void setScore(int btnValue) {
    setState(() {
      hits = btnValue;
      score += (hits * roundDst!);
      hitsPerRound[gameInit] = hits;
      nextDst = dst[hits];
      totalHits += hits;
      percent = score / ((gameInit + 1) * (50 + 25 * dstIndex)) * 100;

      var roundData = JylyScore(
        round: gameInit + 1,
        roundDst: roundDst,
        hits: hits,
        nextDst: nextDst,
        percent: percent,
        roundDstIndex: roundDst! - 4,
      );
      scoresInfo.add(roundData);

      gameInit++;

      var thIndex = roundDst! - 4;
      puttsPerDst[thIndex] += 5;
      hitsPerDst[thIndex] += hits;

      roundDst = hits + 5 * (1 + dstIndex);
    });
  }

  void goBack() {
    if (gameInit > 1) {
      score -= (scoresInfo.last.hits! * scoresInfo.last.roundDst!);
      totalHits -= scoresInfo.last.hits!;
      percent = totalHits / ((scoresInfo.last.round! - 1) * 5) * 100;
      roundDst = scoresInfo.last.roundDst;
    } else if (gameInit == 1) {
      score = 0;
      percent = 0;
      roundDst = 10 + 5 * dstIndex;
      hits = 0;
      // Undoing the very first set has to clear the running hit total too.
      // Without this it kept the first set's hits and the replay added them
      // again, saving a round with more hits than putts.
      totalHits = 0;
    } else {
      return;
    }
    puttsPerDst[scoresInfo.last.roundDst! - 4] -= 5;
    hitsPerDst[scoresInfo.last.roundDst! - 4] -= scoresInfo.last.hits!;
    gameInit--;
    scoresInfo.removeLast();
    setState(() {});
  }

  void _updateTags(List<String>? tags) {
    setState(() {
      chosenTags = tags ?? [];
    });
  }

  bool canPop(dynamic canItPop) {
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
    final colors = context.appColors;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        canPop(didPop);
      },
      child: Scaffold(
        appBar: GameAppBar(
          gameInit: gameInit,
          gameIndex: 3,
          color: context.appColors.gameJyly,
          title: gamename,
          updateTags: _updateTags,
          summaryGuide: gameInit == 20 ? SummaryGuideKind.range : null,
        ),
        // If we haven't yet chosen Normal or Long, show the pre-game screen
        body: !isDstChosen
            ? Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const InfoHeader(
                    text: 'Distance Mode',
                    mainAxisAlignment: MainAxisAlignment.center,
                    dialogContent:
                        'Normal is the classic Jyly game that includes distances inside the circle.\n\n'
                        'Long mode follows the same rules, but the putts are made from outside the circle.',
                  ),

                  /// --- Normal / Long Toggle ---
                  ToggleButtons(
                    isSelected: [isNormal, !isNormal],
                    children: const [Text('Normal'), Text('Long')],
                    onPressed: (int index) {
                      setState(() {
                        isNormal = index == 0;
                        if (!isNormal) {
                          isRated = true;
                        }
                      });
                    },
                  ),
                  const VerticalGap.medium(),

                  // Rated or Unrated is ALWAYS visible, but DISABLED if Long mode
                  const InfoHeader(
                    text: 'Rated or Unrated',
                    mainAxisAlignment: MainAxisAlignment.center,
                    dialogContent:
                        'A rated round will count in the calculation of your JYLY-rating.\n\n'
                        'If Unrated is chosen, the round will not be included when calculating your JYLY rating.',
                  ),
                  const VerticalGap.small(),
                  ToggleButtons(
                    isSelected: [isRated, !isRated],
                    onPressed: isNormal
                        ? (int index) {
                            setState(() {
                              isRated = index == 0;
                            });
                          }
                        : null,
                    children: const [Text('Rated'), Text('Unrated')],
                  ),
                  const VerticalGap.medium(),

                  /// --- Start button ---
                  AppButton.primary(
                    label: 'Start',
                    icon: Icons.play_arrow,
                    onPressed: () => chooseDst(isNormal ? 0 : 1),
                    width: 200,
                  ),
                  if (!isNormal)
                    Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: AppText.bodySmall(
                        'Rated is not available in Long mode',
                        context: context,
                        textAlign: TextAlign.center,
                        color: colors.textMuted,
                      ),
                    ),
                ],
              )
            : gameInit == 20
            ? GameSummaryPanel(
                isLoading: isLoading,
                onSave: saveAndFinish,
                onSaveAndShare: saveAndShare,
                onSaveAndPlayAgain: saveAndPlayAgain,
                onGoBack: goBack,
                header: SessionSummaryHero(
                  value: score,
                  hits: totalHits,
                  putts: 100,
                  valueCaption: 'points',
                  gameKey: 'jyly',
                ),
                summaryContent: _summaryContent(context),
              )
            : Column(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  PuttFrom(
                    dstList: dst,
                    gameInit: roundDst! - 5 - 5 * dstIndex,
                    finishedInit: gameInit == 20 ? 0 : 10,
                    onlyOneDst: false,
                    putts: '5 putts',
                    isJyly: true,
                  ),
                  Flexible(
                    flex: 5,
                    child: GameData(
                      game: gamename,
                      gameInit: gameInit,
                      jyly: true,
                      percent: percent,
                      score: score,
                      puttsPerSequence: 5,
                      totalPutts: 1000 + 500 * dstIndex,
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
                            onPressed: () {
                              setState(() => classicView = !classicView);
                            },
                            icon: Icon(
                              Icons.swap_horiz,
                              size: 30,
                              color: colors.ctaPrimary,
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
                                context: context,
                              ),
                              secondChild: AppText.heading2(
                                (100 - (gameInit * 5)).toString(),
                                context: context,
                              ),
                            ),
                            AppText.label('PUTTS LEFT', context: context),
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
                        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: dst.length,
                          childAspectRatio: 1 / 2,
                          crossAxisSpacing: 5,
                        ),
                        itemCount: dst.length,
                        itemBuilder: (BuildContext ctx, index) {
                          return Column(
                            children: [
                              AppText.bodySmall(
                                dst[index],
                                context: context,
                                fontWeight: FontWeight.w600,
                                color: colors.textPrimary,
                              ),
                              AnimatedContainer(
                                duration: const Duration(milliseconds: 500),
                                alignment: Alignment.center,
                                height: 50,
                                decoration: BoxDecoration(
                                  color:
                                      roundDst! - 5 - 5 * dstIndex == index &&
                                          gameInit != 20
                                      ? colors.primary
                                      : gameInit == 20
                                      ? colors.successMuted
                                      : colors.errorMuted,
                                  borderRadius: BorderRadius.circular(4),
                                  border: Border.all(
                                    width: 0.5,
                                    color: colors.surface,
                                  ),
                                ),
                                child: FittedBox(
                                  child: AppText.bodySmall(
                                    '${hitsPerDst[index + 1 + 5 * dstIndex]} / ${puttsPerDst[index + 1 + 5 * dstIndex]}',
                                    context: context,
                                    fontWeight: FontWeight.w700,
                                    color:
                                        roundDst! - 5 - 5 * dstIndex == index &&
                                            gameInit != 20
                                        ? colors.onPrimary
                                        : gameInit == 20
                                        ? colors.success
                                        : colors.error,
                                  ),
                                ),
                              ),
                              AppText.bodySmall(
                                ((hitsPerDst[index + 1 + 5 * dstIndex] /
                                                puttsPerDst[index +
                                                    1 +
                                                    5 * dstIndex]) *
                                            100)
                                        .isNaN
                                    ? '-'
                                    : '${((hitsPerDst[index + 1 + 5 * dstIndex] / puttsPerDst[index + 1 + 5 * dstIndex]) * 100).toStringAsFixed(0)}%',
                                context: context,
                                color: colors.textMuted,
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
                        itemCount: 20,
                        itemBuilder: (BuildContext ctx, index) {
                          final label = index == 0
                              ? dst[5]
                              : gameInit > index
                              ? dst[scoresInfo[index - 1].hits!]
                              : gameInit == index
                              ? dst[scoresInfo[index - 1].hits!]
                              : '';
                          return Column(
                            children: [
                              AppText.bodySmall(
                                label,
                                context: context,
                                fontWeight: FontWeight.w600,
                                color: colors.textPrimary,
                              ),
                              AnimatedContainer(
                                duration: const Duration(milliseconds: 500),
                                alignment: Alignment.center,
                                height: 30,
                                decoration: BoxDecoration(
                                  color: index == gameInit
                                      ? colors.primary
                                      : gameInit > index
                                      ? colors.successMutedStrong
                                      : colors.errorMuted,
                                  borderRadius: BorderRadius.circular(4),
                                  border: Border.all(
                                    width: 0.5,
                                    color: colors.surface,
                                  ),
                                ),
                                child: AppText.bodySmall(
                                  gameInit > index
                                      ? scoresInfo[index].hits.toString()
                                      : '',
                                  context: context,
                                  fontWeight: FontWeight.w600,
                                  color: index == gameInit
                                      ? colors.onPrimary
                                      : gameInit > index
                                      ? colors.success
                                      : colors.error,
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

  /// Reset the scoring state for another round in the same mode (normal/long,
  /// rated/unrated), back at the opening distance.
  @override
  void restartRound() {
    setState(() {
      hitsPerDst = List<int>.filled(12, 0);
      puttsPerDst = List<int>.filled(12, 0);
      hitsPerRound = List<int>.filled(20, 0);
      puttsPerRound = List<int>.generate(20, (_) => 5);
      scoresInfo = [];
      gameInit = 0;
      score = 0;
      percent = 0.0;
      hits = 0;
      totalHits = 0;
      roundDst = 10 + 5 * dstIndex;
      nextDst = null;
    });
    _sendWatchConfig();
  }

  @override
  Future<bool> saveRound() => finishRound(
    changeLoadingState: () {
      setState(() => isLoading = !isLoading);
    },
    uid: FirebaseAuth.instance.currentUser!.uid,
    game: gamename,
    dst: '',
    putts: 100,
    hits: totalHits,
    score: score,
    hitsPerDst: hitsPerDst,
    puttsPerDst: puttsPerDst,
    hitsPerSequence: hitsPerRound,
    puttsPerSequence: puttsPerRound,
    percentHits: percent,
    chosenTags: chosenTags,
    rated: isRated,
    context: context,
  );

  /// This round's game. Jyly's two modes are separate identities: they are
  /// named, coloured and stored apart.
  GameIdentity get _game =>
      gamename == 'jylylong' ? GameIdentity.jylyLong : GameIdentity.jyly;

  Widget _summaryContent(BuildContext context) {
    return SessionSummaryView(
      summary: const RoundSummaryService().build(
        stats: sessionStats,
        statsKey: gamename,
        boxes: RoundBoxes.byLadder(
          hitsPerDst: hitsPerDst,
          puttsPerDst: puttsPerDst,
          labels: dst,
          // Normal mode walks ladder 1-6 (5-10m), long mode 6-11.
          firstLadderIndex: 1 + 5 * dstIndex,
        ),
        stripTitle: 'By distance',
        roundPutts: 100,
        levelKeyPrefix: gamename,
        // Jyly scores points (hits x distance) and sends you one step further
        // out per hit, so neither a hit count nor a fixed set of stations
        // describes it. The band comes from an exact walk over that rule.
        // Long mode putts 10-15m, off the end of the fitted curve, so the
        // service returns null for it.
        model: ScoreModel.markovLadder,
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
    game: gamename,
    gameName: _game.name,
    statsKey: gamename,
    value: score,
    flawless: totalHits == 100,
    date: sessionDate,
  );

  @override
  ShareCardData buildShareData() {
    // Jyly's score is calculated (hits × distance), not a hit count, so the
    // card shows the score with no `/ N` denominator.
    return ShareCardData(
      gameKey: gamename,
      title: _game.name,
      score: '$score',
      stat: ShareStat('MADE', '${percent.round()}%'),
      secondaryStat: ShareStat('RANGE', _shareRange),
      flag: nationalityFlag,
      date: sessionDate,
      highlight: _highlight(),
    );
  }

  String get _shareRange {
    if (dst.isEmpty) return '';

    final first = dst.first;
    final last = dst.last;
    final unit = first.endsWith('ft') ? 'ft' : 'm';
    String stripUnit(String value) =>
        value.replaceFirst(RegExp(r'\s*(?:ft|m)\s*$'), '').trim();
    return '${stripUnit(first)}-${stripUnit(last)}$unit';
  }
}

class JylyScore {
  final int? round;
  final int? roundDst;
  final String? nextDst;
  final int? hits;
  final double? percent;
  final int? roundDstIndex;

  JylyScore({
    this.round,
    this.roundDst,
    this.nextDst,
    this.hits,
    this.percent,
    this.roundDstIndex,
  });

  Map<String, dynamic> toMap() {
    return {
      'round': round,
      'roundDst': roundDst,
      'nextDst': nextDst,
      'hits': hits,
      'percent': percent,
      'roundDstIndex': roundDstIndex,
    };
  }

  @override
  String toString() {
    return 'JylyScore: { round: $round, roundDst: $roundDst, hits: $hits, nextDst: $nextDst, percent: $percent, roundDstIndex: $roundDstIndex }';
  }
}
