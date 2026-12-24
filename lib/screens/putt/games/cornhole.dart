import 'dart:math';

import 'package:dgputt/components/games/cornhole/bouncy_score.dart';
import 'package:dgputt/components/games/cornhole/set_result_card.dart';
import 'package:dgputt/components/games/cornhole/side_progress_frame.dart';
import 'package:dgputt/components/games/distance_chooser.dart';
import 'package:dgputt/components/games/exit_dialog.dart';
import 'package:dgputt/components/games/game_appbar.dart';
import 'package:dgputt/components/games/game_summary_panel.dart';
import 'package:dgputt/components/games/putt_from.dart';
import 'package:dgputt/components/games/score_buttons.dart';
import 'package:dgputt/components/games/share/share_card_data.dart';
import 'package:dgputt/components/games/share/share_sheet.dart';
import 'package:dgputt/components/games/summary/cornhole_day_standings_card.dart';
import 'package:dgputt/components/games/summary/cornhole_match_card.dart';
import 'package:dgputt/components/games/summary/session_summary_view.dart';
import 'package:dgputt/components/games/summary/summary_guide.dart';
import 'package:dgputt/components/games/summary/summary_milestones_card.dart';
import 'package:dgputt/design_system/app_button.dart';
import 'package:dgputt/services/data/cornhole_day_service.dart';
import 'package:dgputt/services/data/cornhole_match_service.dart';
import 'package:dgputt/services/data/round_summary_service.dart';
import 'package:dgputt/providers/setting_provider.dart';
import 'package:dgputt/screens/home/home.dart';
import 'package:dgputt/screens/putt/games/game_session_mixin.dart';
import 'package:dgputt/services/data/session_highlight_service.dart';
import 'package:dgputt/theme/size_config.dart';
import 'package:dgputt/utils/string_extensions.dart';
import 'package:dgputt/models/game_identity.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:dgputt/services/data/finish_round.dart';
import 'package:dgputt/components/success_snackbar.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';

class Opponent {
  final String name;
  final String image;
  final int dbIndex; // used for Firebase storage
  final int rating;
  final double c1x;
  final List<double>
  hitProbabilities; // length 12: per-distance per-putt probability (0.0–1.0)
  final String story;
  final Color color;
  final Color textColor;

  const Opponent({
    required this.name,
    required this.image,
    required this.dbIndex, // used for Firebase storage
    required this.rating,
    required this.c1x,
    required this.hitProbabilities,
    required this.story,
    required this.color,
    required this.textColor,
  });

  String get shortName => name.split(' ').last.toLowerCase();
}

class Cornhole extends StatefulWidget {
  const Cornhole({super.key});

  @override
  State<Cornhole> createState() => _CornholeState();
}

class _CornholeState extends State<Cornhole> with GameSessionMixin<Cornhole> {
  /// This game, as every surface it appears on refers to it.
  static const GameIdentity _game = GameIdentity.cornhole;

  List<String?> dstFull = [];
  List<String?> choosableDst = [];
  String? chosenDst;
  int? dstIndex;
  bool isDstChosen = false;
  int _currentCardIndex = 0;
  bool _saving = false;
  bool _roundSaved = false;
  final List<bool> _cardColorOn = []; // NY
  late final PageController _opponentPageController;
  int? _pendingOpponentPageIndex;

  late List<Opponent> opponents = [];

  Opponent? selectedOpponent;
  bool _initialized = false;
  bool isOpponentChosen = false;

  int gameInit = 0;
  int playerScore = 0;
  int opponentScore = 0;
  int finishedInit = 999;
  bool finished = false;
  bool isLoading = false;

  /// Today's results against each bot, as stored - the match on screen is
  /// folded in at display time until it is saved. See [_standingRows].
  CornholeDayStandings _dayStandings = CornholeDayStandings.empty;
  bool _isResolvingSet = false;
  static const String _lastOpponentKey = 'cornhole_last_opponent_dbindex';

  // AnimatedList key for per‑sequence result cards
  final GlobalKey<AnimatedListState> _listKey = GlobalKey<AnimatedListState>();

  // PageController to swipe/auto‑advance through sequence cards
  final PageController _cardPageController = PageController(
    viewportFraction: 0.68,
  );
  final List<bool> opponentRevealedHistory = [];

  final List<int> playerHitsHistory = [];
  final List<int> opponentHitsHistory = [];
  final List<int> playerPointsHistory = [];
  final List<int> opponentPointsHistory = [];
  List<String> chosenTags = [];

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();

    // Sørg for at vi bare initialiserer én gang
    if (_initialized) return;
    _initialized = true;

    final settings = Provider.of<SettingsProvider>(context, listen: false);
    dstFull = settings.dst;
    choosableDst = dstFull;

    final colors = context.appColors;

    opponents = [
      Opponent(
        name: 'Casual Chris',
        image: 'assets/images/chris.png',
        dbIndex: 0,
        rating: 826,
        c1x: 63,
        hitProbabilities: const [
          0.92,
          0.85,
          0.68,
          0.48,
          0.35,
          0.27,
          0.21,
          0.17,
          0.14,
          0.11,
          0.09,
          0.08,
        ],
        story: 'A weekend warrior who sneaks in rounds after work and lives for the occasional ace.',
        color: colors.success,
        textColor: colors.onSuccess,
      ),
      Opponent(
        name: 'Steady Sam',
        image: 'assets/images/sam.png',
        dbIndex: 1,
        rating: 956,
        c1x: 78,
        hitProbabilities: const [
          0.98,
          0.96,
          0.91,
          0.82,
          0.62,
          0.50,
          0.41,
          0.34,
          0.28,
          0.24,
          0.2,
          0.15,
        ],
        story: 'Known for his calm pre-putt routine and laser-like focus at local league battles.',
        color: colors.primary,
        textColor: colors.onPrimary,
      ),
      Opponent(
        name: 'Touring Taylor',
        image: 'assets/images/taylor.png',
        dbIndex: 2,
        rating: 1013,
        c1x: 88,
        hitProbabilities: const [
          0.99,
          0.98,
          0.97,
          0.90,
          0.69,
          0.60,
          0.52,
          0.45,
          0.39,
          0.34,
          0.30,
          0.26,
        ],
        story: 'A rising pro on the European circuit, fearless inside the circle and deadly from distance.',
        color: colors.error,
        textColor: colors.onError,
      ),
    ];

    // Sett default opponent nå som lista er fylt
    if (opponents.isNotEmpty) {
      selectedOpponent = opponents.first;
      chosenTags = ['vs:${selectedOpponent!.shortName}'];
    }

    // Nå er opponents og controller klar, så det er trygt å prøve å laste sist brukte
    _loadLastOpponent();
  }

  @override
  void initState() {
    super.initState();
    loadSessionStats();
    _opponentPageController = PageController(
      viewportFraction: 0.7,
      initialPage: 0,
    );
    _loadLastOpponent();
    _loadDayStandings();
  }

  Future<void> _loadDayStandings() async {
    final standings = await const CornholeDayService().load(DateTime.now());
    if (!mounted) return;
    setState(() => _dayStandings = standings);
  }

  void chooseDst(int index) {
    setState(() {
      dstIndex = index;
      chosenDst = choosableDst[index];
      isDstChosen = true;
    });
  }

  void chooseOpponent(int index) {
    setState(() {
      selectedOpponent = opponents[index];
      isOpponentChosen = true;
      final vsTag = 'vs:${selectedOpponent!.shortName}';
      chosenTags = [...chosenTags.where((t) => !t.startsWith('vs:')), vsTag];
    });
    _persistLastOpponent();
  }

  Future<void> _loadLastOpponent() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final dbIndex = prefs.getInt(_lastOpponentKey);
      if (dbIndex == null) return;
      final match = opponents.where((o) => o.dbIndex == dbIndex).toList();
      if (match.isEmpty) return;
      if (!mounted) return;
      setState(() {
        selectedOpponent = match.first;
        // refresh vs: tag
        final vsTag = 'vs:${selectedOpponent!.shortName}';
        chosenTags = [...chosenTags.where((t) => !t.startsWith('vs:')), vsTag];
      });
      if (!mounted) return;
      final initial = opponents.indexOf(selectedOpponent!);
      if (_opponentPageController.hasClients) {
        _opponentPageController.jumpToPage(initial);
      } else {
        _pendingOpponentPageIndex = initial;
      }
    } catch (_) {
      // ignore read errors silently
    }
  }

  Future<void> _persistLastOpponent() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(_lastOpponentKey, selectedOpponent!.dbIndex);
    } catch (_) {
      // ignore write errors silently
    }
  }

  // Removed: _opponentHitProbability(int dstIdx)

  int _simulateOpponent() {
    final rand = Random();
    int hits = 0;
    final probs = selectedOpponent!.hitProbabilities;
    final idx = dstIndex!;
    final double prob = (idx >= 0 && idx < probs.length) ? probs[idx] : 0.0;
    for (int i = 0; i < 2; i++) {
      if (rand.nextDouble() < prob) {
        hits++;
      }
    }
    return hits;
  }

  Future<bool> _saveRound() async {
    // Totals for the player
    final int totalSets = playerHitsHistory.length;
    final int totalPutts = totalSets * 2; // 2 putts per set
    final int totalHits = playerHitsHistory.fold(0, (a, b) => a + b);
    final double percent = totalPutts == 0
        ? 0
        : (totalHits / totalPutts) * 100.0;

    // Per-distance arrays (12 long to match your data model)
    final List<int> hitsPerDst = List<int>.filled(12, 0);
    final List<int> puttsPerDst = List<int>.filled(12, 0);
    hitsPerDst[dstIndex!] = totalHits;
    puttsPerDst[dstIndex!] = totalPutts;

    // Per-sequence arrays
    final List<int> hitsPerSequence = List<int>.from(playerHitsHistory);
    final List<int> puttsPerSequence = List<int>.filled(totalSets, 2);

    final uid = FirebaseAuth.instance.currentUser!.uid;

    return finishRound(
      changeLoadingState: () {
        // optional spinner toggle if you want; you already have isLoading in this file
        setState(() => isLoading = !isLoading);
      },
      uid: uid,
      game: 'cornhole${selectedOpponent!.dbIndex}',
      dst: dstIndex.toString(), // <- matches your other games
      putts: totalPutts,
      hits: totalHits,
      score: playerScore, // the *points* scored in Cornhole
      opponentScore: opponentScore,
      percentHits: percent,
      win: playerScore > opponentScore,
      hitsPerDst: hitsPerDst,
      puttsPerDst: puttsPerDst,
      hitsPerSequence: hitsPerSequence, // list like [0..2, 0..2, ...]
      puttsPerSequence: puttsPerSequence, // [2,2,2,...]
      chosenTags: [...chosenTags],
      context: context,
    );
  }

  /// Builds a card representing a single sequence result.
  Widget _buildSeqCard(
    BuildContext context,
    int index,
    Animation<double> animation,
    double screenWidth,
  ) {
    final int player = playerHitsHistory[index];
    final int opp = opponentHitsHistory[index];
    final oppName =
        selectedOpponent!.shortName[0].toUpperCase() +
        selectedOpponent!.shortName.substring(1);

    return SizeTransition(
      sizeFactor: animation,
      alignment: AlignmentDirectional.topStart,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6.0, horizontal: 8),
        child: LayoutBuilder(
          builder: (ctx, constraints) {
            final double side = screenWidth * 0.72;
            return SizedBox(
              height: side,
              width: side,
              child: AnimatedBuilder(
                animation: _cardPageController,
                builder: (context, child) {
                  double page = 0.0;
                  if (_cardPageController.hasClients &&
                      _cardPageController.page != null) {
                    page = _cardPageController.page!;
                  }
                  final rel = (index - page).abs();

                  return Transform.scale(
                    scale: 1 - (rel * 0.08).clamp(0.0, 0.08),
                    child: child,
                  );
                },
                child: SetResultCard(
                  setNumber: index + 1,
                  playerHits: player,
                  opponentHits: opp,
                  opponentRevealed:
                      opponentRevealedHistory.length > index &&
                      opponentRevealedHistory[index],
                  opponentName: oppName,
                  colored: _cardColorOn.length > index && _cardColorOn[index],
                  focused: index == _currentCardIndex,
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  void _setScore(int hits) {
    if (finished || _isResolvingSet) return;

    final int points = hits == 2 ? 3 : hits;
    final int oppHits = _simulateOpponent();
    final int oppPoints = oppHits == 2 ? 3 : oppHits;

    // 0) Legg inn historikk + initial UI (uten totalskår)
    setState(() {
      _isResolvingSet = true;
      playerHitsHistory.add(hits);
      opponentHitsHistory.add(oppHits);
      playerPointsHistory.add(points);
      opponentPointsHistory.add(oppPoints);
      gameInit++;

      // nytt kort starter nøytralt og med skjult motstander
      opponentRevealedHistory.add(false);
      _cardColorOn.add(false);
    });

    // vis nytt kort i AnimatedList
    _listKey.currentState?.insertItem(
      playerHitsHistory.length - 1,
      duration: const Duration(milliseconds: 300),
    );

    final newIndex = playerHitsHistory.length - 1;

    // 300 ms: autoscroll (men ikke på første)
    if (newIndex > 0 && _cardPageController.hasClients) {
      Future.delayed(const Duration(milliseconds: 300), () {
        if (_cardPageController.hasClients) {
          _cardPageController.animateToPage(
            newIndex,
            duration: const Duration(milliseconds: 350),
            curve: Curves.easeOut,
          );
          _currentCardIndex = newIndex;
        }
      });
    }

    // 600 ms: avslør motstander + fargelegg kortet
    Future.delayed(const Duration(milliseconds: 600), () {
      if (!mounted) return;
      setState(() {
        opponentRevealedHistory[newIndex] = true; // viser opp-score
        _cardColorOn[newIndex] = true; // trigger fargefade
      });
    });

    // 850 ms: oppdater totalskår + progress etter “reveal + farge”
    Future.delayed(const Duration(milliseconds: 850), () {
      if (!mounted || !_isResolvingSet) return;
      setState(() {
        playerScore += points;
        opponentScore += oppPoints;
        _isResolvingSet = false;
      });

      // Sjekk ferdig etter totalskår oppdatert
      if ((playerScore >= 11 || opponentScore >= 11) &&
          playerScore != opponentScore) {
        setState(() {
          finished = true;
          finishedInit = gameInit;
        });
      }
    });
  }

  Future<void> _undo() async {
    if (_isResolvingSet || gameInit == 0 || playerHitsHistory.isEmpty) return;

    final lastIndex = playerHitsHistory.length - 1;
    final player = playerHitsHistory[lastIndex];
    final opp = opponentHitsHistory[lastIndex];
    final oppName =
        selectedOpponent!.shortName[0].toUpperCase() +
        selectedOpponent!.shortName.substring(1);
    final bgColor = player > opp
        ? context.appColors.success
        : (player < opp ? context.appColors.error : Colors.blueGrey);

    // 1) Animer PageView tilbake til forrige side (hvis det finnes en)
    if (_cardPageController.hasClients && lastIndex > 0) {
      final targetIndex = lastIndex - 1;
      _currentCardIndex = targetIndex; // hold aktiv side i sync under anim
      await _cardPageController.animateToPage(
        targetIndex,
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeOutCubic,
      );
    }

    // 2) Fjern siste item fra AnimatedList (mens elementet fortsatt finnes)
    _listKey.currentState?.removeItem(lastIndex, (context, animation) {
      return SizeTransition(
        sizeFactor: animation,
        alignment: AlignmentDirectional.topStart,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4.0),
          child: SizedBox(
            width: double.infinity,
            child: Container(
              decoration: BoxDecoration(
                color: bgColor.withValues(alpha: 0.85),
                borderRadius: BorderRadius.circular(12),
              ),
              padding: const EdgeInsets.all(16.0),
              child: Text(
                'Seq ${lastIndex + 1}: You $player  vs  $oppName $opp',
                style: context.appText.bodySmall
                    .copyWith(fontWeight: FontWeight.bold)
                    .copyWith(color: context.appColors.surface),
                textAlign: TextAlign.center,
              ),
            ),
          ),
        ),
      );
    }, duration: const Duration(milliseconds: 250));

    // 3) Oppdater state/listene etter at vi har trigget fjern-animasjonen
    setState(() {
      gameInit--;
      playerScore -= playerPointsHistory.removeLast();
      opponentScore -= opponentPointsHistory.removeLast();
      playerHitsHistory.removeLast();
      opponentHitsHistory.removeLast();
      opponentRevealedHistory.removeLast();
      finished = false;
      finishedInit = 999;

      _currentCardIndex = playerHitsHistory.isEmpty
          ? 0
          : playerHitsHistory.length - 1;
    });
  }

  Future<void> _finishGame() => _saveMatch();

  Future<void> _saveAndShare() => _saveMatch(share: true);

  Future<void> _saveAndPlayAgain() => _saveMatch(playAgain: true);

  /// Reset the match state for a rematch against the same opponent from the
  /// same distance. [_roundSaved] is cleared so the new match can be saved in
  /// its turn.
  void _playAgain() {
    setState(() {
      playerHitsHistory.clear();
      opponentHitsHistory.clear();
      playerPointsHistory.clear();
      opponentPointsHistory.clear();
      opponentRevealedHistory.clear();
      _cardColorOn.clear();
      gameInit = 0;
      playerScore = 0;
      opponentScore = 0;
      finishedInit = 999;
      finished = false;
      _isResolvingSet = false;
      _currentCardIndex = 0;
      _roundSaved = false;
    });
    if (_cardPageController.hasClients) {
      _cardPageController.jumpToPage(0);
    }
  }

  Future<void> _saveMatch({bool share = false, bool playAgain = false}) async {
    if (_saving || _roundSaved) return;

    if (mounted) {
      setState(() {
        _saving = true;
      });
    } else {
      _saving = true;
    }

    bool savedOk = false;
    try {
      savedOk = await _saveRound();
      if (savedOk && mounted) {
        if (share) {
          await ShareSheet.forData(context, data: _shareData());
        } else {
          showSuccessSnackbar('Success', 'Score saved', context);
        }
      }
    } catch (e) {
      // Surface the error but still allow exit to avoid trapping the user behind the overlay
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Save failed: $e')));
      }
    } finally {
      if (mounted) {
        setState(() {
          _saving = false;
          _roundSaved = savedOk || _roundSaved;
        });
      } else {
        _saving = false;
      }
    }

    if (!savedOk) return;
    // The day's scoreboard counts saved matches, and each match counts once:
    // the summary shows this one folded in before it is stored, so recording
    // it here is what makes the shown table and the stored one agree.
    final standings = await const CornholeDayService().record(
      opponent: selectedOpponent!.dbIndex,
      won: playerScore > opponentScore,
      today: DateTime.now(),
    );
    if (!mounted) return;
    setState(() => _dayStandings = standings);

    if (playAgain) {
      // Stay on the game screen: rematch the same opponent and refresh the
      // highlight baseline with the match just stored.
      _playAgain();
      await prepareNextRound();
      return;
    }
    // Defer navigation to the next frame to avoid animation/overlay races
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(
          builder: (_) => const Home(btmNavBarIndex: 2, gameSaved: true),
        ),
        (route) => false,
      );
    });
  }

  void _updateTags(List<String>? tags) {
    final vsTag = 'vs:${selectedOpponent!.shortName}';
    final newTags = List<String>.from(tags ?? []);
    newTags.removeWhere((t) => t.startsWith('vs:'));
    setState(() {
      chosenTags = [...newTags, vsTag];
    });
  }

  ShareCardData _shareData() {
    final opponentName = selectedOpponent?.name ?? 'Casual Chris';
    final won = playerScore > opponentScore;
    final totalPutts = playerHitsHistory.length * 2;
    final totalHits = playerHitsHistory.fold(0, (sum, hits) => sum + hits);
    final hitPercent = totalPutts == 0 ? 0 : (totalHits / totalPutts) * 100;
    final matchScore = '$playerScore-$opponentScore';

    return ShareCardData(
      gameKey: _game.key,
      title: _game.name,
      score: matchScore,
      scoreLayout: ShareScoreLayout.scoreline,
      scoreSubtitle: won
          ? 'I BEAT ${opponentName.toUpperCase()}'
          : 'I LOST TO ${opponentName.toUpperCase()}',
      stat: ShareStat('MADE', '${hitPercent.round()}%'),
      secondaryStat: ShareStat('RANGE', chosenDst ?? ''),
      flag: nationalityFlag,
      date: sessionDate,
      highlight: totalPutts > 0 && totalHits == totalPutts
          ? 'FLAWLESS'
          : SessionHighlightService().describe(
              stats: sessionStats,
              game: _game.key,
              gameName: _game.name,
              statsKey: 'cornhole${selectedOpponent?.dbIndex ?? 0}',
              value: playerScore,
              flawless: false,
              date: sessionDate,
            ),
    );
  }

  /// The match read as a matchup: pre-match win odds from the player's own
  /// putting record at this distance against the opponent's programmed
  /// skill, plus the opponent's form this match.
  CornholeMatchInsight _matchInsight() {
    final opponent = selectedOpponent!;
    final index = dstIndex!;
    final probs = opponent.hitProbabilities;
    return const CornholeMatchService().build(
      stats: sessionStats,
      date: sessionDate,
      distanceIndex: index,
      opponentName: opponent.shortName.capitalize,
      opponentSkillRate: index < probs.length ? probs[index] : 0.05,
      playerScore: playerScore,
      opponentScore: opponentScore,
      opponentHits: opponentHitsHistory.fold(0, (a, b) => a + b),
      opponentPutts: opponentHitsHistory.length * 2,
    );
  }

  /// Today's standings including the match on screen, which is only stored
  /// once saved - so an unsaved result still counts here, and a saved one is
  /// not counted twice.
  CornholeDayStandings get _shownStandings => _roundSaved
      ? _dayStandings
      : _dayStandings.plus(
          opponent: selectedOpponent!.dbIndex,
          won: playerScore > opponentScore,
        );

  /// One row per bot played today, in the picker's own order - easiest to
  /// hardest, which reads as the ladder it is.
  List<CornholeStandingRow> _standingRows(CornholeDayStandings standings) => [
    for (final opponent in opponents)
      if (standings.recordFor(opponent.dbIndex).matches > 0)
        CornholeStandingRow(
          name: opponent.name,
          record: standings.recordFor(opponent.dbIndex),
          current: opponent.dbIndex == selectedOpponent?.dbIndex,
        ),
  ];

  Widget _summaryContent(BuildContext context) {
    // Cornhole has no normal range - the score depends on the simulated
    // opponent - so the summary is the matchup card rather than the shared
    // compare-and-strip view. Level and daily goal still come from the same
    // service as everywhere else.
    final summary = const RoundSummaryService().build(
      stats: sessionStats,
      statsKey: 'cornhole${selectedOpponent!.dbIndex}',
      boxes: const [],
      stripTitle: '',
      roundPutts: playerHitsHistory.length * 2,
      levelKeyPrefix: 'cornhole',
      model: ScoreModel.none,
      date: sessionDate,
    );
    final standings = _shownStandings;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        // A single match makes no table worth reading - the card below
        // already says how it went.
        if (standings.matches > 1) ...[
          CornholeDayStandingsCard(rows: _standingRows(standings)),
          const VerticalGap.tiny(),
        ],
        CornholeMatchCard(insight: _matchInsight()),
        const VerticalGap.tiny(),
        SummaryMilestonesCard(
          level: summary.level,
          dailyGoal: summary.dailyGoal,
          gameKey: _game.key,
        ),
      ],
    );
  }

  @override
  void dispose() {
    _cardPageController.dispose();
    _opponentPageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    SizeConfig().init(context);
    final double screenWidth = MediaQuery.of(context).size.width;
    return PopScope(
      canPop: gameInit == 0,
      onPopInvokedWithResult: (didPop, result) {
        // If the route already popped, do nothing with context
        if (didPop) return;
        // Intercept back when a game is in progress and show exit dialog
        if (gameInit > 0) {
          showExitDialog(context);
        }
      },
      child: Scaffold(
        appBar: GameAppBar(
          gameInit: gameInit,
          gameIndex: 9,
          color: context.gameColors.cornhole,
          title: 'cornhole',
          updateTags: _updateTags,
          putts: gameInit * 2,
          summaryGuide: finished ? SummaryGuideKind.cornhole : null,
        ),
        body: !isDstChosen
            ? Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  AppText.heading2('Choose distance'),
                  DistanceChooser(
                    dst: choosableDst,
                    range: false,
                    crossAxisCount: 3,
                    itemCount: choosableDst.length,
                    press: chooseDst,
                  ),
                ],
              )
            : !isOpponentChosen
            ? Stack(
                children: [
                  animatedBg(),
                  Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        AppText.heading2('Choose opponent'),
                        SizedBox(height: context.appView.logicalWidth * 0.05),
                        Builder(
                          builder: (context) {
                            if (_pendingOpponentPageIndex != null) {
                              WidgetsBinding.instance.addPostFrameCallback((_) {
                                if (_opponentPageController.hasClients) {
                                  _opponentPageController.jumpToPage(
                                    _pendingOpponentPageIndex!,
                                  );
                                  _pendingOpponentPageIndex = null;
                                }
                              });
                            }
                            return const SizedBox.shrink();
                          },
                        ),
                        SizedBox(
                          height: 400,
                          child: PageView.builder(
                            itemCount: opponents.length,
                            controller: _opponentPageController,
                            onPageChanged: (index) {
                              setState(() {
                                selectedOpponent = opponents[index];
                              });
                            },
                            itemBuilder: (context, index) {
                              final o = opponents[index];
                              final isSelected = selectedOpponent == o;
                              return AnimatedContainer(
                                duration: const Duration(milliseconds: 200),
                                margin: EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: isSelected ? 0 : 16,
                                ),
                                decoration: BoxDecoration(
                                  color: o.color.withValues(
                                    alpha: isSelected ? 1 : 0.6,
                                  ),
                                  borderRadius: BorderRadius.circular(16),
                                  boxShadow: [
                                    if (isSelected)
                                      BoxShadow(
                                        color: context.gameColors.cornhole
                                            .withValues(alpha: 0.3),
                                        blurRadius: 12,
                                        offset: const Offset(0, 6),
                                      ),
                                  ],
                                ),
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Image.asset(
                                      o.image,
                                      height: 200,
                                      width: 200,
                                    ),
                                    const VerticalGap.medium(),
                                    Text(
                                      o.name,
                                      style: context.appText.heading2.copyWith(
                                        color: o.textColor,
                                      ),
                                      textAlign: TextAlign.center,
                                    ),
                                    const VerticalGap.small(),
                                    Text(
                                      'PDGA rating: ${o.rating}',
                                      style: context.appText.body.copyWith(
                                        color: o.textColor,
                                      ),
                                    ),
                                    Column(
                                      children: [
                                        Text(
                                          'Season avg. C1x: ${o.c1x.toStringAsFixed(0)}%',
                                          style: context.appText.body.copyWith(
                                            color: o.textColor,
                                          ),
                                        ),
                                        const VerticalGap.tiny(),
                                      ],
                                    ),
                                    const VerticalGap.small(),
                                    Padding(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8.0,
                                      ),
                                      child: Text(
                                        o.story,
                                        style: context.appText.bodySmall
                                            .copyWith(color: o.textColor),
                                        textAlign: TextAlign.center,
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            },
                          ),
                        ),
                        const VerticalGap.medium(),
                        AppButton.primary(
                          label: 'Start',
                          onPressed: selectedOpponent != null
                              ? () {
                                  final idx = opponents.indexWhere(
                                    (o) => o == selectedOpponent,
                                  );
                                  chooseOpponent(idx >= 0 ? idx : 0);
                                }
                              : null,
                        ),
                      ],
                    ),
                  ),
                ],
              )
            : finished
            ? GameSummaryPanel(
                header: SessionSummaryHero(
                  value: playerScore,
                  valueText: '$playerScore–$opponentScore',
                  hits: playerHitsHistory.fold(0, (a, b) => a + b),
                  putts: playerHitsHistory.length * 2,
                  valueCaption: playerScore > opponentScore
                      ? 'You beat ${selectedOpponent!.shortName.capitalize}'
                      : '${selectedOpponent!.shortName.capitalize} wins',
                  distanceLabel: chosenDst,
                  gameKey: _game.key,
                ),
                isLoading: _saving,
                onSave: _finishGame,
                onSaveAndShare: _saveAndShare,
                onSaveAndPlayAgain: _saveAndPlayAgain,
                onGoBack: _undo,
                summaryContent: _summaryContent(context),
              )
            : Stack(
                children: [
                  Column(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      SideProgressFrame(
                        playerScore: playerScore,
                        opponentScore: opponentScore,
                        playerColor: context.appColors.success,
                        opponentColor: context.appColors.errorMuted,
                        child: Column(
                          children: [
                            PuttFrom(
                              gameInit: gameInit,
                              finishedInit: finishedInit,
                              dst: chosenDst,
                              onlyOneDst: true,
                              putts: '2 putts',
                            ),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                BouncyScore(
                                  score: playerScore,
                                  style: context.appText.heading1
                                      .copyWith(
                                        color: context.appColors.onSecondary,
                                      )
                                      .copyWith(
                                        color:
                                            context.gameColors.cornholeAccent,
                                      ),
                                ),
                                Text(
                                  '  -  ',
                                  style: context.appText.heading1
                                      .copyWith(
                                        color: context.appColors.onSecondary,
                                      )
                                      .copyWith(
                                        color:
                                            context.gameColors.cornholeAccent,
                                      ),
                                ),
                                BouncyScore(
                                  score: opponentScore,
                                  style: context.appText.heading1
                                      .copyWith(
                                        color: context.appColors.onSecondary,
                                      )
                                      .copyWith(
                                        color:
                                            context.gameColors.cornholeAccent,
                                      ),
                                ),
                              ],
                            ),
                            const VerticalGap.tiny(),
                            AppText.bodySmall(
                              'You  vs  ${selectedOpponent?.shortName.capitalize ?? ''}',
                              fontWeight: FontWeight.bold,
                            ),
                            const VerticalGap.small(),
                            AppText.bodySmall(
                              finished
                                  ? (playerScore > opponentScore
                                        ? 'You win!'
                                        : 'You lose')
                                  : 'First to 11 wins (no ties)',
                              fontWeight: FontWeight.bold,
                            ),
                          ],
                        ),
                      ),
                      SizedBox(
                        height: MediaQuery.of(context).size.width * 0.5,
                        child: PageView.builder(
                          controller: _cardPageController,
                          clipBehavior: Clip.none,
                          padEnds: true,
                          allowImplicitScrolling: true,
                          itemCount: playerHitsHistory.length,
                          physics: const BouncingScrollPhysics(),
                          onPageChanged: (i) => _currentCardIndex = i,
                          itemBuilder: (context, index) {
                            return AnimatedBuilder(
                              animation: _cardPageController,
                              builder: (context, child) {
                                double pageValue;
                                if (_cardPageController.hasClients &&
                                    _cardPageController.page != null) {
                                  pageValue = _cardPageController.page!;
                                } else {
                                  pageValue = _currentCardIndex.toDouble();
                                }

                                final rel = (index - pageValue).abs();
                                final t = (1 - rel).clamp(0.0, 1.0);
                                double scale = 0.9 + 0.1 * t; // 0.9..1.0
                                double opacity = 0.6 + 0.4 * t; // 0.6..1.0

                                // gjør den aktive siden alltid helt tydelig
                                if (index == _currentCardIndex) {
                                  scale = 1.0;
                                  opacity = 1.0;
                                }

                                return Transform.scale(
                                  scale: scale,
                                  child: Opacity(
                                    opacity: opacity,
                                    child: child,
                                  ),
                                );
                              },
                              child: _buildSeqCard(
                                context,
                                index,
                                kAlwaysCompleteAnimation,
                                screenWidth,
                              ),
                            );
                          },
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.only(bottom: 12.0),
                        child: IgnorePointer(
                          ignoring: _isResolvingSet,
                          child: ScoreButtons(
                            gameInit: gameInit,
                            finishedInit: finishedInit,
                            crossAxisCount: 1,
                            childAspectRatio: 5,
                            itemCount: 1,
                            maxHits: '2',
                            isLoading: _saving,
                            setScore: _setScore,
                            goBack: _undo,
                            finishGame: _finishGame,
                            updateTags: _updateTags,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
      ),
    );
  }

  Widget animatedBg() {
    final base = selectedOpponent?.color ?? context.gameColors.cornhole;
    return TweenAnimationBuilder<Color?>(
      duration: const Duration(milliseconds: 400),
      tween: ColorTween(begin: base, end: base.withValues(alpha: 0)),
      builder: (_, color, _) => Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [color!, color.withValues(alpha: 1)],
          ),
        ),
      ),
    );
  }
}
