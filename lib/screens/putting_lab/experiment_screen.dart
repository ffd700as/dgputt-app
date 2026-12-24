import 'package:dgputt/components/error_snackbar.dart';
import 'package:dgputt/components/games/share/share_sheet.dart';
import 'package:dgputt/design_system/app_button.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/horizontal_gap.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/models/battle_entry.dart';
import 'package:dgputt/models/experiment.dart';
import 'package:dgputt/providers/profile_provider.dart';
import 'package:dgputt/providers/putting_lab/putting_lab_provider.dart';
import 'package:dgputt/providers/setting_provider.dart';
import 'package:dgputt/screens/putting_lab/experiment_putt_screen.dart';
import 'package:dgputt/screens/putting_lab/widgets/lab_option.dart';
import 'package:dgputt/screens/putting_lab/widgets/lab_share_card.dart';
import 'package:dgputt/screens/putting_lab/widgets/lab_widgets.dart';
import 'package:dgputt/screens/putting_lab/widgets/putting_lab_app_bar.dart';
import 'package:dgputt/screens/putting_lab/widgets/race_chart.dart';
import 'package:dgputt/services/countries/countries.dart';
import 'package:dgputt/services/putting_lab/experiment_result.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// Where an experiment stands, or its answer.
class ExperimentScreen extends StatefulWidget {
  const ExperimentScreen({
    super.key,
    required this.experimentId,
    this.afterSession = false,
    this.showResult = false,
  });

  final String experimentId;

  /// Opened from a session that has just ended and must be saved.
  final bool afterSession;

  /// Whether the player has asked for results that are hidden.
  final bool showResult;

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
    if (widget.showResult) {
      final LabExperiment? e = _lab.experiment(widget.experimentId);
      // With an answer there is a guess to make first.
      if (e != null &&
          e.isUnopened &&
          LabResult.of(e).verdict == LabVerdict.open) {
        WidgetsBinding.instance.addPostFrameCallback((_) => _open(e));
      }
    }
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

  /// Shows hidden results before there is an answer.
  void _open(LabExperiment e) => _change(
    _lab.saveExperiment(e.copyWith(guess: LabExperiment.openedWithoutGuess)),
  );

  /// Takes the answer back when the player had settled for it.
  Future<void> _puttMore(LabExperiment e) async {
    if (!e.finished ||
        await _change(_lab.saveExperiment(e.copyWith(finished: false)))) {
      _putt();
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

  /// `8m`, or `6m, 8m and 10m`.
  String _distances(LabExperiment e) {
    final List<String> ladder = context.read<SettingsProvider>().dst;
    final List<String> all = [for (final int d in e.distances) ladder[d]];
    return all.length == 1
        ? all.single
        : '${all.sublist(0, all.length - 1).join(', ')} and ${all.last}';
  }

  /// Nothing is shared until the player picks where to.
  void _share(LabExperiment e, LabResult result) {
    final bool same = result.verdict == LabVerdict.noDifference;
    final PuttingLabProvider lab = context.read<PuttingLabProvider>();
    final int putts = result.totalPutts;
    ShareSheet.forCard(
      context,
      card: LabShareCard(
        title: '${e.parameter.label} test',
        subtitle: same
            ? 'No real difference in $putts putts'
            : result.leader == null
            ? 'Level after $putts putts'
            : '${labChance(result.chances[result.leader!])} sure after '
                  '$putts putts',
        rows: [
          for (final int o in result.ranking)
            (
              entry:
                  lab.putter(e.options[o].putterId) ??
                  NamedEntry(labLetters[o], e.options[o].name),
              place: same
                  ? 1
                  : 1 +
                        result.chances
                            .where((double c) => c > result.chances[o] + 1e-9)
                            .length,
              part: result.rate(o),
              value: labPercent(result.rate(o)),
            ),
        ],
        date: DateTime.fromMillisecondsSinceEpoch(e.current.last.finishedAt),
        flag: getCountryFlag(context.read<ProfileProvider>().country ?? ''),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final LabExperiment? e = context.watch<PuttingLabProvider>().experiment(
      widget.experimentId,
    );
    // Just deleted, on its way out.
    if (e == null) return const Scaffold();
    final LabResult result = LabResult.of(e);
    final bool unopened = e.isUnopened;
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
                      _chances(e, result),
                      if (_raceCard(e) case final Widget race) ...[
                        const VerticalGap.medium(),
                        race,
                      ],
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
    if (e.finished || result.verdict != LabVerdict.open) {
      return [
        AppButton.primary(
          label: 'Share result',
          icon: Icons.ios_share,
          onPressed: () => _share(e, result),
        ),
        AppButton.text(
          label: 'Putt more',
          icon: Icons.replay,
          onPressed: () => _puttMore(e),
        ),
      ];
    }
    return [
      AppButton.primary(
        label: result.totalPutts == 0 ? 'Start putting' : 'Keep putting',
        onPressed: _putt,
      ),
      if (unopened && result.totalPutts > 0)
        AppButton.text(
          label: 'See result',
          icon: Icons.visibility,
          onPressed: () => _open(e),
        ),
      if (!unopened && result.hasAll)
        AppButton.outlined(
          label: 'Finish with this answer',
          icon: Icons.flag,
          onPressed: () =>
              _change(_lab.saveExperiment(e.copyWith(finished: true))),
        ),
    ];
  }

  Widget _headline(LabExperiment e, LabResult result, bool unopened) {
    final Color lab = context.gameColors.puttingLab;
    final String putts = labCount(result.totalPutts, 'putt');

    if (result.totalPutts == 0) {
      return LabHeadline(
        icon: Icons.science,
        color: lab,
        title: 'Ready to start',
        body:
            'Putt until you are satisfied with the answer. Take as many '
            'sessions as you like.',
      );
    }
    if (unopened) {
      return LabHeadline(
        icon: Icons.visibility_off,
        color: lab,
        title: 'Results are hidden',
        body:
            'About ${result.puttsLeft} more putts with each should give a '
            'clear answer. You can see the result before that.',
        child: LabProgressBar(result.progress),
      );
    }
    if (!result.hasAll) {
      return LabHeadline(
        icon: Icons.hourglass_top,
        color: lab,
        title: 'Just started',
        body: 'Putt with every option to see who is ahead.',
      );
    }
    if (result.verdict == LabVerdict.noDifference) {
      return LabHeadline(
        icon: Icons.drag_handle,
        color: context.appColors.info,
        title: 'No real difference',
        body:
            'If there is one, it is less than '
            '${(100 * LabResult.sameMargin).round()} putts per 100. Pick '
            'the ${e.parameter.noun} you like.'
            '${_guessed(e, e.guessedNone)}',
      );
    }
    final bool done = e.finished || result.verdict == LabVerdict.winner;
    final int? leader = result.leader;
    if (leader == null) {
      return LabHeadline(
        icon: Icons.drag_handle,
        color: done ? context.appColors.info : lab,
        title: done ? 'No clear best' : 'Level so far',
        body: 'The best ones have hit as many after $putts.',
      );
    }
    final String name = e.options[leader].name;
    final String sure =
        '${labChance(result.chances[leader])} sure after $putts';
    return done
        ? LabHeadline(
            icon: Icons.emoji_events,
            color: context.appColors.success,
            title: '$name is your best',
            body: '$sure from ${_distances(e)}.${_guessed(e, leader)}',
          )
        : LabHeadline(
            icon: Icons.hourglass_top,
            color: lab,
            title: '$name is ahead',
            body: '$sure. Another option could still turn out best.',
          );
  }

  String _guessed(LabExperiment e, int answer) {
    final int? guess = e.guess;
    if (guess == null || guess < 0) return '';
    if (guess == answer) return ' You guessed right!';
    return guess >= e.guessedNone
        ? ' You guessed no difference.'
        : ' You guessed ${e.options[guess].name}.';
  }

  /// Hits, and the chance of being the best, for every option.
  Widget _chances(LabExperiment e, LabResult result) {
    final double column = MediaQuery.textScalerOf(context)
        .scale(64)
        .clamp(64, 84);
    Widget right(Widget child) => SizedBox(
      width: column,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerRight,
        child: child,
      ),
    );
    return LabCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: AppText.label('Option')),
              right(AppText.label('Hits')),
              right(AppText.label('Chance')),
            ],
          ),
          for (final int o in result.ranking) ...[
            const VerticalGap.small(),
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
                right(
                  AppText.bodySmall('${result.hits[o]} / ${result.putts[o]}'),
                ),
                right(
                  AppText.body(
                    labChance(result.chances[o]),
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
            const VerticalGap.tiny(),
            ExcludeSemantics(
              child: LinearProgressIndicator(
                value: result.chances[o],
                minHeight: 8,
                color: labOptionColor(context, o),
                backgroundColor: context.appColors.textMuted.withValues(
                  alpha: 0.2,
                ),
                borderRadius: BorderRadius.circular(
                  context.appDimensions.radiusCard,
                ),
              ),
            ),
          ],
          const VerticalGap.medium(),
          AppText.bodySmall(
            'The bar is the chance of being your best option.',
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  /// How the hit rates have moved. Null with too few putts to draw.
  Widget? _raceCard(LabExperiment e) {
    final List<LabResult> race = LabResult.race(
      e.current,
      options: e.options.length,
    );
    if (race.length < 2) return null;
    return LabCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: context.appSpacing.verticalSm,
        children: [
          AppText.body('Hit rate so far', fontWeight: FontWeight.bold),
          RaceChart(
            race: race,
            names: [for (final LabOption o in e.options) o.name],
            shown: _race,
          ),
          Row(
            children: [
              Expanded(
                child: AppText.bodySmall(
                  '${e.allAtOnce ? 'All at once' : e.order.label}, '
                  '${labCount(e.current.length, 'session')}',
                ),
              ),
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

  /// A hidden answer: guess first, then see it.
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
          onPressed: () => open(e.guessedNone),
        ),
        AppButton.text(
          label: 'Just show me',
          onPressed: () => open(LabExperiment.openedWithoutGuess),
        ),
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
        GridView.extent(
          maxCrossAxisExtent: 260,
          childAspectRatio: 1.8,
          mainAxisSpacing: context.appSpacing.verticalSm,
          crossAxisSpacing: context.appSpacing.verticalSm,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          children: [
            for (int o = 0; o < e.options.length; o++)
              Material(
                color: labOptionColor(context, o),
                borderRadius: BorderRadius.circular(
                  context.appDimensions.radiusCard,
                ),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: () => open(o),
                  child: Container(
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
          for (final int d in experiment.distances) _row(context, d, ladder[d]),
        ],
      ),
    );
  }

  Widget _row(BuildContext context, int distance, String label) {
    final LabResult at = LabResult(options: experiment.options.length, [
      for (final LabSession s in experiment.current)
        s.copyWith(
          sets: [
            for (final LabSet set in s.sets)
              if (set.distanceIndex == distance) set,
          ],
        ),
    ]);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AppText.body(label, fontWeight: FontWeight.w600),
        const HorizontalGap.medium(),
        Expanded(
          child: Wrap(
            alignment: WrapAlignment.end,
            spacing: context.appSpacing.verticalMd,
            runSpacing: context.appSpacing.verticalXs,
            children: [
              for (int o = 0; o < at.options; o++)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    LabOptionBadge(o, size: 20),
                    const HorizontalGap.small(),
                    AppText.body(
                      at.putts[o] == 0 ? '-' : labPercent(at.rate(o)),
                    ),
                  ],
                ),
            ],
          ),
        ),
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
        if (LabResult(
              experiment.sessionsOf(run),
              options: experiment.options.length,
            )
            case final LabResult r when r.totalPutts > 0)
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
                    for (int o = 0; o < r.options; o++)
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
