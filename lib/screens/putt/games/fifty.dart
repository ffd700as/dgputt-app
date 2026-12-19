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

import 'package:firebase_auth/firebase_auth.dart';
import 'package:dgputt/models/game_identity.dart';
import 'package:material_ui/material_ui.dart';
import 'package:dgputt/components/games/score_buttons.dart';
import 'package:provider/provider.dart';
import 'package:dgputt/design_system/app_text.dart';

class Fifty extends StatefulWidget {
  const Fifty({super.key});

  @override
  State<Fifty> createState() => _FiftyState();
}

class _FiftyState extends State<Fifty>
    with GameSessionMixin<Fifty>, GameRoundActions<Fifty> {
  /// This game, as every surface it appears on refers to it.
  static const GameIdentity _game = GameIdentity.fifty;

  List<int> hitsPerRound = [0, 0, 0, 0, 0, 0, 0, 0, 0, 0];
  List<int> puttsPerRound = List.generate(10, (index) => 5);
  List<String?> dst = [];

  List<String> round = List.generate(10, (index) => (1 + index).toString());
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
      'game': 'fifty',
      'stations': 10,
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
    if (data['game'] != 'Fifty') return;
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
          gameIndex: 2,
          color: context.gameColors.fifty,
          title: 'fifty',
          updateTags: _updateTags,
          summaryGuide: gameInit == 10 ? SummaryGuideKind.range : null,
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
            : gameInit == 10
            ? GameSummaryPanel(
                isLoading: isLoading,
                onSave: saveAndFinish,
                onSaveAndShare: saveAndShare,
                onSaveAndPlayAgain: saveAndPlayAgain,
                onGoBack: goBack,
                header: SessionSummaryHero(
                  value: score,
                  outOf: 50,
                  hits: score,
                  putts: 50,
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
                    finishedInit: 10,
                    gameInit: gameInit,
                    onlyOneDst: true,
                    putts: '5 putts',
                    isJyly: false,
                  ),
                  Flexible(
                    flex: 2,
                    child: GameData(
                      game: 'fifty$dstIndex',
                      gameInit: gameInit,
                      percent: percent,
                      score: score,
                      puttsPerSequence: 5,
                      totalPutts: 50,
                      putts: putts,
                    ),
                  ),
                  Flexible(
                    flex: 1,
                    child: Scoresheet(
                      stormputt: false,
                      gameInit: gameInit,
                      itemCount: 10,
                      crossAxisCount: 10,
                      childAspectRatio: 1,
                      score: hitsPerRound,
                    ),
                  ),
                  Expanded(
                    flex: 3,
                    child: ScoreButtons(
                      gameInit: gameInit,
                      finishedInit: 10,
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
      hitsPerRound = List<int>.filled(10, 0);
      puttsPerRound = List<int>.generate(10, (_) => 5);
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
    game: 'Fifty',
    dst: dstIndex.toString(),
    putts: 50,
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
        statsKey: 'fifty$dstIndex',
        // Ten scoring sets paired up into five boxes of ten putts - the whole
        // round is from one distance, so the strip reads as a timeline.
        boxes: RoundBoxes.slices(
          hitsPerSet: hitsPerRound,
          puttsPerSet: puttsPerRound,
          setsPerBox: 2,
          distanceIndex: dstIndex,
        ),
        stripTitle: 'Through the round',
        roundPutts: 50,
        // Levels count every fifty round, not each distance separately.
        levelKeyPrefix: 'fifty',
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
    statsKey: 'fifty$dstIndex',
    value: score,
    flawless: score == 50,
    date: sessionDate,
  );

  @override
  ShareCardData buildShareData() {
    return ShareCardData(
      gameKey: _game.key,
      title: _game.name,
      score: '$score',
      scoreUnit: '/ 50',
      stat: ShareStat('MADE', '${percent.round()}%'),
      secondaryStat: ShareStat('RANGE', chosenDst ?? ''),
      flag: nationalityFlag,
      date: sessionDate,
      highlight: _highlight(),
    );
  }
}
