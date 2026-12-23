import 'package:dgputt/components/error_snackbar.dart';
import 'package:dgputt/components/games/share/share_card_data.dart';
import 'package:dgputt/design_system/app_button.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/horizontal_gap.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/models/experiment.dart';
import 'package:dgputt/providers/putting_lab/putting_lab_provider.dart';
import 'package:dgputt/providers/setting_provider.dart';
import 'package:dgputt/screens/putting_lab/experiment_putt_screen.dart';
import 'package:dgputt/screens/putting_lab/experiment_setup_screen.dart';
import 'package:dgputt/screens/putting_lab/lab_share.dart';
import 'package:dgputt/screens/putting_lab/widgets/lab_option.dart';
import 'package:dgputt/screens/putting_lab/widgets/lab_widgets.dart';
import 'package:dgputt/screens/putting_lab/widgets/putting_lab_app_bar.dart';
import 'package:dgputt/screens/putting_lab/widgets/race_chart.dart';
import 'package:dgputt/services/putting_lab/experiment_result.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// Where an experiment stands, or its answer.
class ExperimentScreen extends StatefulWidget {
  const ExperimentScreen({
    super.key,
    required this.experimentId,
    this.afterSession = false,
  });

  final String experimentId;

  /// Opened from a session that has just ended and must be saved.
  final bool afterSession;

  @override
  State<ExperimentScreen> createState() => _ExperimentScreenState();
}

class _ExperimentScreenState extends State<ExperimentScreen>
    with SingleTickerProviderStateMixin {
  late final PuttingLabProvider _lab = context.read<PuttingLabProvider>();
  late final AnimationController _race = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2500),
    value: 1,
  );
  bool _notSaved = false;

  @override
  void initState() {
    super.initState();
    if (!widget.afterSession) return;
    _save();
    WidgetsBinding.instance.addPostFrameCallback((_) => _replay());
  }

  @override
  void dispose() {
    _race.dispose();
    super.dispose();
  }

  void _replay() {
    if (!mounted || MediaQuery.disableAnimationsOf(context)) return;
    _race.forward(from: 0);
  }

  Future<void> _save() async {
    if (_notSaved) setState(() => _notSaved = false);
    try {
      await _lab.finishSession(widget.experimentId);
    } catch (e) {
      debugPrint('Session not saved: $e');
      if (mounted) setState(() => _notSaved = true);
    }
  }

  void _putt() => Navigator.pushReplacement(
    context,
    MaterialPageRoute<void>(
      builder: (_) => ExperimentPuttScreen(experimentId: widget.experimentId),
    ),
  );

  /// Runs a change that must reach the database before the page goes on.
  Future<bool> _change(Future<void> change) async {
    try {
      await change;
      return mounted;
    } catch (e) {
      debugPrint('Experiment not changed: $e');
      if (mounted) {
        showErrorSnackbar(
          'Nothing was changed',
          'Check your connection and try again.',
          context,
        );
      }
      return false;
    }
  }

  Future<void> _runAgain(LabExperiment e) async {
    if (await _change(_lab.saveExperiment(e.nextRun()))) _putt();
  }

  Future<void> _reset(LabExperiment e, LabResult result) async {
    final bool? reset = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.appColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(context.appDimensions.radiusSheet),
        ),
      ),
      builder: (BuildContext sheet) => SafeArea(
        child: SingleChildScrollView(
          padding: sheet.appDimensions.paddingPage,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: sheet.appSpacing.verticalMd,
            children: [
              AppText.heading1('Start over?'),
              AppText.body(
                'The setup stays the same and the count goes back to zero. '
                'Your ${labCount(result.totalPutts, 'putt')} are kept as an '
                'earlier run.',
              ),
              AppButton.destructive(
                label: 'Reset experiment',
                onPressed: () => Navigator.pop(sheet, true),
              ),
              AppButton.text(
                label: 'Cancel',
                onPressed: () => Navigator.pop(sheet, false),
              ),
            ],
          ),
        ),
      ),
    );
    if (reset == true && mounted) await _runAgain(e);
  }

  Future<void> _delete(LabExperiment e) async {
    final bool? delete = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialog) => AlertDialog(
        title: AppText.heading2('Delete this experiment?'),
        content: AppText.body(
          'Its results are gone for good, earlier runs too.'
          '${e.countInProgress ? ' The putts stay in Progress.' : ''}',
        ),
        actions: [
          AppButton.text(
            label: 'Cancel',
            onPressed: () => Navigator.pop(dialog, false),
          ),
          AppButton.destructive(
            label: 'Delete',
            onPressed: () => Navigator.pop(dialog, true),
          ),
        ],
      ),
    );
    if (delete != true || !mounted) return;
    final NavigatorState navigator = Navigator.of(context);
    if (await _change(_lab.deleteExperiment(e.id))) navigator.pop();
  }

  void _share(LabExperiment e, LabResult result) {
    final int best = result.leader ?? 0;
    final bool won = result.verdict == LabVerdict.winner;
    ShareStat stat(int o) =>
        ShareStat(e.options[o].name.toUpperCase(), labPercent(result.rate(o)));
    shareFromLab(
      context,
      subject: e.title,
      score: won
          ? labPercent(result.rate(best))
          : labPercent(result.totalHits / result.totalPutts),
      headline: won
          ? '${e.options[best].name} is better'
          : 'No real difference',
      stat: stat(0),
      secondStat: stat(1),
      date: DateTime.fromMillisecondsSinceEpoch(e.current.last.finishedAt),
    );
  }

  @override
  Widget build(BuildContext context) {
    final LabExperiment? e = context.watch<PuttingLabProvider>().experiment(
      widget.experimentId,
    );
    // Just deleted, on its way out.
    if (e == null) return const Scaffold();
    final LabResult result = LabResult(e.current);
    final bool unopened = e.sealed && e.guess == null;
    final bool answered = result.verdict != LabVerdict.open;

    return Scaffold(
      appBar: PuttingLabAppBar(
        title: e.title,
        actions: [
          PopupMenuButton<VoidCallback>(
            icon: Icon(
              Icons.adaptive.more,
              color: context.appColors.textPrimary,
            ),
            color: context.appColors.surface,
            onSelected: (VoidCallback action) => action(),
            itemBuilder: (_) => [
              if (result.totalPutts > 0)
                PopupMenuItem(
                  value: () => _reset(e, result),
                  child: AppText.body('Reset experiment'),
                ),
              PopupMenuItem(
                value: () => _delete(e),
                child: AppText.body('Delete experiment'),
              ),
            ],
          ),
        ],
      ),
      body: SafeArea(
        child: unopened && answered
            ? _reveal(e, result)
            : LabPage(
                buttons: _buttons(e, result, unopened),
                children: [
                  _headline(e, result, unopened),
                  if (_notSaved) ...[
                    const VerticalGap.medium(),
                    AppText.body(
                      'The session is not saved yet. Check your connection.',
                      color: context.appColors.error,
                      textAlign: TextAlign.center,
                    ),
                    AppButton.text(label: 'Save again', onPressed: _save),
                  ],
                  if (result.totalPutts > 0) ...[
                    const VerticalGap.medium(),
                    if (unopened)
                      _SealedStats(experiment: e, result: result)
                    else ...[
                      _result(e, result),
                      if (e.distances.length > 1) ...[
                        const VerticalGap.medium(),
                        _ByDistance(experiment: e),
                      ],
                    ],
                  ],
                  if (e.run > 1) _EarlierRuns(experiment: e, sealed: unopened),
                ],
              ),
      ),
    );
  }

  List<Widget> _buttons(LabExperiment e, LabResult result, bool unopened) {
    final Widget again = AppButton.text(
      label: 'Run it again',
      icon: Icons.replay,
      onPressed: () => _runAgain(e),
    );
    return switch (result.verdict) {
      LabVerdict.open => [
        AppButton.primary(
          label: result.totalPutts == 0 ? 'Start putting' : 'Keep putting',
          onPressed: _putt,
        ),
        if (unopened && result.totalPutts > 0)
          AppButton.text(
            label: 'Show results now',
            icon: Icons.lock_open,
            onPressed: () =>
                _change(_lab.saveExperiment(e.copyWith(sealed: false))),
          ),
      ],
      LabVerdict.winner => [
        AppButton.primary(
          label: 'Share result',
          icon: Icons.ios_share,
          onPressed: () => _share(e, result),
        ),
        again,
      ],
      LabVerdict.noDifference => [
        AppButton.primary(
          label: 'Test something else',
          onPressed: () => Navigator.pushReplacement(
            context,
            MaterialPageRoute<void>(
              builder: (_) => const ExperimentSetupScreen(),
            ),
          ),
        ),
        AppButton.text(
          label: 'Share result',
          icon: Icons.ios_share,
          onPressed: () => _share(e, result),
        ),
        again,
      ],
    };
  }

  Widget _headline(LabExperiment e, LabResult result, bool unopened) {
    final Color lab = context.gameColors.puttingLab;
    final List<String> ladder = context.watch<SettingsProvider>().dst;
    final String more = 'About ${result.puttsLeft} more putts with each should';
    final int? leader = result.leader;

    if (result.totalPutts == 0) {
      return LabHeadline(
        icon: Icons.science,
        color: lab,
        title: 'Ready to start',
        body:
            'An answer often takes 100 to 400 putts with each. Take as many '
            'sessions as you like.',
      );
    }
    switch (result.verdict) {
      case LabVerdict.open:
        return LabHeadline(
          icon: unopened ? Icons.lock : Icons.hourglass_top,
          color: lab,
          title: unopened ? 'Results are sealed' : 'Not clear yet',
          body: unopened
              ? 'You will see who won when the answer is clear. $more do it.'
              : leader == null
              ? 'They are level so far. $more settle it.'
              : '${e.options[leader].name} is ahead, but it could still be '
                    'luck. $more settle it.',
          child: LabProgressBar(result.progress),
        );
      case LabVerdict.winner:
        final (int low, int high) = result.extraPer100;
        final String from = e.distances.length == 1
            ? 'From ${ladder[e.distances.single]}, expect'
            : 'Expect';
        return LabHeadline(
          icon: Icons.emoji_events,
          color: context.appColors.success,
          title: '${e.options[leader!].name} is better',
          body:
              '$from $low to $high more putts in per 100 than with '
              '${e.options[1 - leader].name}.${_guessed(e, leader)}',
        );
      case LabVerdict.noDifference:
        return LabHeadline(
          icon: Icons.drag_handle,
          color: context.appColors.info,
          title: 'No real difference',
          body:
              'If there is one, it is less than '
              '${(100 * LabResult.sameMargin).round()} putts per 100. Pick '
              'the ${e.parameter.noun} you like.'
              '${_guessed(e, LabExperiment.guessedNone)}',
        );
    }
  }

  String _guessed(LabExperiment e, int answer) => switch (e.guess) {
    null || -1 => '',
    final int guess when guess == answer => ' You guessed right!',
    LabExperiment.guessedNone => ' You guessed no difference.',
    final int guess => ' You guessed ${e.options[guess].name}.',
  };

  Widget _result(LabExperiment e, LabResult result) {
    final List<LabResult> race = LabResult.race(e.current);
    return LabCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: context.appSpacing.verticalSm,
        children: [
          for (int o = 0; o < 2; o++)
            Row(
              children: [
                LabOptionBadge(o),
                const HorizontalGap.small(),
                Expanded(
                  child: AppText.body(
                    e.options[o].name,
                    fontWeight: FontWeight.bold,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const HorizontalGap.small(),
                AppText.bodySmall('${result.hits[o]} / ${result.putts[o]}'),
                const HorizontalGap.medium(),
                AppText.heading2(labPercent(result.rate(o))),
              ],
            ),
          if (race.length > 1)
            RaceChart(
              race: race,
              names: [for (final LabOption o in e.options) o.name],
              shown: _race,
            ),
          Row(
            children: [
              Expanded(
                child: AppText.bodySmall(
                  '${e.order.label}, ${labCount(e.current.length, 'session')}',
                ),
              ),
              if (race.length > 1)
                AppButton.text(
                  label: 'Replay',
                  icon: Icons.replay,
                  size: AppButtonSize.compact,
                  onPressed: _replay,
                ),
            ],
          ),
        ],
      ),
    );
  }

  /// A sealed answer: guess first, then see it.
  Widget _reveal(LabExperiment e, LabResult result) {
    void open(int guess) {
      _change(_lab.saveExperiment(e.copyWith(guess: guess))).then((bool ok) {
        if (ok) _replay();
      });
    }

    return LabPage(
      buttons: [
        AppButton.outlined(
          label: 'No difference',
          onPressed: () => open(LabExperiment.guessedNone),
        ),
        AppButton.text(label: 'Just show me', onPressed: () => open(-1)),
      ],
      children: [
        LabHeadline(
          icon: Icons.science,
          color: context.gameColors.puttingLab,
          title: 'The answer is in',
          body:
              '${result.totalPutts} putts, '
              '${labCount(e.current.length, 'session')}. What is your guess?',
        ),
        const VerticalGap.medium(),
        Row(
          spacing: context.appSpacing.verticalSm,
          children: [
            for (int o = 0; o < 2; o++)
              Expanded(
                child: Material(
                  color: labOptionColor(context, o),
                  borderRadius: BorderRadius.circular(
                    context.appDimensions.radiusCard,
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: () => open(o),
                    child: Container(
                      height: 96,
                      alignment: Alignment.center,
                      padding: context.appDimensions.paddingCard,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: AppText.heading1(
                          e.options[o].name,
                          color: onLabOptionColor(context, o),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

/// What can be told without giving anything away.
class _SealedStats extends StatelessWidget {
  const _SealedStats({required this.experiment, required this.result});

  final LabExperiment experiment;
  final LabResult result;

  @override
  Widget build(BuildContext context) => LabCard(
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final (String value, String label) in [
          ('${result.totalPutts}', 'putts'),
          (labPercent(result.totalHits / result.totalPutts), 'hits in total'),
          ('${experiment.current.length}', 'sessions'),
        ])
          Expanded(
            child: Column(
              children: [
                FittedBox(child: AppText.heading1(value)),
                AppText.bodySmall(label, textAlign: TextAlign.center),
              ],
            ),
          ),
      ],
    ),
  );
}

class _ByDistance extends StatelessWidget {
  const _ByDistance({required this.experiment});

  final LabExperiment experiment;

  @override
  Widget build(BuildContext context) {
    final List<String> ladder = context.watch<SettingsProvider>().dst;
    return LabCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: context.appSpacing.verticalSm,
        children: [
          Row(
            children: [
              Expanded(
                child: AppText.body('By distance', fontWeight: FontWeight.bold),
              ),
              AppText.bodySmall('Trend, not proven'),
            ],
          ),
          for (final int d in experiment.distances) _row(d, ladder[d]),
        ],
      ),
    );
  }

  Widget _row(int distance, String label) {
    final LabResult at = LabResult([
      for (final LabSession s in experiment.current)
        s.copyWith(
          sets: [
            for (final LabSet set in s.sets)
              if (set.distanceIndex == distance) set,
          ],
        ),
    ]);
    return Row(
      children: [
        Expanded(child: AppText.body(label, fontWeight: FontWeight.w600)),
        for (int o = 0; o < 2; o++) ...[
          const HorizontalGap.medium(),
          LabOptionBadge(o, size: 20),
          const HorizontalGap.small(),
          AppText.body(at.putts[o] == 0 ? '-' : labPercent(at.rate(o))),
        ],
      ],
    );
  }
}

class _EarlierRuns extends StatelessWidget {
  const _EarlierRuns({required this.experiment, required this.sealed});

  final LabExperiment experiment;

  /// Old results would steer a sealed run just as well.
  final bool sealed;

  @override
  Widget build(BuildContext context) {
    final List<Widget> runs = [
      for (int run = experiment.run - 1; run > 0; run--)
        if (LabResult(experiment.sessionsOf(run)) case final LabResult r
            when r.totalPutts > 0)
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AppText.body(
                'Run $run${r.verdict == LabVerdict.open ? ', not finished' : ''}',
                fontWeight: FontWeight.w600,
              ),
              AppText.bodySmall(
                [
                  if (!sealed)
                    for (int o = 0; o < 2; o++)
                      '${experiment.options[o].name} ${labPercent(r.rate(o))}',
                  labCount(r.totalPutts, 'putt'),
                ].join(', '),
              ),
            ],
          ),
    ];
    if (runs.isEmpty) return const VerticalGap.small();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const VerticalGap.large(),
        AppText.heading2('Earlier runs'),
        const VerticalGap.small(),
        LabCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: context.appSpacing.verticalSm,
            children: runs,
          ),
        ),
      ],
    );
  }
}
