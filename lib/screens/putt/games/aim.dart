import 'dart:async';
import 'dart:math';

import 'package:dgputt/components/aim_point_dialog.dart';
import 'package:dgputt/components/error_snackbar.dart';
import 'package:dgputt/components/games/exit_dialog.dart';
import 'package:dgputt/components/games/game_appbar.dart';
import 'package:dgputt/components/games/game_summary_panel.dart';
import 'package:dgputt/components/games/share/share_card_data.dart';
import 'package:dgputt/components/games/share/share_sheet.dart';
import 'package:dgputt/components/games/summary/aim_insight_card.dart';
import 'package:dgputt/components/games/summary/summary_guide.dart';
import 'package:dgputt/components/hitpoint_picker_section.dart';
import 'package:dgputt/components/success_snackbar.dart';
import 'package:dgputt/design_system/app_button.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/horizontal_gap.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/models/round.dart';
import 'package:dgputt/models/round/basket_point.dart';
import 'package:dgputt/providers/aim_point_provider.dart';
import 'package:dgputt/providers/progress_provider.dart';
import 'package:dgputt/providers/setting_provider.dart';
import 'package:dgputt/screens/home/home.dart';
import 'package:dgputt/screens/putt/games/game_session_mixin.dart';
import 'package:dgputt/screens/round/views/round_page_view/components/scorecard/basket_overlay.dart';
import 'package:dgputt/services/data/aim_insight_service.dart';
import 'package:dgputt/services/data/aim_round_service.dart';
import 'package:dgputt/services/data/session_highlight_service.dart';
import 'package:dgputt/theme/size_config.dart';
import 'package:dgputt/utils/aim_scoring.dart';
import 'package:dgputt/utils/shot_stats.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:dgputt/models/game_identity.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

String _fmtDuration(Duration d) {
  final m = d.inMinutes;
  final s = d.inSeconds % 60;
  return '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
}

// ---------------------------------------------------------------------------
// Widget
// ---------------------------------------------------------------------------

class Aim extends StatefulWidget {
  const Aim({super.key});

  @override
  State<Aim> createState() => _AimState();
}

class _AimState extends State<Aim> with GameSessionMixin<Aim> {
  /// This game, as every surface it appears on refers to it.
  static const GameIdentity _game = GameIdentity.aim;

  // ── Setup ──────────────────────────────────────────────────────────────
  int minDstIndex = 1; // default 5m
  int maxDstIndex = 6; // default 10m
  bool fixedDistance = false; // single-distance mode
  static const int chosenPutts = 18;
  bool gameStarted = false;

  // ── Distance data ──────────────────────────────────────────────────────
  List<String?> dst = [];
  List<String?> allDst = [];
  List<String> _recentVariants = [];

  // ── Timing ─────────────────────────────────────────────────────────────
  DateTime? startTime;
  final List<DateTime> _puttTimestamps = [];
  Timer? _ticker;
  Duration _elapsed = Duration.zero;
  bool _paused = false;
  Duration _pausedElapsed = Duration.zero;
  Duration _pausedAtLastPutt = Duration.zero;
  DateTime? _pauseStart;

  // ── Current-putt hitpoint ──────────────────────────────────────────────
  Offset? _currentHitOffset;
  BasketPoint? _currentHitPoint;
  bool _markerIsHit = true; // green when in scoring zone; red outside
  bool _puttRestored = false; // true when undo has restored a hitpoint
  bool _animating = false; // true during the hold-before-advance delay

  // ── Per-putt stored data ───────────────────────────────────────────────
  final List<Offset?> _puttHitOffsets = [];
  final List<BasketPoint?> _puttHitPoints = [];
  final List<int> _puttResults =
      []; // 1=hit, 0=miss, parallel to _puttHitOffsets

  // ── Scoring ────────────────────────────────────────────────────────────
  int gameInit = 0;
  int score = 0;
  int hits = 0;
  int putts = 0;
  double percent = 0.0;
  List<int> hitsPerDst = List.filled(12, 0);
  List<int> puttsPerDst = List.filled(12, 0);
  final List<int> hitsPerRound = [];
  final List<int> puttsPerRound = [];
  final List<int> scorePerRound = [];
  List<String> chosenTags = [];
  bool finished = false;
  bool isLoading = false;
  String? roundDst;

  // ── Hit map filter ────────────────────────────────────────────────────
  int _hitMapFilter = 0; // 0=all, 1=hits, 2=misses

  // ── Personal best & historical averages ───────────────────────────────
  int? _pb;
  double? _avgScore;
  double? _avgPercent;
  double? _avgAccuracy;
  double? _avgPrecision;
  final AimRoundService _aimRoundService = AimRoundService();

  // ── Lifecycle ──────────────────────────────────────────────────────────

  @override
  void initState() {
    super.initState();
    loadSessionStats();
    _loadRecentVariants();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final settings = Provider.of<SettingsProvider>(context, listen: false);
    dst = settings.dst;
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  // ── PB fetch ───────────────────────────────────────────────────────────

  Future<void> _fetchAimSummary() async {
    final uid = FirebaseAuth.instance.currentUser!.uid;

    final summary = await _aimRoundService.fetchSummary(uid: uid);
    if (!mounted) return;
    setState(() {
      _pb = summary.pb;
      _avgScore = summary.avgScore;
      _avgPercent = summary.avgPercent;
      _avgAccuracy = summary.avgAccuracy;
      _avgPrecision = summary.avgPrecision;
    });
  }

  // ── Timer ──────────────────────────────────────────────────────────────

  void _startTicker() {
    _ticker?.cancel();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) {
        setState(() {
          _elapsed = _activeElapsed;
        });
      }
    });
  }

  void _togglePause() {
    setState(() {
      if (_paused) {
        _pausedElapsed += DateTime.now().difference(_pauseStart!);
        _pauseStart = null;
        _paused = false;
        _startTicker();
      } else {
        _ticker?.cancel();
        _pauseStart = DateTime.now();
        _paused = true;
      }
    });
  }

  Duration get _activeElapsed {
    final total = _paused
        ? _pauseStart!.difference(startTime!)
        : DateTime.now().difference(startTime!);
    return total - _pausedElapsed;
  }

  Duration get _lastPuttInterval {
    if (_puttTimestamps.isEmpty) return _elapsed;
    final now = _paused ? _pauseStart! : DateTime.now();
    final wallSinceLastPutt = now.difference(_puttTimestamps.last);
    final pausedSinceLastPutt = _pausedElapsed - _pausedAtLastPutt;
    return wallSinceLastPutt - pausedSinceLastPutt;
  }

  // ── Recent variants ────────────────────────────────────────────────────

  static const _recentVariantsKey = 'aim_recent_variants';

  Future<void> _loadRecentVariants() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _recentVariants = prefs.getStringList(_recentVariantsKey) ?? [];
    });
  }

  Future<void> _saveRecentVariant(String encoded) async {
    final updated = [
      encoded,
      ..._recentVariants.where((e) => e != encoded),
    ].take(5).toList();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_recentVariantsKey, updated);
    if (!mounted) return;
    setState(() => _recentVariants = updated);
  }

  String _encodedVariant() =>
      fixedDistance ? '$minDstIndex' : '${minDstIndex}x$maxDstIndex';

  /// Returns a display label for an encoded distance variant.
  String _variantLabel(String encoded) {
    if (!encoded.contains('x')) {
      final i = int.tryParse(encoded);
      if (i == null || i >= dst.length) return encoded;
      return dst[i] ?? encoded;
    }
    final parts = encoded.split('x');
    final min = int.tryParse(parts[0]);
    final max = int.tryParse(parts[1]);
    if (min == null || max == null || min >= dst.length || max >= dst.length) {
      return encoded;
    }
    return '${dst[min]}–${dst[max]}';
  }

  bool _variantValid(String encoded) {
    if (encoded.contains('x')) {
      final parts = encoded.split('x');
      final min = int.tryParse(parts[0]);
      final max = int.tryParse(parts[1]);
      return min != null && max != null && min < dst.length && max < dst.length;
    }
    final i = int.tryParse(encoded);
    return i != null && i < dst.length;
  }

  void _applyVariant(String encoded) {
    if (encoded.contains('x')) {
      final parts = encoded.split('x');
      final min = int.tryParse(parts[0]);
      final max = int.tryParse(parts[1]);
      if (min == null || max == null) return;
      setState(() {
        fixedDistance = false;
        minDstIndex = min;
        maxDstIndex = max;
      });
    } else {
      final i = int.tryParse(encoded);
      if (i == null) return;
      setState(() {
        fixedDistance = true;
        minDstIndex = i;
      });
    }
  }

  // ── Setup actions ──────────────────────────────────────────────────────

  void _buildGame() {
    final List<String?> generated;
    if (fixedDistance) {
      generated = List<String?>.filled(chosenPutts, dst[minDstIndex]);
    } else {
      final range = maxDstIndex - minDstIndex + 1;
      final rng = Random();
      generated = List<String?>.generate(
        chosenPutts,
        (_) => dst[minDstIndex + rng.nextInt(range)],
      );
    }
    allDst = generated;
    roundDst = allDst[0];
    _fetchAimSummary();
    _startPutting();
  }

  void _startPutting() {
    setState(() {
      startTime = DateTime.now();
      gameStarted = true;
    });
    _startTicker();
  }

  // ── Game actions ───────────────────────────────────────────────────────

  void _recordScore(int btnValue) {
    final dstIndex = dst.indexOf(allDst[gameInit]);
    final pts = btnValue == 1
        ? aimHitScore(dstIndex)
        : -aimMissPenalty(dstIndex);

    setState(() {
      hitsPerRound.add(btnValue);
      puttsPerRound.add(1);
      scorePerRound.add(pts);
      _puttTimestamps.add(DateTime.now());
      _pausedAtLastPutt = _pausedElapsed;
      _puttHitOffsets.add(_currentHitOffset);
      _puttHitPoints.add(_currentHitPoint);
      _puttResults.add(btnValue);
      _currentHitOffset = null;
      _currentHitPoint = null;
      _markerIsHit = true; // reset to green for next putt
      _puttRestored = false;

      score += pts;
      hits += btnValue;
      putts++;
      percent = hits / putts * 100;

      if (dstIndex >= 0) {
        hitsPerDst[dstIndex] += btnValue;
        puttsPerDst[dstIndex]++;
      }

      gameInit++;
      if (gameInit == allDst.length) {
        _ticker?.cancel();
        finished = true;
      } else {
        roundDst = allDst[gameInit];
      }
    });
  }

  /// True when the tap is inside the central scoring zone (col 5–9, row 3–7).
  bool _isInZone(BasketPoint point) =>
      point.x.index >= 4 &&
      point.x.index <= 8 &&
      point.y.index >= 2 &&
      point.y.index <= 6;

  Future<void> _onHitPressed() async {
    await _haptic();
    // In-zone tap = anticipated hit → 300 ms. Outside zone = surprise → 1 000 ms.
    final delay = _markerIsHit ? 300 : 1000;
    setState(() {
      _markerIsHit = true;
      _animating = true;
    }); // stay/go green
    await Future.delayed(Duration(milliseconds: delay));
    if (!mounted) return;
    _recordScore(1);
    if (mounted) setState(() => _animating = false);
  }

  Future<void> _onMissPressed() async {
    await _haptic();
    // Outside-zone tap = anticipated miss → 300 ms. In-zone = surprise → 1 000 ms.
    final delay = _markerIsHit ? 1000 : 300;
    setState(() {
      _markerIsHit = false;
      _animating = true;
    }); // flash red
    await Future.delayed(Duration(milliseconds: delay));
    if (!mounted) return;
    _recordScore(0);
    if (mounted) setState(() => _animating = false);
  }

  Future<void> _haptic() async {
    final settings = Provider.of<SettingsProvider>(context, listen: false);
    if (settings.vibrate == 'heavy') {
      await HapticFeedback.heavyImpact();
    } else if (settings.vibrate == 'light') {
      await HapticFeedback.lightImpact();
    }
  }

  void _goBack() {
    setState(() {
      if (_puttRestored) {
        // Second undo press: just clear the restored hitpoint
        _currentHitOffset = null;
        _currentHitPoint = null;
        _puttRestored = false;
        return;
      }

      if (gameInit == 0) return;

      if (finished) finished = false;

      gameInit--;
      roundDst = allDst[gameInit];

      final dstIndex = dst.indexOf(roundDst);
      if (dstIndex >= 0) {
        hitsPerDst[dstIndex] -= hitsPerRound[gameInit];
        puttsPerDst[dstIndex]--;
      }
      score -= scorePerRound.last;
      hits -= hitsPerRound.last;
      putts--;
      percent = putts > 0 ? hits / putts * 100 : 0;
      hitsPerRound.removeLast();
      puttsPerRound.removeLast();
      scorePerRound.removeLast();
      _puttTimestamps.removeLast();

      // Restore the hitpoint from the undone putt
      _currentHitOffset = _puttHitOffsets.last;
      _currentHitPoint = _puttHitPoints.last;
      _puttHitOffsets.removeLast();
      _puttHitPoints.removeLast();
      _puttResults.removeLast();
      _markerIsHit = true;
      _puttRestored = _currentHitOffset != null;
    });
  }

  void _updateTags(List<String>? tags) {
    setState(() => chosenTags = tags ?? []);
  }

  Future<void> _finishGame() => _saveAndFinish();

  Future<void> _saveAndShare() => _saveAndFinish(share: true);

  Future<void> _saveAndPlayAgain() => _saveAndFinish(playAgain: true);

  Future<void> _saveAndFinish({
    bool share = false,
    bool playAgain = false,
  }) async {
    setState(() => isLoading = true);

    final durations = <int>[];
    for (int i = 0; i < _puttTimestamps.length; i++) {
      final base = i == 0 ? startTime! : _puttTimestamps[i - 1];
      durations.add(_puttTimestamps[i].difference(base).inMilliseconds);
    }

    // Compute final accuracy & precision from all recorded hitpoints
    final aimPoint = Provider.of<AimPointProvider>(
      context,
      listen: false,
    ).aimPoint;
    final shots = _puttHitOffsets
        .whereType<Offset>()
        .map((o) => Shot(o.dx, o.dy))
        .toList();
    final finalAccuracy = (shots.isNotEmpty && aimPoint != null)
        ? ShotStats.accuracyScore(shots, aimPoint, 0.33)
        : null;
    final finalPrecision = shots.length >= 2
        ? ShotStats.precisionScore(shots, 0.33)
        : null;

    final newRound = Round(
      date: sessionDate,
      game: 'Aim',
      dst: fixedDistance ? '$minDstIndex' : '${minDstIndex}x$maxDstIndex',
      score: score,
      hits: hits,
      putts: chosenPutts,
      misses: chosenPutts - hits,
      percentHits: percent,
      hitsPerDst: hitsPerDst,
      puttsPerDst: puttsPerDst,
      hitsPerSequence: hitsPerRound,
      puttsPerSequence: puttsPerRound,
      tags: chosenTags,
      uid: FirebaseAuth.instance.currentUser!.uid,
      startTime: startTime,
      puttDurationsMs: durations,
      hitOffsetsX: _puttHitOffsets.map((o) => o?.dx).toList(),
      hitOffsetsY: _puttHitOffsets.map((o) => o?.dy).toList(),
      accuracy: finalAccuracy,
      precision: finalPrecision,
    );

    try {
      await _aimRoundService.saveAimRound(
        round: newRound,
        puttResults: _puttResults,
        allDst: allDst.cast<String>(),
        dstList: dst.cast<String>(),
      );
      await _saveRecentVariant(_encodedVariant());
      if (mounted) {
        context.read<ProgressProvider>().markAimPuttsStale();
      }
      if (!mounted) return;
      if (playAgain) {
        // Stay on the game screen: reset for another 18 putts with the same
        // setup and refresh the highlight baseline with the round just stored.
        showSuccessSnackbar('Success', 'Score saved', context);
        _playAgain();
        await prepareNextRound();
        return;
      }
      if (share) {
        await ShareSheet.forData(
          context,
          data: _shareData(
            accuracy: finalAccuracy ?? 0,
            precision: finalPrecision ?? 0,
          ),
        );
        if (!mounted) return;
      } else {
        showSuccessSnackbar('Success', 'Score saved', context);
      }
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(
          builder: (_) => const Home(btmNavBarIndex: 2, gameSaved: true),
        ),
        (route) => false,
      );
    } catch (e, st) {
      debugPrint('_finishGame error: $e\n$st');
      if (mounted) {
        setState(() => isLoading = false);
        showErrorSnackbar('Save failed', e.toString(), context);
      }
    }
  }

  ShareCardData _shareData({
    required double accuracy,
    required double precision,
  }) {
    final hitOffsets = <Offset>[];
    final missOffsets = <Offset>[];
    for (var index = 0; index < _puttHitOffsets.length; index++) {
      final offset = _puttHitOffsets[index];
      if (offset == null) continue;
      if (index < _puttResults.length && _puttResults[index] == 1) {
        hitOffsets.add(offset);
      } else {
        missOffsets.add(offset);
      }
    }

    return ShareCardData(
      gameKey: _game.key,
      title: _game.name,
      score: '$score',
      aimResult: ShareAimResult(
        score: score,
        accuracy: accuracy,
        precision: precision,
        hitOffsets: hitOffsets,
        missOffsets: missOffsets,
      ),
      stat: ShareStat('MADE', '${percent.round()}%'),
      secondaryStat: ShareStat('RANGE', _shareRange),
      flag: nationalityFlag,
      date: sessionDate,
      highlight: SessionHighlightService().describe(
        stats: sessionStats,
        game: _game.key,
        gameName: _game.name,
        statsKey: 'aim',
        value: score,
        flawless: putts > 0 && hits == putts,
        date: sessionDate,
      ),
    );
  }

  /// Reset the round for another 18 putts over the same distance setup. The
  /// distance draw is regenerated (that's the game) and the clock restarts, so
  /// the player lands straight back on the hitpoint screen for putt 1.
  void _playAgain() {
    _ticker?.cancel();
    setState(() {
      isLoading = false;
      finished = false;
      gameInit = 0;
      score = 0;
      hits = 0;
      putts = 0;
      percent = 0.0;
      hitsPerDst = List.filled(12, 0);
      puttsPerDst = List.filled(12, 0);
      hitsPerRound.clear();
      puttsPerRound.clear();
      scorePerRound.clear();
      _puttHitOffsets.clear();
      _puttHitPoints.clear();
      _puttResults.clear();
      _puttTimestamps.clear();
      _currentHitOffset = null;
      _currentHitPoint = null;
      _markerIsHit = true;
      _puttRestored = false;
      _animating = false;
      _hitMapFilter = 0;
      _elapsed = Duration.zero;
      _paused = false;
      _pausedElapsed = Duration.zero;
      _pausedAtLastPutt = Duration.zero;
      _pauseStart = null;
    });
    _buildGame();
  }

  String get _shareRange {
    final minDistance = dst[minDstIndex] ?? '';
    if (fixedDistance) return minDistance;
    final maxDistance = dst[maxDstIndex] ?? '';
    return '$minDistance-$maxDistance';
  }

  void _canPop(bool didPop) {
    if (!gameStarted) {
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (_) => const Home(btmNavBarIndex: 2)),
        (route) => false,
      );
    } else {
      showExitDialog(context);
    }
  }

  // ── Build ──────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    SizeConfig().init(context);
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        _canPop(didPop);
      },
      child: Scaffold(
        appBar: GameAppBar(
          gameInit: gameInit,
          gameIndex: 11,
          color: context.gameColors.aim,
          title: 'aim',
          updateTags: _updateTags,
          extraActions: [
            IconButton(
              icon: const Icon(Icons.center_focus_strong),
              tooltip: 'Edit aim point',
              onPressed: () {
                final aimProvider = Provider.of<AimPointProvider>(
                  context,
                  listen: false,
                );
                showDialog(
                  context: context,
                  builder: (_) => AimPointDialog(
                    provider: aimProvider,
                    initial: aimProvider.aimPoint,
                  ),
                );
              },
            ),
          ],
          summaryGuide: finished ? SummaryGuideKind.aim : null,
        ),
        body: !gameStarted ? _buildSetupScreen() : _buildGameScreen(),
      ),
    );
  }

  // ── Setup screen ───────────────────────────────────────────────────────

  Widget _buildSetupScreen() {
    return SingleChildScrollView(
      padding: context.appDimensions.paddingPage,
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              AppText.heading2('Distance'),
              ToggleButtons(
                isSelected: [!fixedDistance, fixedDistance],
                onPressed: (i) => setState(() => fixedDistance = i == 1),
                borderRadius: BorderRadius.circular(
                  context.appDimensions.radiusMedium,
                ),
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: AppText.label('Range'),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: AppText.label('Fixed'),
                  ),
                ],
              ),
            ],
          ),
          const VerticalGap.small(),
          if (fixedDistance)
            _buildDstStepper(
              label: 'Distance',
              index: minDstIndex,
              canDecrease: minDstIndex > 0,
              canIncrease: minDstIndex < dst.length - 1,
              onDecrease: () => setState(() => minDstIndex--),
              onIncrease: () => setState(() => minDstIndex++),
            )
          else ...[
            _buildDstStepper(
              label: 'Min distance',
              index: minDstIndex,
              canDecrease: minDstIndex > 0,
              canIncrease: minDstIndex < maxDstIndex - 1,
              onDecrease: () => setState(() => minDstIndex--),
              onIncrease: () => setState(() => minDstIndex++),
            ),
            const VerticalGap.small(),
            _buildDstStepper(
              label: 'Max distance',
              index: maxDstIndex,
              canDecrease: maxDstIndex > minDstIndex + 1,
              canIncrease: maxDstIndex < dst.length - 1,
              onDecrease: () => setState(() => maxDstIndex--),
              onIncrease: () => setState(() => maxDstIndex++),
            ),
          ],
          const VerticalGap.large(),
          SizedBox(
            width: double.infinity,
            child: AppButton.primary(
              label: 'Start Putting',
              onPressed: dst.isNotEmpty ? _buildGame : null,
              icon: Icons.play_arrow,
            ),
          ),
          ..._recentVariants
              .where(_variantValid)
              .map(
                (e) => Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: SizedBox(
                    width: double.infinity,
                    child: OutlinedButton(
                      onPressed: () => _applyVariant(e),
                      child: Text(
                        _variantLabel(e),
                        style: TextStyle(color: context.appColors.textPrimary),
                      ),
                    ),
                  ),
                ),
              ),
        ],
      ),
    );
  }

  Widget _buildDstStepper({
    required String label,
    required int index,
    required bool canDecrease,
    required bool canIncrease,
    required VoidCallback onDecrease,
    required VoidCallback onIncrease,
  }) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        SizedBox(
          width: 120,
          child: AppText.body(label, fontWeight: FontWeight.bold),
        ),
        Row(
          children: [
            IconButton(
              style: IconButton.styleFrom(
                foregroundColor: context.appColors.secondary,
              ),
              icon: const Icon(Icons.remove),
              onPressed: canDecrease ? onDecrease : null,
            ),
            Container(
              width: 72,
              alignment: Alignment.center,
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
              decoration: BoxDecoration(
                color: context.gameColors.aim.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(6),
              ),
              child: AppText.body(
                dst.isNotEmpty ? (dst[index] ?? '-') : '-',
                fontWeight: FontWeight.bold,
                color: context.gameColors.aim,
              ),
            ),
            IconButton(
              style: IconButton.styleFrom(
                foregroundColor: context.appColors.secondary,
              ),
              icon: const Icon(Icons.add),
              onPressed: canIncrease ? onIncrease : null,
            ),
          ],
        ),
      ],
    );
  }

  // ── Active game screen ─────────────────────────────────────────────────

  Widget _buildGameScreen() {
    final aimPoint = Provider.of<AimPointProvider>(context).aimPoint;

    final shots = _puttHitOffsets
        .whereType<Offset>()
        .map((o) => Shot(o.dx, o.dy))
        .toList();
    // Default 100% until data is available
    final accuracy = (shots.isNotEmpty && aimPoint != null)
        ? ShotStats.accuracyScore(shots, aimPoint, 0.33)
        : 100.0;
    final precision = shots.length >= 2
        ? ShotStats.precisionScore(shots, 0.33)
        : 100.0;

    return Column(
      children: [
        // ── Large distance header + live stats (hidden on finish screen) ──
        if (!finished) _buildDistanceHeader(),
        if (!finished) _buildStatsRow(accuracy, precision),
        Expanded(
          child: finished
              ? _buildFinishPanel(accuracy: accuracy, precision: precision)
              : SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Column(
                    children: [
                      const VerticalGap.small(),
                      HitpointPickerSection(
                        isHit: _markerIsHit,
                        selected: _currentHitOffset,
                        aimPoint: aimPoint,
                        showTitle: false,
                        onSelected: (result) => setState(() {
                          _currentHitOffset = result.offset;
                          _currentHitPoint = result.point;
                          _markerIsHit = _isInZone(result.point);
                          _puttRestored = false;
                        }),
                        onCleared: () => setState(() {
                          _currentHitOffset = null;
                          _currentHitPoint = null;
                          _puttRestored = false;
                        }),
                      ),
                      if (_currentHitOffset == null) ...[
                        const VerticalGap.small(),
                        AppText.bodySmall(
                          'Tap the basket to mark your point first',
                          color: context.appColors.textMuted,
                        ),
                      ],
                      const VerticalGap.small(),
                      _buildHitMissButtons(),
                      const VerticalGap.small(),
                    ],
                  ),
                ),
        ),
      ],
    );
  }

  /// Large distance + progress display replacing PuttFrom.
  Widget _buildDistanceHeader() {
    final current = gameInit < allDst.length ? allDst[gameInit] : null;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Column(
        children: [
          AppText.heading1(current ?? '', color: context.gameColors.aim),
          AppText.bodySmall(
            'Putt ${gameInit + 1} of $chosenPutts',
            color: context.appColors.textMuted,
          ),
        ],
      ),
    );
  }

  Widget _buildStatsRow(double accuracy, double precision) {
    final pbText = _pb != null ? '${_pb! >= 0 ? "+" : ""}$_pb' : '-';
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      child: Row(
        children: [
          _buildStatChip(
            'PTS',
            score >= 0 ? '+$score' : '$score',
            score >= 0 ? context.appColors.success : context.appColors.error,
          ),
          const HorizontalGap.small(),
          _buildStatChip('PB', pbText, context.appColors.textMuted),
          const HorizontalGap.small(),
          _buildStatChip(
            'HITS',
            putts > 0 ? '${percent.toStringAsFixed(0)}%' : '-',
            context.appColors.textPrimary,
          ),
          const HorizontalGap.small(),
          _buildStatChip(
            'ACC',
            '${accuracy.toStringAsFixed(0)}%',
            context.appColors.textPrimary,
          ),
          const HorizontalGap.small(),
          _buildStatChip(
            'PREC',
            '${precision.toStringAsFixed(0)}%',
            context.appColors.textPrimary,
          ),
          const Spacer(),
          GestureDetector(
            onTap: _togglePause,
            child: Icon(
              _paused ? Icons.play_arrow : Icons.pause,
              size: 20,
              color: context.gameColors.aim,
            ),
          ),
          const SizedBox(width: 4),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              AppText.bodySmall(
                _fmtDuration(_elapsed),
                fontWeight: FontWeight.bold,
                color: context.gameColors.aim,
              ),
              AppText.label('+${_fmtDuration(_lastPuttInterval)}'),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildStatChip(String label, String value, Color valueColor) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: context.appColors.surfaceMuted,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        children: [
          AppText.body(value, fontWeight: FontWeight.bold, color: valueColor),
          AppText.label(label),
        ],
      ),
    );
  }

  Widget _buildHitMissButtons() {
    final enabled = _currentHitOffset != null && !_animating && !_paused;

    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(4),
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: enabled
                        ? context.appColors.error
                        : context.appColors.error.withValues(alpha: 0.3),
                    minimumSize: const Size.fromHeight(64),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(
                        context.appDimensions.radiusButton,
                      ),
                    ),
                  ),
                  onPressed: enabled ? _onMissPressed : null,
                  child: AppText.heading2(
                    'MISS',
                    color: context.appColors.onError,
                  ),
                ),
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(4),
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: enabled
                        ? context.appColors.success
                        : context.appColors.success.withValues(alpha: 0.3),
                    minimumSize: const Size.fromHeight(64),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(
                        context.appDimensions.radiusButton,
                      ),
                    ),
                  ),
                  onPressed: enabled ? _onHitPressed : null,
                  child: AppText.heading2(
                    'HIT',
                    color: context.appColors.onSuccess,
                  ),
                ),
              ),
            ),
          ],
        ),
        AppButton.text(
          label: _puttRestored ? 'Clear point' : 'Undo last',
          onPressed: (gameInit > 0 || _puttRestored) && !_animating
              ? _goBack
              : null,
          icon: Icons.backspace,
          size: AppButtonSize.compact,
        ),
      ],
    );
  }

  // ── Finish panel ───────────────────────────────────────────────────────

  Widget _buildFinishPanel({
    required double accuracy,
    required double precision,
  }) {
    final aimPoint = Provider.of<AimPointProvider>(
      context,
      listen: false,
    ).aimPoint;
    final totalDuration = _puttTimestamps.isNotEmpty && startTime != null
        ? _puttTimestamps.last.difference(startTime!)
        : Duration.zero;
    final avgMs = _puttTimestamps.isNotEmpty
        ? (_puttTimestamps.last.difference(startTime!).inMilliseconds /
                  _puttTimestamps.length)
              .round()
        : 0;
    final avgDuration = Duration(milliseconds: avgMs);

    // Separate hit and miss offsets
    final hitOffsets = <Offset>[];
    final missOffsets = <Offset>[];
    for (int i = 0; i < _puttHitOffsets.length; i++) {
      final off = _puttHitOffsets[i];
      if (off == null) continue;
      if (i < _puttResults.length && _puttResults[i] == 1) {
        hitOffsets.add(off);
      } else {
        missOffsets.add(off);
      }
    }

    // Average hitpoint
    final allOffsets = [...hitOffsets, ...missOffsets];
    Offset? avgOffset;
    if (allOffsets.isNotEmpty) {
      final dx =
          allOffsets.map((o) => o.dx).reduce((a, b) => a + b) /
          allOffsets.length;
      final dy =
          allOffsets.map((o) => o.dy).reduce((a, b) => a + b) /
          allOffsets.length;
      avgOffset = Offset(dx, dy);
    }

    // Same pinned-actions panel every other game finishes on: the read of the
    // round scrolls, the save actions stay put.
    return GameSummaryPanel(
      isLoading: isLoading,
      onSave: _finishGame,
      onSaveAndShare: _saveAndShare,
      onSaveAndPlayAgain: _saveAndPlayAgain,
      onGoBack: _goBack,
      summaryContent: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.gps_fixed, size: 22, color: context.gameColors.aim),
              const HorizontalGap.small(),
              AppText.body('Round complete!', fontWeight: FontWeight.bold),
            ],
          ),
          const VerticalGap.small(),
          // ── Summary chips ──────────────────────────────────────────
          Wrap(
            spacing: 6,
            runSpacing: 6,
            alignment: WrapAlignment.center,
            children: [
              _buildFinishChipDelta(
                'SCORE',
                score >= 0 ? '+$score' : '$score',
                score >= 0
                    ? context.appColors.success
                    : context.appColors.error,
                current: score.toDouble(),
                average: _avgScore,
                higherIsBetter: true,
                deltaMode: 'points',
              ),
              _buildFinishChipDelta(
                'MAKES',
                '${percent.toStringAsFixed(0)}%',
                context.appColors.textPrimary,
                current: percent,
                average: _avgPercent,
                higherIsBetter: true,
              ),
              _buildFinishChip(
                'HITS',
                '$hits / $chosenPutts',
                context.appColors.textPrimary,
              ),
              _buildFinishChipDelta(
                'ACC',
                '${accuracy.toStringAsFixed(0)}%',
                context.appColors.textPrimary,
                current: accuracy,
                average: _avgAccuracy,
                higherIsBetter: true,
              ),
              _buildFinishChipDelta(
                'PREC',
                '${precision.toStringAsFixed(0)}%',
                context.appColors.textPrimary,
                current: precision,
                average: _avgPrecision,
                higherIsBetter: true,
              ),
              // PB only shown when this round matches or beats it
              if (_pb != null && score >= _pb!)
                _buildFinishChip(
                  score > _pb! ? 'NEW PB 🎉' : 'PB',
                  score >= 0 ? '+$score' : '$score',
                  context.appColors.success,
                ),
              _buildFinishChip(
                'TOTAL TIME',
                _fmtDuration(totalDuration),
                context.appColors.textPrimary,
              ),
              _buildTimeDeltaChip(
                'AVG / PUTT',
                avgDuration.inMilliseconds.toDouble(),
                null,
              ),
            ],
          ),
          const VerticalGap.small(),
          // ── The round's loudest pattern, as one claim ──────────────
          AimInsightCard(
            insight: const AimInsightService().build(
              shots: allOffsets,
              aimPoint: aimPoint,
              precision: precision,
              avgPrecision: _avgPrecision,
            ),
          ),
          const VerticalGap.small(),
          // ── Basket overlay ─────────────────────────────────────────
          if (hitOffsets.isNotEmpty || missOffsets.isNotEmpty) ...[
            ToggleButtons(
              isSelected: [
                _hitMapFilter == 0,
                _hitMapFilter == 1,
                _hitMapFilter == 2,
              ],
              onPressed: (i) => setState(() => _hitMapFilter = i),
              borderRadius: BorderRadius.circular(8),
              constraints: const BoxConstraints(minWidth: 64, minHeight: 32),
              children: [
                AppText.label('All'),
                AppText.label('Hits'),
                AppText.label('Misses'),
              ],
            ),
            const VerticalGap.small(),
            SizedBox(
              height: 300,
              child: BasketOverlay(
                hitOffsets: _hitMapFilter == 2 ? [] : hitOffsets,
                missOffsets: _hitMapFilter == 1 ? [] : missOffsets,
                grouped: false,
                showAverage: _hitMapFilter == 0 && avgOffset != null,
                aimPoint: aimPoint,
                showAimPoint: aimPoint != null,
              ),
            ),
            const VerticalGap.small(),
          ],
          // ── Per-distance table ─────────────────────────────────────
          // Under the map: the map is the round's picture, the table is the
          // detail you go looking for once you've seen it.
          ExpansionTile(
            title: AppText.body('Per distance', fontWeight: FontWeight.bold),
            tilePadding: EdgeInsets.zero,
            childrenPadding: EdgeInsets.zero,
            children: [_buildPerDistanceTable(aimPoint)],
          ),
        ],
      ),
    );
  }

  Widget _buildPerDistanceTable(Offset? aimPoint) {
    // Gather unique distances in order of appearance in dst list
    final uniqueDsts = dst.where((d) => allDst.contains(d)).toSet().toList()
      ..sort((a, b) => dst.indexOf(a).compareTo(dst.indexOf(b)));

    if (uniqueDsts.isEmpty) return const SizedBox.shrink();

    // Compute per-distance stats
    final cols = <Map<String, dynamic>>[];
    for (final d in uniqueDsts) {
      final indices = <int>[];
      for (int i = 0; i < allDst.length; i++) {
        if (allDst[i] == d) indices.add(i);
      }
      final dstIndex = dst.indexOf(d);
      final puttsN = indices.length;
      final hitsN = indices
          .where((i) => i < _puttResults.length && _puttResults[i] == 1)
          .length;
      final hitPct = puttsN > 0 ? hitsN / puttsN * 100 : 0.0;

      int scoreN = 0;
      for (final i in indices) {
        if (i >= _puttResults.length) continue;
        scoreN += _puttResults[i] == 1
            ? aimHitScore(dstIndex)
            : -aimMissPenalty(dstIndex);
      }

      final shots = indices
          .where(
            (i) => i < _puttHitOffsets.length && _puttHitOffsets[i] != null,
          )
          .map((i) => Shot(_puttHitOffsets[i]!.dx, _puttHitOffsets[i]!.dy))
          .toList();
      final acc = shots.isNotEmpty && aimPoint != null
          ? ShotStats.accuracyScore(shots, aimPoint, 0.33)
          : null;
      final prec = shots.length >= 2
          ? ShotStats.precisionScore(shots, 0.33)
          : null;

      // Average putt duration for this distance
      final durations = <int>[];
      for (final i in indices) {
        if (i >= _puttTimestamps.length) continue;
        final base = i == 0 ? startTime! : _puttTimestamps[i - 1];
        durations.add(_puttTimestamps[i].difference(base).inMilliseconds);
      }
      final avgMs = durations.isNotEmpty
          ? durations.reduce((a, b) => a + b) ~/ durations.length
          : null;

      cols.add({
        'label': d ?? '?',
        'putts': puttsN,
        'hits': hitsN,
        'hitPct': hitPct,
        'score': scoreN,
        'acc': acc,
        'prec': prec,
        'avgMs': avgMs,
      });
    }

    final rowLabels = ['Putts', 'Score', 'Hit%', 'Acc', 'Prec', 'Time'];
    const labelW = 44.0;
    const colW = 52.0;
    String fmt(Map<String, dynamic> col, String row) {
      switch (row) {
        case 'Putts':
          return '${col['putts']}';
        case 'Score':
          final s = col['score'] as int;
          return s >= 0 ? '+$s' : '$s';
        case 'Hit%':
          return '${(col['hitPct'] as double).toStringAsFixed(0)}%';
        case 'Acc':
          return col['acc'] != null
              ? '${(col['acc'] as double).toStringAsFixed(0)}%'
              : '-';
        case 'Prec':
          return col['prec'] != null
              ? '${(col['prec'] as double).toStringAsFixed(0)}%'
              : '-';
        case 'Time':
          return col['avgMs'] != null
              ? _fmtDuration(Duration(milliseconds: col['avgMs'] as int))
              : '-';
        default:
          return '';
      }
    }

    Color cellColor(Map<String, dynamic> col, String row) {
      if (row == 'Score') {
        final s = col['score'] as int;
        return s > 0
            ? context.appColors.success
            : s < 0
            ? context.appColors.error
            : context.appColors.textPrimary;
      }
      if (row == 'Hit%') {
        final p = col['hitPct'] as double;
        return p >= 70
            ? context.appColors.success
            : p >= 40
            ? context.appColors.textPrimary
            : context.appColors.error;
      }
      return context.appColors.textPrimary;
    }

    Widget cell(
      String text, {
      Color? color,
      FontWeight? fontWeight,
      bool header = false,
    }) {
      return SizedBox(
        width: header ? labelW : colW,
        child: AppText.label(
          text,
          textAlign: header ? TextAlign.left : TextAlign.center,
          color: color ?? context.appColors.textPrimary,
          fontWeight: fontWeight,
          overflow: TextOverflow.ellipsis,
        ),
      );
    }

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header row
          Row(
            children: [
              cell('', header: true),
              for (final col in cols)
                cell(
                  col['label'] as String,
                  color: context.gameColors.aim,
                  fontWeight: FontWeight.bold,
                ),
            ],
          ),
          const VerticalGap.tiny(),
          Divider(
            height: 1,
            color: context.appColors.textMuted.withValues(alpha: 0.3),
          ),
          const VerticalGap.tiny(),
          // Data rows
          for (final row in rowLabels) ...[
            Row(
              children: [
                cell(row, header: true, color: context.appColors.textMuted),
                for (final col in cols)
                  cell(fmt(col, row), color: cellColor(col, row)),
              ],
            ),
            const VerticalGap.tiny(),
          ],
        ],
      ),
    );
  }

  Widget _buildTimeDeltaChip(String label, double currentMs, double? avgMs) {
    final valueStr = _fmtDuration(Duration(milliseconds: currentMs.round()));
    String? deltaStr;
    if (avgMs != null && avgMs != 0) {
      final diff = ((currentMs - avgMs) / avgMs) * 100;
      final arrow = diff >= 0 ? '↑' : '↓';
      deltaStr = ' $arrow${diff.abs().toStringAsFixed(0)}%';
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: context.appColors.surfaceMuted,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              AppText.body(
                valueStr,
                fontWeight: FontWeight.bold,
                color: context.appColors.textPrimary,
              ),
              if (deltaStr != null)
                AppText.label(deltaStr, color: context.appColors.textMuted),
            ],
          ),
          AppText.label(label),
        ],
      ),
    );
  }

  Widget _buildFinishChip(String label, String value, Color valueColor) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: context.appColors.surfaceMuted,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        children: [
          AppText.body(value, fontWeight: FontWeight.bold, color: valueColor),
          AppText.label(label),
        ],
      ),
    );
  }

  /// Like [_buildFinishChip] but adds a ±% vs average sub-line when [average]
  /// is available. [higherIsBetter] controls whether a positive delta is green.
  /// [deltaMode] controls how the delta is displayed:
  /// - 'points': absolute difference (e.g. ↑3 pts) - for Score
  /// - 'pp': percentage-point difference (e.g. ↑5pp) - for %, Acc, Prec
  /// - 'percent': relative percentage (legacy default)
  Widget _buildFinishChipDelta(
    String label,
    String value,
    Color valueColor, {
    required double current,
    required double? average,
    required bool higherIsBetter,
    bool neutral = false,
    String deltaMode = 'pp',
  }) {
    String? deltaText;
    Color deltaColor = context.appColors.textMuted;

    if (average != null && average != 0) {
      final diff = current - average;
      final arrow = diff >= 0 ? '↑' : '↓';
      switch (deltaMode) {
        case 'points':
          deltaText = '$arrow${diff.abs().toStringAsFixed(0)} pts';
          break;
        case 'pp':
          deltaText = '$arrow${diff.abs().toStringAsFixed(0)}%';
          break;
        default:
          final pct = (diff / average.abs()) * 100;
          deltaText = '$arrow${pct.abs().toStringAsFixed(0)}%';
      }
      if (!neutral) {
        final isGood = higherIsBetter ? diff >= 0 : diff <= 0;
        deltaColor = isGood
            ? context.appColors.success
            : context.appColors.error;
      }
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: context.appColors.surfaceMuted,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        children: [
          AppText.body(value, fontWeight: FontWeight.bold, color: valueColor),
          AppText.label(label),
          if (deltaText != null) ...[
            const VerticalGap.tiny(),
            AppText.label(deltaText, color: deltaColor),
          ],
        ],
      ),
    );
  }
}
