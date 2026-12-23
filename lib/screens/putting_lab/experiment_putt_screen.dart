import 'dart:math' as math;

import 'package:dgputt/components/games/score_buttons.dart';
import 'package:dgputt/design_system/app_button.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/horizontal_gap.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/models/experiment.dart';
import 'package:dgputt/providers/putting_lab/putting_lab_provider.dart';
import 'package:dgputt/providers/setting_provider.dart';
import 'package:dgputt/screens/putting_lab/experiment_screen.dart';
import 'package:dgputt/screens/putting_lab/widgets/lab_option.dart';
import 'package:dgputt/screens/putting_lab/widgets/lab_widgets.dart';
import 'package:dgputt/screens/putting_lab/widgets/putting_lab_app_bar.dart';
import 'package:dgputt/services/putting_lab/experiment_result.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// One session of an experiment: says what to putt with next and takes the
/// score. How the options are doing stays hidden, so it can't steer anyone.
class ExperimentPuttScreen extends StatefulWidget {
  const ExperimentPuttScreen({super.key, required this.experimentId});

  final String experimentId;

  @override
  State<ExperimentPuttScreen> createState() => _ExperimentPuttScreenState();
}

class _ExperimentPuttScreenState extends State<ExperimentPuttScreen> {
  late final PuttingLabProvider _lab = context.read<PuttingLabProvider>();
  late LabSession _session = _newSession();

  /// Whether there was an answer before this session. Then the player wants to
  /// putt more anyway, and nothing stops them.
  late final bool _hadAnswer = _isClear(_lab.experiment(widget.experimentId)!);

  static bool _isClear(LabExperiment e) =>
      LabResult.of(e).verdict != LabVerdict.open;

  /// By putt, the page shows this many at a time.
  static const int _dots = 5;

  LabSession _newSession() {
    final LabExperiment e = _lab.experiment(widget.experimentId)!;
    final int now = DateTime.now().millisecondsSinceEpoch;
    return LabSession(
      id: _lab.newKey(),
      run: e.run,
      startedAt: now,
      finishedAt: now,
      puttsPerSet: e.puttsPerSet,
      sets: const [],
    );
  }

  void _record(List<LabSet> sets) {
    _session = _session.copyWith(
      sets: sets,
      finishedAt: DateTime.now().millisecondsSinceEpoch,
    );
    _lab.recordSession(widget.experimentId, _session);
  }

  void _add(({int option, int distanceIndex}) at, int hits) => _record([
    ..._session.sets,
    (option: at.option, distanceIndex: at.distanceIndex, hits: hits),
  ]);

  void _undo() => _record(_session.sets.sublist(0, _session.sets.length - 1));

  void _finish() => Navigator.pushReplacement(
    context,
    MaterialPageRoute<void>(
      builder: (_) => ExperimentScreen(
        experimentId: widget.experimentId,
        afterSession: _session.sets.isNotEmpty,
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final LabExperiment? e = context.watch<PuttingLabProvider>().experiment(
      widget.experimentId,
    );
    if (e == null) return const Scaffold();
    final LabResult result = LabResult.of(e);
    final bool answered = !_hadAnswer && _isClear(e);
    final int done = e.current.fold(
      0,
      (int sum, LabSession s) => sum + s.sets.length,
    );
    final ({int option, int distanceIndex}) next = e.plan(done);
    final String distance = context
        .watch<SettingsProvider>()
        .dst[next.distanceIndex];
    final bool byPutt = e.byPutt;
    final EdgeInsets page = context.appDimensions.paddingPage;

    return PopScope(
      // Leaving is finishing: every set is already saved.
      canPop: false,
      onPopInvokedWithResult: (bool didPop, _) {
        if (!didPop) _finish();
      },
      child: Scaffold(
        appBar: PuttingLabAppBar(title: e.title),
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: SingleChildScrollView(
                padding: page,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (answered)
                      LabHeadline(
                        icon: Icons.science,
                        color: context.gameColors.puttingLab,
                        title: 'The answer is in',
                        body:
                            '${result.totalPutts} putts, '
                            '${labCount(e.current.length, 'session')}.',
                      )
                    else ...[
                      _Next(
                        option: next.option,
                        name: e.options[next.option].name,
                        above: byPutt
                            ? 'Next putt'
                            : e.parameter == LabParameter.putter
                            ? 'Set ${done + 1}. Putt with'
                            : 'Set ${done + 1}. Next up',
                        below:
                            '${labCount(e.puttsPerSet, 'putt')} from $distance',
                      ),
                      const VerticalGap.medium(),
                      if (byPutt)
                        _dotRow(done, e)
                      else if (!e.order.isRandom)
                        _Upcoming(experiment: e, from: done),
                      const VerticalGap.medium(),
                      _progress(result),
                    ],
                    const VerticalGap.small(),
                    Row(
                      children: [
                        Expanded(
                          child: AppButton.text(
                            label: byPutt ? 'Undo putt' : 'Undo set',
                            icon: Icons.undo,
                            disabled: _session.sets.isEmpty,
                            onPressed: _undo,
                          ),
                        ),
                        if (!answered)
                          Expanded(
                            child: AppButton.text(
                              label: 'Finish',
                              icon: Icons.flag,
                              disabled: _session.sets.isEmpty,
                              onPressed: _finish,
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            _pad(e, next, answered),
          ],
        ),
      ),
    );
  }

  Widget _progress(LabResult result) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: context.appSpacing.verticalSm,
    children: [
      Row(
        children: [
          Expanded(
            child: AppText.bodySmall(
              'On the way to an answer',
              fontWeight: FontWeight.bold,
            ),
          ),
          AppText.bodySmall('${labCount(result.totalPutts, 'putt')} so far'),
        ],
      ),
      LabProgressBar(result.progress),
      AppText.bodySmall("Scores stay hidden so they don't steer you."),
    ],
  );

  /// The latest putts of this session, in fives.
  Widget _dotRow(int done, LabExperiment e) {
    final colors = context.appColors;
    final List<LabSet> sets = _session.sets;
    final int first = sets.length - sets.length % _dots;
    return ExcludeSemantics(
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        spacing: context.appSpacing.verticalSm,
        children: [
          for (int i = first; i < first + _dots; i++)
            Container(
              width: 40,
              height: 40,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: i >= sets.length
                    ? null
                    : sets[i].hits > 0
                    ? colors.success
                    : colors.error,
                border: i < sets.length
                    ? null
                    : Border.all(
                        color: i == sets.length
                            ? colors.textPrimary
                            : colors.textMuted,
                        width: i == sets.length ? 3 : 2,
                      ),
              ),
              child: i < sets.length
                  ? Icon(
                      sets[i].hits > 0 ? Icons.check : Icons.close,
                      color: sets[i].hits > 0
                          ? colors.onSuccess
                          : colors.onError,
                    )
                  : FittedBox(child: AppText.bodySmall('${i + 1}')),
            ),
        ],
      ),
    );
  }

  Widget _pad(
    LabExperiment e,
    ({int option, int distanceIndex}) next,
    bool answered,
  ) {
    final colors = context.appColors;
    final int most = e.puttsPerSet;

    Widget key(int hits, Color color, Color onColor, double height) => SizedBox(
      height: height,
      child: ScoreButton(
        color: color,
        press: () => _add(next, hits),
        child: Semantics(
          label: '$hits made',
          excludeSemantics: true,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: AppText.heading2('$hits', color: onColor),
          ),
        ),
      ),
    );
    Widget putt(String label, IconData icon, int hits, Color c, Color on) =>
        Expanded(
          child: SizedBox(
            height: 128,
            child: ScoreButton(
              color: c,
              press: () => _add(next, hits),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(icon, size: 44, color: on),
                    AppText.heading2(label, color: on),
                  ],
                ),
              ),
            ),
          ),
        );

    // Everything between none and all, in rows of at most five.
    final List<int> between = [for (int i = 1; i < most; i++) i];
    final int perRow = between.length <= 5 ? 5 : (between.length / 2).ceil();

    return Material(
      color: colors.surface,
      borderRadius: BorderRadius.vertical(
        top: Radius.circular(context.appDimensions.radiusSheet),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: EdgeInsets.all(context.appSpacing.verticalSm),
          child: answered
              ? AppButton.primary(
                  label: 'See the answer',
                  icon: Icons.science,
                  width: double.infinity,
                  onPressed: _finish,
                )
              : e.byPutt
              ? Row(
                  children: [
                    putt(
                      'Missed',
                      Icons.close,
                      0,
                      colors.error,
                      colors.onError,
                    ),
                    putt(
                      'Made',
                      Icons.check,
                      1,
                      colors.success,
                      colors.onSuccess,
                    ),
                  ],
                )
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    AppText.bodySmall(
                      'How many went in?',
                      fontWeight: FontWeight.bold,
                      textAlign: TextAlign.center,
                    ),
                    const VerticalGap.tiny(),
                    key(0, colors.error, colors.onError, 56),
                    for (int i = 0; i < between.length; i += perRow)
                      Row(
                        children: [
                          for (final int hits in between.sublist(
                            i,
                            math.min(i + perRow, between.length),
                          ))
                            Expanded(
                              child: key(
                                hits,
                                colors.successMuted,
                                colors.textPrimary,
                                between.length > perRow ? 60 : 80,
                              ),
                            ),
                        ],
                      ),
                    key(most, colors.success, colors.onSuccess, 68),
                  ],
                ),
        ),
      ),
    );
  }
}

/// What to putt with now, readable from the putting spot.
class _Next extends StatelessWidget {
  const _Next({
    required this.option,
    required this.name,
    required this.above,
    required this.below,
  });

  final int option;
  final String name;
  final String above;
  final String below;

  @override
  Widget build(BuildContext context) {
    final Color on = onLabOptionColor(context, option);
    return Semantics(
      liveRegion: true,
      child: AnimatedContainer(
        duration: context.appSpacing.animationDuration,
        padding: context.appDimensions.paddingCard,
        decoration: BoxDecoration(
          color: labOptionColor(context, option),
          borderRadius: BorderRadius.circular(context.appDimensions.radiusCard),
        ),
        child: Column(
          children: [
            AppText.body(above, color: on),
            SizedBox(
              height: 80,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  name,
                  style: context.appText.heading1.copyWith(
                    fontSize: 64,
                    color: on,
                  ),
                ),
              ),
            ),
            AppText.body(below, color: on, fontWeight: FontWeight.bold),
          ],
        ),
      ),
    );
  }
}

/// This set and the three after it.
class _Upcoming extends StatelessWidget {
  const _Upcoming({required this.experiment, required this.from});

  final LabExperiment experiment;
  final int from;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return Row(
      spacing: context.appSpacing.verticalXs,
      children: [
        for (int i = from; i < from + 4; i++)
          Expanded(
            child: Container(
              padding: EdgeInsets.all(context.appSpacing.verticalSm),
              decoration: BoxDecoration(
                color: colors.surface,
                borderRadius: BorderRadius.circular(
                  context.appDimensions.radiusMedium,
                ),
                border: Border.all(
                  color: i == from ? colors.textPrimary : colors.surface,
                  width: 2,
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  LabOptionBadge(experiment.plan(i).option, size: 20),
                  const HorizontalGap.tiny(),
                  Flexible(
                    child: AppText.label(
                      experiment.options[experiment.plan(i).option].name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
