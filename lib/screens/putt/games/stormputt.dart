import 'dart:async';

import 'package:dgputt/components/games/exit_dialog.dart';
import 'package:dgputt/components/games/game_appbar.dart';
import 'package:dgputt/components/games/gamedata.dart';
import 'package:dgputt/components/games/putt_from.dart';
import 'package:dgputt/components/games/score_buttons.dart';
import 'package:dgputt/components/games/game_summary_panel.dart';
import 'package:dgputt/components/games/scoresheet.dart';
import 'package:dgputt/components/games/share/share_card_data.dart';
import 'package:dgputt/components/games/summary/session_summary_view.dart';
import 'package:dgputt/components/games/summary/summary_guide.dart';
import 'package:dgputt/components/success_snackbar.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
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

class Stormputt extends StatefulWidget {
  const Stormputt({super.key});

  @override
  State<Stormputt> createState() => _StormputtState();
}

class _StormputtState extends State<Stormputt>
    with GameSessionMixin<Stormputt>, GameRoundActions<Stormputt> {
  /// This game, as every surface it appears on refers to it.
  static const GameIdentity _game = GameIdentity.stormputt;

  List<int> hitsPerDst = [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0];
  List<int> puttsPerDst = [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0];

  List<int> hitsPerSequence = [0, 0, 0, 0, 0, 0];
  List<int> puttsPerSequence = [6, 6, 6, 6, 6, 6];

  List<String> dst = [];
  List<String> chosenTags = [];

  int gameInit = 0;
  int score = 0;
  double percent = 0.0;
  int? hits;

  bool isLoading = false;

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
    SettingsProvider settings = Provider.of<SettingsProvider>(context);
    if (settings.units == 'Meter') {
      dst = settings.meterDstNormal;
    } else {
      dst = settings.feetDstNormal;
    }
    _sendWatchConfig();
    super.didChangeDependencies();
  }

  void _sendWatchConfig() {
    final watchService = context.read<WatchConnectivityProvider>();
    _watchService = watchService;
    watchService.sendGameConfig({
      'game': 'stormputt',
      'stations': 6,
      'puttsPerStation': 6,
      'maxHits': 6,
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
      percent = (data['percent'] as num?)?.toDouble() ?? percent;
      if (data['hitsPerSequence'] != null) {
        hitsPerSequence = List<int>.from(data['hitsPerSequence']);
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
    if (data['game'] != 'stormputt') return;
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
      puttsPerDst[gameInit + 1] = 6;
      hitsPerDst[gameInit + 1] = btnValue;
      hitsPerSequence[gameInit] = btnValue;
      score = hitsPerDst.reduce((a, b) => a + b);
      percent = (score / puttsPerDst.reduce((a, b) => a + b)) * 100;
      gameInit++;
    });
  }

  void goBack() {
    if (gameInit <= 1) {
      setState(() {
        puttsPerDst[0] = 0;
        hitsPerDst[0] = 0;
        hitsPerSequence[0] = 0;
        score = 0;
        percent = 0;
        gameInit = 0;
      });
    } else {
      setState(() {
        gameInit--;
        score = score - hitsPerDst[gameInit + 1];
        puttsPerDst[gameInit + 1] = 0;
        hitsPerDst[gameInit + 1] = 0;
        hitsPerSequence[gameInit] = 0;
        percent = (score / puttsPerDst.reduce((a, b) => a + b)) * 100;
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
          gameIndex: 0,
          color: context.gameColors.stormputt,
          title: 'stormputt',
          updateTags: _updateTags,
          summaryGuide: gameInit == 6 ? SummaryGuideKind.range : null,
        ),
        body: gameInit == 6
            ? GameSummaryPanel(
                isLoading: isLoading,
                onSave: saveAndFinish,
                onSaveAndShare: saveAndShare,
                onSaveAndPlayAgain: saveAndPlayAgain,
                onGoBack: goBack,
                header: SessionSummaryHero(
                  value: score,
                  outOf: 36,
                  hits: score,
                  putts: 36,
                  gameKey: _game.key,
                ),
                summaryContent: _summaryContent(context),
              )
            : Column(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  PuttFrom(
                    dstList: dst,
                    finishedInit: 6,
                    gameInit: gameInit,
                    onlyOneDst: false,
                    putts: '6 putts',
                    isJyly: false,
                  ),
                  Flexible(
                    flex: 2,
                    child: GameData(
                      game: 'stormputt',
                      gameInit: gameInit,
                      stormputt: true,
                      percent: percent,
                      score: score,
                      puttsPerSequence: 6,
                      totalPutts: 36,
                      putts: 0,
                    ),
                  ),
                  Flexible(
                    flex: 1,
                    child: Scoresheet(
                      dst: dst,
                      stormputt: true,
                      gameInit: gameInit,
                      itemCount: 6,
                      crossAxisCount: 6,
                      childAspectRatio: 1,
                      score: hitsPerDst,
                    ),
                  ),
                  Expanded(
                    flex: 3,
                    child: ScoreButtons(
                      gameInit: gameInit,
                      finishedInit: 6,
                      crossAxisCount: 5,
                      childAspectRatio: 1,
                      maxHits: '6',
                      isLoading: isLoading,
                      itemCount: 5,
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

  /// Reset the scoring state for another run of the same game. Stormputt has no
  /// setup step, so this simply returns to the first station.
  @override
  void restartRound() {
    setState(() {
      hitsPerDst = List<int>.filled(12, 0);
      puttsPerDst = List<int>.filled(12, 0);
      hitsPerSequence = List<int>.filled(6, 0);
      puttsPerSequence = List<int>.filled(6, 6);
      gameInit = 0;
      score = 0;
      percent = 0.0;
      hits = null;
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
    game: 'stormputt',
    dst: '',
    putts: 36,
    hits: score,
    score: score,
    hitsPerDst: hitsPerDst,
    puttsPerDst: puttsPerDst,
    hitsPerSequence: hitsPerSequence,
    puttsPerSequence: puttsPerSequence,
    percentHits: percent,
    chosenTags: chosenTags,
    context: context,
  );

  Widget _summaryContent(BuildContext context) {
    return SessionSummaryView(
      summary: const RoundSummaryService().build(
        stats: sessionStats,
        statsKey: 'stormputt',
        // Stormputt's six stations sit at ladder indices 1–6 (5m–10m).
        boxes: RoundBoxes.byLadder(
          hitsPerDst: hitsPerDst,
          puttsPerDst: puttsPerDst,
          labels: dst,
        ),
        stripTitle: 'By distance',
        roundPutts: 36,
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
    statsKey: 'stormputt',
    value: score,
    flawless: score == 36,
    date: sessionDate,
  );

  @override
  ShareCardData buildShareData() {
    return ShareCardData(
      gameKey: _game.key,
      title: _game.name,
      score: '$score',
      scoreUnit: '/ 36',
      stat: ShareStat('MADE', '${percent.round()}%'),
      flag: nationalityFlag,
      date: sessionDate,
      highlight: _highlight(),
    );
  }
}
