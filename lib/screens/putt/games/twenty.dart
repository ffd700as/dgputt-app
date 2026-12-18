import 'dart:async';

import 'package:dgputt/components/games/distance_chooser.dart';
import 'package:dgputt/components/games/exit_dialog.dart';
import 'package:dgputt/components/games/game_appbar.dart';
import 'package:dgputt/components/games/game_summary_panel.dart';
import 'package:dgputt/components/games/gamedata.dart';
import 'package:dgputt/components/games/putt_from.dart';
import 'package:dgputt/components/games/scoresheet.dart';
import 'package:dgputt/components/games/share/share_card_data.dart';
import 'package:dgputt/components/games/summary/session_summary_view.dart';
import 'package:dgputt/components/games/summary/summary_guide.dart';
import 'package:dgputt/components/success_snackbar.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/providers/setting_provider.dart';
import 'package:dgputt/screens/home/home.dart';
import 'package:dgputt/screens/putt/games/game_session_mixin.dart';
import 'package:dgputt/services/data/finish_round.dart';
import 'package:dgputt/services/data/round_summary_service.dart';
import 'package:dgputt/services/data/session_highlight_service.dart';
import 'package:dgputt/providers/watch_connectivity_provider.dart';

import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:dgputt/models/game_identity.dart';
import 'package:material_ui/material_ui.dart';
import 'package:dgputt/components/games/score_buttons.dart';
import 'package:provider/provider.dart';
import 'package:dgputt/design_system/app_text.dart';

class Twenty extends StatefulWidget {
  const Twenty({super.key});

  @override
  State<Twenty> createState() => _TwentyState();
}

class _TwentyState extends State<Twenty>
    with GameSessionMixin<Twenty>, GameRoundActions<Twenty> {
  /// This game, as every surface it appears on refers to it.
  static const GameIdentity _game = GameIdentity.twenty;

  List<int> hitsPerRound = [0, 0, 0, 0];
  List<int> puttsPerRound = List.generate(4, (index) => 5);
  List<String?> dst = [];

  List<String> round = List.generate(4, (index) => (1 + index).toString());
  List<int> hitsPerDst = [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0];
  List<int> puttsPerDst = [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0];
  List<String?> chosenDstList = [];

  String? chosenDst = '';
  late int dstIndex;
  List<String> chosenTags = [];
  bool isLoading = false;

  int gameInit = 0;
  int putts = 0;
  int score = 0;
  double percent = 0.0;
  bool isDstChosen = false;

  final FirebaseAnalytics analytics = FirebaseAnalytics.instance;

  StreamSubscription<Map<String, dynamic>>? _watchScoreSub;
  StreamSubscription<Map<String, dynamic>>? _watchCompleteSub;
  WatchConnectivityProvider? _watchService;
  final Object _watchConfigOwner = Object();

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
    dst = settings.dst;
    super.didChangeDependencies();
  }

  void chooseDst(int index) {
    setState(() {
      chosenDst = dst[index];
      dstIndex = index;
      chosenDstList = List.generate(10, (index) => chosenDst);
      isDstChosen = true;
    });
    didChangeDependencies();
    _sendWatchConfig();
  }

  void _sendWatchConfig() {
    final watchService = context.read<WatchConnectivityProvider>();
    _watchService = watchService;
    watchService.sendGameConfig({
      'game': 'twenty',
      'stations': 4,
      'puttsPerStation': 5,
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
      if (data['hitsPerDst'] != null) {
        hitsPerDst = List<int>.from(data['hitsPerDst']);
      }
      if (data['puttsPerDst'] != null) {
        puttsPerDst = List<int>.from(data['puttsPerDst']);
      }
    });
  }

  void _onWatchComplete(Map<String, dynamic> data) {
    if (!mounted) return;
    if (data['game'] != 'twenty') return;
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

  void setScore(int btnValue) {
    setState(() {
      hitsPerRound[gameInit] = btnValue;
      putts = putts + 5;
      score = hitsPerRound.reduce((a, b) => a + b);
      percent = (score / putts) * 100;
      hitsPerDst[dstIndex] = score;
      puttsPerDst[dstIndex] = putts;
      gameInit++;
    });
  }

  void goBack() {
    if (gameInit <= 1) {
      setState(() {
        gameInit = 0;
        score = 0;
        putts = 0;
        percent = 0.0;
        hitsPerRound[0] = 0;
        hitsPerDst[dstIndex] = 0;
        puttsPerDst[dstIndex] = 0;
      });
    } else {
      setState(() {
        gameInit--;
        score = score - hitsPerRound[gameInit];
        putts = putts - 5;
        percent = (score / putts) * 100;
        hitsPerRound[gameInit] = 0;
        hitsPerDst[dstIndex] = score;
        puttsPerDst[dstIndex] = putts;
      });
    }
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
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        canPop(didPop);
      },
      child: Scaffold(
        appBar: GameAppBar(
          gameInit: gameInit,
          gameIndex: 1,
          color: context.gameColors.twenty,
          title: 'twenty',
          updateTags: _updateTags,
          summaryGuide: gameInit == 4 ? SummaryGuideKind.range : null,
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
            : gameInit == 4
            ? GameSummaryPanel(
                isLoading: isLoading,
                onSave: saveAndFinish,
                onSaveAndShare: saveAndShare,
                onSaveAndPlayAgain: saveAndPlayAgain,
                onGoBack: goBack,
                header: SessionSummaryHero(
                  value: score,
                  outOf: 20,
                  hits: score,
                  putts: 20,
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
                    finishedInit: 4,
                    gameInit: gameInit,
                    onlyOneDst: true,
                    putts: '5 putts',
                    isJyly: false,
                  ),
                  Flexible(
                    flex: 2,
                    child: GameData(
                      game: 'twenty$dstIndex',
                      gameInit: gameInit,
                      percent: percent,
                      score: score,
                      puttsPerSequence: 5,
                      totalPutts: 20,
                      putts: putts,
                    ),
                  ),
                  Flexible(
                    flex: 1,
                    child: Scoresheet(
                      stormputt: false,
                      gameInit: gameInit,
                      itemCount: 4,
                      crossAxisCount: 4,
                      childAspectRatio: 1,
                      score: hitsPerRound,
                    ),
                  ),
                  Expanded(
                    flex: 3,
                    child: ScoreButtons(
                      gameInit: gameInit,
                      finishedInit: 4,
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

  /// Reset the scoring state for another run from the same chosen distance.
  @override
  void restartRound() {
    setState(() {
      hitsPerRound = List<int>.filled(4, 0);
      puttsPerRound = List<int>.generate(4, (_) => 5);
      hitsPerDst = List<int>.filled(12, 0);
      puttsPerDst = List<int>.filled(12, 0);
      gameInit = 0;
      putts = 0;
      score = 0;
      percent = 0.0;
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
    game: 'twenty',
    dst: dstIndex.toString(),
    hits: score,
    putts: 20,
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
        statsKey: 'twenty$dstIndex',
        // One box per scoring set - the whole round is putted from the one
        // chosen distance, so the strip reads as a timeline instead.
        boxes: RoundBoxes.slices(
          hitsPerSet: hitsPerRound,
          puttsPerSet: puttsPerRound,
          setsPerBox: 1,
          distanceIndex: dstIndex,
        ),
        stripTitle: 'Through the round',
        roundPutts: 20,
        // Levels count every twenty round, not each distance separately.
        levelKeyPrefix: 'twenty',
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
    statsKey: 'twenty$dstIndex',
    value: score,
    flawless: score == 20,
    date: sessionDate,
  );

  @override
  ShareCardData buildShareData() {
    return ShareCardData(
      gameKey: _game.key,
      title: _game.name,
      score: '$score',
      scoreUnit: '/ 20',
      stat: ShareStat('MADE', '${percent.round()}%'),
      secondaryStat: ShareStat('RANGE', chosenDst ?? ''),
      flag: nationalityFlag,
      date: sessionDate,
      highlight: _highlight(),
    );
  }
}
