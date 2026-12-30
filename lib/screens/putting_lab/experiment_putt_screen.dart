import 'package:dgputt/design_system/app_button.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/horizontal_gap.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/models/battle_entry.dart';
import 'package:dgputt/models/experiment.dart';
import 'package:dgputt/providers/putting_lab/putting_lab_provider.dart';
import 'package:dgputt/providers/setting_provider.dart';
import 'package:dgputt/screens/putting_lab/experiment_screen.dart';
import 'package:dgputt/screens/putting_lab/widgets/battle_row.dart';
import 'package:dgputt/screens/putting_lab/widgets/battle_standings.dart';
import 'package:dgputt/screens/putting_lab/widgets/lab_widgets.dart';
import 'package:dgputt/screens/putting_lab/widgets/putting_lab_app_bar.dart';
import 'package:dgputt/screens/putting_lab/widgets/set_widgets.dart';
import 'package:dgputt/services/putting_lab/distance_advice.dart';
import 'package:dgputt/services/putting_lab/experiment_result.dart';
import 'package:dgputt/services/putting_lab/round_taps.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// One session of an experiment: says what to putt with next and takes the
/// score. How the options are doing stays hidden when the player wants it to,
/// so it can't steer them.
class ExperimentPuttScreen extends StatefulWidget {
  const ExperimentPuttScreen({super.key, required this.experimentId});

  final String experimentId;

  @override
  State<ExperimentPuttScreen> createState() => _ExperimentPuttScreenState();
}

class _ExperimentPuttScreenState extends State<ExperimentPuttScreen>
    with SortLock {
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

  // All at once: putters by the letter of their option.

  late RoundTaps _taps = _firstTaps();

  /// The rounds of this session, as they were tapped.
  final List<RoundTaps> _past = [];

  RoundTaps _firstTaps() {
    final LabExperiment e = _lab.experiment(widget.experimentId)!;
    return _nextTaps(
      e,
      RoundTaps(
        labLetters.split('').take(e.options.length),
        puttsEach: e.puttsPerSet,
      ),
    );
  }

  RoundTaps _nextTaps(LabExperiment e, RoundTaps last) {
    final LabResult result = LabResult.of(e);
    return last.next(
      expectedRate: DistanceAdvice().expectedRate(e.distances.first),
      hits: result.totalHits,
      putts: result.totalPutts,
    );
  }

  void _saveRound(LabExperiment e, int distanceIndex) =>
      changeOrder(() => _order(e), () {
        _record([
          ..._session.sets,
          for (int o = 0; o < e.options.length; o++)
            (
              option: o,
              distanceIndex: distanceIndex,
              hits: _taps.hitsOf(labLetters[o]),
            ),
        ]);
        _past.add(_taps);
        _taps = _nextTaps(_lab.experiment(e.id)!, _taps);
      });

  void _undoRound(LabExperiment e) => changeOrder(() => _order(e), () {
    _record(_session.sets.sublist(0, _session.sets.length - e.options.length));
    _taps = _past.removeLast();
  });

  /// The options by letter, best first unless that is hidden.
  List<String> _order(LabExperiment e) {
    final LabExperiment now = _lab.experiment(e.id)!;
    final LabResult? result = now.sealed ? null : LabResult.of(now).fair;
    return [
      for (int i = 0; i < e.options.length; i++)
        labLetters[result?.ranking[i] ?? i],
    ];
  }

  static Map<String, RowScore> _scores(LabResult result) => {
    for (int o = 0; o < result.options; o++)
      labLetters[o]: (
        place: 1 + result.hits.where((int h) => h > result.hits[o]).length,
        hits: result.hits[o],
        part: result.rate(o),
      ),
  };

  /// [showResult] also opens results that are hidden.
  void _finish({bool showResult = false}) => Navigator.pushReplacement(
    context,
    MaterialPageRoute<void>(
      builder: (_) => ExperimentScreen(
        experimentId: widget.experimentId,
        afterSession: _session.sets.isNotEmpty,
        showResult: showResult,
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
    final int done = e.current.fold(
      0,
      (int sum, LabSession s) => sum + s.sets.length,
    );
    final int each = e.options.length;
    // Putters were once putted in sets too. Such a round is finished first.
    final bool allAtOnce = e.allAtOnce && done % each == 0;

    return PopScope(
      // Leaving is finishing: everything is already saved.
      canPop: false,
      onPopInvokedWithResult: (bool didPop, _) {
        if (!didPop) _finish();
      },
      child: Scaffold(
        appBar: PuttingLabAppBar(
          title: allAtOnce ? 'round ${done ~/ each + 1}' : e.title,
        ),
        body: allAtOnce
            ? _allAtOnce(e, result, e.plan(done).distanceIndex)
            : _setBySet(e, result, done),
      ),
    );
  }

  bool _justAnswered(LabExperiment e) => !_hadAnswer && _isClear(e);

  Widget _allAtOnce(LabExperiment e, LabResult result, int distanceIndex) {
    final String distance = context
        .watch<SettingsProvider>()
        .dst[distanceIndex];
    final LabResult? fair = e.sealed ? null : result.fair;
    return SafeArea(
      child: Padding(
        padding: context.appDimensions.paddingPage.copyWith(
          top: context.appSpacing.verticalMd,
          bottom: context.appSpacing.verticalSm,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: context.appSpacing.verticalSm,
          children: [
            Expanded(
              child: TapSheet(
                order: _order(e),
                entries: {
                  for (final (int o, LabOption option) in e.options.indexed)
                    labLetters[o]:
                        _lab.putter(option.putterId) ??
                        NamedEntry(labLetters[o], option.name),
                },
                scores: fair == null ? null : _scores(fair),
                taps: _taps,
                onTap: locked
                    ? null
                    : (String id) => setState(() => _taps = _taps.tapped(id)),
                onChoose: (BattleTap tap) {
                  if (!locked) setState(() => _taps = _taps.choose(tap));
                },
                note: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: context.appSpacing.verticalXs,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: AppText.bodySmall(
                            'Putt from $distance',
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const HorizontalGap.small(),
                        AppText.bodySmall(
                          '${labCount(result.totalPutts, 'putt')} so far',
                        ),
                      ],
                    ),
                    if (fair != null) _lead(e, fair),
                  ],
                ),
              ),
            ),
            if (_justAnswered(e)) const _ClearAnswer(),
            AppButton.primary(
              label: _taps.saveLabel,
              onPressed: () => _saveRound(e, distanceIndex),
            ),
            _links(
              hasResult: result.totalPutts > 0,
              undo: 'Undo round',
              onUndo: _past.isEmpty ? null : () => _undoRound(e),
            ),
          ],
        ),
      ),
    );
  }

  Widget _lead(LabExperiment e, LabResult result) =>
      AppText.bodySmall(switch (result.leader) {
        final int o =>
          '${e.options[o].name} is ahead, '
              '${labChance(result.chances[o])} sure',
        null => 'Level so far',
      }, fontWeight: FontWeight.bold);

  Widget _links({
    required bool hasResult,
    required String undo,
    required VoidCallback? onUndo,
  }) => Row(
    children: [
      Expanded(
        child: AppButton.text(
          label: undo,
          icon: Icons.undo,
          disabled: onUndo == null,
          onPressed: onUndo ?? () {},
        ),
      ),
      Expanded(
        child: AppButton.text(
          label: 'See result',
          icon: Icons.flag,
          disabled: !hasResult,
          onPressed: () => _finish(showResult: true),
        ),
      ),
    ],
  );

  Widget _setBySet(LabExperiment e, LabResult result, int done) {
    final ({int option, int distanceIndex}) next = e.plan(done);
    final String distance = context
        .watch<SettingsProvider>()
        .dst[next.distanceIndex];
    final bool byPutt = e.byPutt;
    final LabResult? fair = e.sealed ? null : result.fair;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: SingleChildScrollView(
            padding: context.appDimensions.paddingPage,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_justAnswered(e)) ...[
                  const _ClearAnswer(),
                  const VerticalGap.medium(),
                ],
                LabNext(
                  option: next.option,
                  name: e.options[next.option].name,
                  above: byPutt ? 'Next putt' : 'Set ${done + 1}. Next up',
                  below: '${labCount(e.puttsPerSet, 'putt')} from $distance',
                ),
                const VerticalGap.medium(),
                if (byPutt)
                  _dotRow(done, e)
                else if (!e.order.isRandom)
                  _Upcoming(experiment: e, from: done),
                const VerticalGap.medium(),
                if (fair != null) ...[
                  _lead(e, fair),
                  const VerticalGap.small(),
                  SetStandings(
                    title: 'After ${labCount(fair.totalPutts, 'putt')}',
                    puttsEach: fair.putts[0],
                    order: [for (final int o in fair.ranking) labLetters[o]],
                    names: {
                      for (final (int o, LabOption option) in e.options.indexed)
                        labLetters[o]: option.name,
                    },
                    scores: _scores(fair),
                  ),
                  const VerticalGap.small(),
                ],
                _progress(e, result),
                const VerticalGap.small(),
                _links(
                  hasResult: result.totalPutts > 0,
                  undo: byPutt ? 'Undo putt' : 'Undo set',
                  onUndo: _session.sets.isEmpty ? null : _undo,
                ),
              ],
            ),
          ),
        ),
        SetPad(putts: e.puttsPerSet, onHits: (int hits) => _add(next, hits)),
      ],
    );
  }

  Widget _progress(LabExperiment e, LabResult result) => Column(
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
      if (e.sealed)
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
}

/// Tells that there is an answer, but not which. The player can go on.
class _ClearAnswer extends StatelessWidget {
  const _ClearAnswer();

  @override
  Widget build(BuildContext context) {
    final Color color = context.gameColors.puttingLab;
    return LabCard(
      tint: color,
      child: Row(
        children: [
          Icon(Icons.science, color: color),
          const HorizontalGap.small(),
          Expanded(
            child: AppText.body(
              'You have a clear answer',
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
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
  Widget build(BuildContext context) => Row(
    spacing: context.appSpacing.verticalXs,
    children: [
      for (int i = from; i < from + 4; i++)
        Expanded(
          child: SetChip(
            option: experiment.plan(i).option,
            text: experiment.options[experiment.plan(i).option].name,
            isNow: i == from,
          ),
        ),
    ],
  );
}
