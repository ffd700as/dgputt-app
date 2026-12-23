import 'dart:async';

import 'package:dgputt/components/error_snackbar.dart';
import 'package:dgputt/design_system/app_button.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/horizontal_gap.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/models/experiment.dart';
import 'package:dgputt/models/putter.dart';
import 'package:dgputt/providers/putting_lab/putter_battle_setup_provider.dart';
import 'package:dgputt/providers/putting_lab/putter_picker.dart';
import 'package:dgputt/providers/putting_lab/putting_lab_provider.dart';
import 'package:dgputt/providers/setting_provider.dart';
import 'package:dgputt/screens/compete/matches/widgets/match_setup_widgets.dart';
import 'package:dgputt/screens/putting_lab/battle_screen.dart';
import 'package:dgputt/screens/putting_lab/pick_putters_screen.dart';
import 'package:dgputt/screens/putting_lab/experiment_putt_screen.dart';
import 'package:dgputt/screens/putting_lab/order_screen.dart';
import 'package:dgputt/screens/putting_lab/widgets/battle_setup.dart';
import 'package:dgputt/screens/putting_lab/widgets/distance_advice_row.dart';
import 'package:dgputt/screens/putting_lab/widgets/lab_option.dart';
import 'package:dgputt/screens/putting_lab/widgets/lab_widgets.dart';
import 'package:dgputt/screens/putting_lab/widgets/putting_lab_app_bar.dart';
import 'package:dgputt/services/putting_lab/distance_advice.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// What the player can set up: a comparison of two, or a putter battle when
/// there is no parameter.
typedef _Kind = ({LabParameter? parameter});

/// Sets up an experiment: what to compare, from where and in which order. Or
/// the kind with more than two putters, a battle.
class ExperimentSetupScreen extends StatefulWidget {
  const ExperimentSetupScreen({
    super.key,
    this.parameter = LabParameter.putter,
    this.battle = false,
    this.putterIds = const [],
    this.distanceIndex,
  });

  final LabParameter parameter;

  /// Starts as a putter battle.
  final bool battle;

  /// The putters to start with, else the player's first two.
  final List<String> putterIds;

  /// Where to start, else the recommended distance.
  final int? distanceIndex;

  @override
  State<ExperimentSetupScreen> createState() => _ExperimentSetupScreenState();
}

class _ExperimentSetupScreenState extends State<ExperimentSetupScreen> {
  static const int _longestName = 24;

  late LabParameter _parameter = widget.parameter;
  late bool _isBattle = widget.battle;
  late final PutterBattleSetupProvider _battle;
  late final List<String?> _putterIds = [
    for (int i = 0; i < 2; i++) widget.putterIds.elementAtOrNull(i),
  ];
  late final List<String?> _choices = _parameter.choices.take(2).toList();
  late final List<TextEditingController> _typed = [
    for (int i = 0; i < 2; i++)
      TextEditingController(text: _parameter.suggestions.elementAtOrNull(i)),
  ];

  /// 8 m, until there is a recommendation.
  late final List<int> _distances = [widget.distanceIndex ?? 4];
  late bool _distanceChosen = widget.distanceIndex != null;
  DistanceAdvice? _advice;

  /// Null until the player picks a number, as what suits depends on the
  /// parameter.
  int? _chosenPuttsPerSet;
  int get _puttsPerSet =>
      _chosenPuttsPerSet ?? LabExperiment.usualPuttsPerSet(_parameter);

  LabOrder _order = LabOrder.balancedSets;
  bool _sealed = false;
  bool _countInProgress = true;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _battle = PutterBattleSetupProvider(lab: context.read());
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      final PuttingLabProvider lab = context.read<PuttingLabProvider>();
      unawaited(_advise(lab));
      if (!lab.loaded) await lab.load();
      if (mounted) setState(() => _suggestPutters(lab));
    });
  }

  @override
  void dispose() {
    _battle.dispose();
    for (final TextEditingController c in _typed) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _advise(PuttingLabProvider lab) async {
    final DistanceAdvice advice = await lab.adviseDistance();
    if (!mounted) return;
    _battle.recommend(advice);
    setState(() {
      _advice = advice;
      if (!_distanceChosen) _distances[0] = advice.best;
    });
  }

  void _suggestPutters(PuttingLabProvider lab) {
    final List<String> free = [
      for (final Putter p in lab.putters)
        if (!_putterIds.contains(p.id)) p.id,
    ];
    for (int i = 0; i < 2; i++) {
      if (_putterIds[i] == null && free.isNotEmpty) {
        _putterIds[i] = free.removeAt(0);
      }
    }
  }

  void _setKind(_Kind kind) => setState(() {
    final LabParameter? parameter = kind.parameter;
    _isBattle = parameter == null;
    // Going to a battle and back leaves the options as they were.
    if (parameter == null || parameter == _parameter) return;
    _parameter = parameter;
    _choices
      ..clear()
      ..addAll(parameter.choices.take(2));
    for (int i = 0; i < 2; i++) {
      _typed[i].text = parameter.suggestions.elementAtOrNull(i) ?? '';
    }
  });

  /// What is compared. Null until there are two different options.
  List<LabOption>? _options(PuttingLabProvider lab) {
    if (_parameter == LabParameter.putter) {
      final Putter? a = lab.putter(_putterIds[0]);
      final Putter? b = lab.putter(_putterIds[1]);
      if (a == null || b == null || a.id == b.id) return null;
      // The mold is enough, unless both are the same.
      final bool same = a.shortName == b.shortName;
      return [
        for (final Putter p in [a, b])
          LabOption(same ? p.fullName : p.shortName, putterId: p.id),
      ];
    }
    final List<String?> names = _parameter.isTyped
        ? [for (final TextEditingController c in _typed) c.text.trim()]
        : _choices;
    final String a = names[0] ?? '';
    final String b = names[1] ?? '';
    if (a.isEmpty || b.isEmpty || a.toLowerCase() == b.toLowerCase()) {
      return null;
    }
    return [LabOption(a), LabOption(b)];
  }

  Future<void> _start(PuttingLabProvider lab, List<LabOption> options) async {
    setState(() => _saving = true);
    final LabExperiment experiment = LabExperiment(
      id: lab.newKey(),
      parameter: _parameter,
      options: options,
      distances: [..._distances]..sort(),
      puttsPerSet: _puttsPerSet,
      order: _order,
      createdAt: DateTime.now().millisecondsSinceEpoch,
      sealed: _sealed,
      countInProgress: _countInProgress,
    );
    try {
      await lab.saveExperiment(experiment);
      if (!mounted) return;
      Navigator.pushReplacement(
        context,
        MaterialPageRoute<void>(
          builder: (_) => ExperimentPuttScreen(experimentId: experiment.id),
        ),
      );
    } catch (e) {
      debugPrint('Experiment not saved: $e');
      if (!mounted) return;
      setState(() => _saving = false);
      showErrorSnackbar(
        'Experiment not saved',
        'Check your connection and try again.',
        context,
      );
    }
  }

  void _startBattle(PuttingLabProvider lab) {
    final List<Putter> putters = _battle.selected;
    // Leaving the battle goes back to Putting Lab, not to its setup.
    Navigator.pushReplacement(
      context,
      MaterialPageRoute<void>(
        builder: (_) => BattleScreen(
          battle: _battle.newBattle(),
          entries: {for (final Putter p in putters) p.id: p},
          service: lab.service,
        ),
      ),
    );
  }

  Future<void> _pickPutters(PuttingLabProvider lab) async {
    final PutterPairPicker picker = PutterPairPicker(
      lab: lab,
      picked: _putterIds.nonNulls.toSet(),
    );
    await Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => PickPuttersScreen(picker: picker),
      ),
    );
    if (!mounted) return;
    setState(() {
      for (int i = 0; i < 2; i++) {
        _putterIds[i] = picker.picked.elementAtOrNull(i);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final PuttingLabProvider lab = context.watch<PuttingLabProvider>();
    return Scaffold(
      appBar: PuttingLabAppBar(title: 'new experiment', showInfo: _isBattle),
      body: SafeArea(
        child: lab.loaded
            ? _isBattle
                  ? ListenableBuilder(
                      listenable: _battle,
                      builder: (_, _) => _battlePage(lab),
                    )
                  : _comparisonPage(lab)
            : lab.failed
            ? LabLoadFailed(what: 'your putters', onRetry: lab.load)
            : const Center(child: CircularProgressIndicator.adaptive()),
      ),
    );
  }

  Widget _comparisonPage(PuttingLabProvider lab) {
    final List<LabOption>? options = _options(lab);
    return LabPage(
      buttons: [
        AppButton.primary(
          label: 'Start putting',
          isLoading: _saving,
          disabled: options == null,
          onPressed: () => _start(lab, options!),
        ),
      ],
      children: [
        _what(lab, options),
        const VerticalGap.medium(),
        _settings(),
        const VerticalGap.medium(),
        _switches(),
      ],
    );
  }

  Widget _battlePage(PuttingLabProvider lab) => LabPage(
    buttons: [
      AppButton.primary(
        label: 'Start the battle',
        disabled: !_battle.canStart,
        onPressed: () => _startBattle(lab),
      ),
    ],
    children: [
      MatchSetupCard(
        children: [
          ..._kindPicker(),
          const VerticalGap.medium(),
          BattlePutters(setup: _battle),
        ],
      ),
      const VerticalGap.medium(),
      BattleSettings(setup: _battle),
    ],
  );

  List<Widget> _kindPicker() => [
    const MatchSetupHeading('What are you testing?'),
    const VerticalGap.small(),
    LabPulldown<_Kind>(
      label: 'Type',
      values: [
        const (parameter: LabParameter.putter),
        const (parameter: null),
        for (final LabParameter p in LabParameter.values)
          if (p != LabParameter.putter) (parameter: p),
      ],
      selected: (parameter: _isBattle ? null : _parameter),
      labelOf: (_Kind kind) => switch (kind.parameter) {
        null => 'Putter battle',
        LabParameter.putter => 'Two putters',
        final LabParameter p => p.label,
      },
      onSelected: _setKind,
    ),
  ];

  Widget _what(PuttingLabProvider lab, List<LabOption>? options) =>
      MatchSetupCard(
        children: [
          ..._kindPicker(),
          const VerticalGap.medium(),
          const MatchSetupHeading('Compare'),
          for (int i = 0; i < 2; i++) ...[
            const VerticalGap.small(),
            _option(lab, i),
          ],
          if (_parameter == LabParameter.putter)
            AppButton.text(
              label: 'Add a putter',
              icon: Icons.add,
              onPressed: () => _pickPutters(lab),
            ),
          if (options == null) ...[
            const VerticalGap.small(),
            AppText.bodySmall('Pick two different options to compare.'),
          ],
        ],
      );

  Widget _option(PuttingLabProvider lab, int i) {
    if (_parameter == LabParameter.putter) {
      return LabPulldown<String>(
        label: 'Option',
        leading: LabOptionBadge(i),
        values: [for (final Putter p in lab.putters) p.id],
        selected: _putterIds[i],
        labelOf: (String id) => lab.putter(id)?.shortName ?? '',
        secondLineOf: (String id) => lab.putter(id)?.secondLine ?? '',
        onSelected: (String id) => setState(() => _putterIds[i] = id),
      );
    }
    if (!_parameter.isTyped) {
      return LabPulldown<String>(
        label: 'Option',
        leading: LabOptionBadge(i),
        values: lab.choicesFor(_parameter),
        selected: _choices[i],
        labelOf: (String name) => name,
        onSelected: (String name) => setState(() => _choices[i] = name),
      );
    }
    return Row(
      children: [
        LabOptionBadge(i),
        const HorizontalGap.small(),
        Expanded(
          child: TextField(
            controller: _typed[i],
            maxLength: _longestName,
            textCapitalization: TextCapitalization.sentences,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              isDense: true,
              counterText: '',
              hintText: 'Option ${labLetters[i]}',
            ),
          ),
        ),
      ],
    );
  }

  Widget _settings() {
    final List<String> ladder = context.watch<SettingsProvider>().dst;
    return MatchSetupCard(
      children: [
        const MatchSetupHeading('Experiment settings'),
        const VerticalGap.small(),
        for (int i = 0; i < _distances.length; i++)
          Padding(
            padding: EdgeInsets.only(bottom: context.appSpacing.verticalSm),
            child: Row(
              children: [
                Expanded(
                  child: MatchDistancePicker(
                    label: i == 0 ? 'Putt from' : 'And from',
                    distances: ladder,
                    indexes: [
                      for (int d = 0; d < ladder.length; d++)
                        if (d == _distances[i] || !_distances.contains(d)) d,
                    ],
                    selectedIndex: _distances[i],
                    onSelected: (int d) => setState(() {
                      _distances[i] = d;
                      _distanceChosen = true;
                    }),
                  ),
                ),
                if (_distances.length > 1)
                  IconButton(
                    icon: const Icon(Icons.close),
                    tooltip: 'Remove ${ladder[_distances[i]]}',
                    onPressed: () => setState(() => _distances.removeAt(i)),
                  ),
              ],
            ),
          ),
        if (_advice case final DistanceAdvice advice)
          DistanceAdviceRow(
            advice: advice,
            isChosen: _distances.contains(advice.best),
            winner: 'the better option',
            showInfo: true,
          ),
        if (_distances.length < LabExperiment.maxDistances)
          AppButton.text(
            label: 'Add a distance, up to three',
            icon: Icons.add,
            onPressed: () => setState(() {
              _distanceChosen = true;
              // The next one further out, or else the closest free one.
              final Iterable<int> free = Iterable<int>.generate(ladder.length)
                  .where((int d) => !_distances.contains(d));
              _distances.add(
                free.firstWhere(
                  (int d) => d > _distances.last,
                  orElse: () => free.first,
                ),
              );
            }),
          ),
        Row(
          children: [
            Expanded(
              child: AppText.bodySmall(
                'Putts per set',
                fontWeight: FontWeight.bold,
              ),
            ),
            IconButton.filledTonal(
              icon: const Icon(Icons.remove),
              tooltip: 'Fewer putts',
              onPressed: _puttsPerSet > LabExperiment.minPuttsPerSet
                  ? () => setState(() => _chosenPuttsPerSet = _puttsPerSet - 1)
                  : null,
            ),
            const HorizontalGap.medium(),
            AppText.heading2('$_puttsPerSet'),
            const HorizontalGap.medium(),
            IconButton.filledTonal(
              icon: const Icon(Icons.add),
              tooltip: 'More putts',
              onPressed: _puttsPerSet < LabExperiment.maxPuttsPerSet
                  ? () => setState(() => _chosenPuttsPerSet = _puttsPerSet + 1)
                  : null,
            ),
          ],
        ),
        // The card's own color would hide the ink.
        Material(
          type: MaterialType.transparency,
          child: InkWell(
            onTap: _pickOrder,
            child: Padding(
              padding: EdgeInsets.symmetric(
                vertical: context.appSpacing.verticalSm,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        AppText.bodySmall('Order', fontWeight: FontWeight.bold),
                        AppText.bodySmall(_order.label),
                      ],
                    ),
                  ),
                  LabPattern(_order.example(2)),
                  const HorizontalGap.tiny(),
                  Icon(Icons.chevron_right, color: context.appColors.textMuted),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _pickOrder() async {
    final LabOrder? order = await Navigator.push(
      context,
      MaterialPageRoute<LabOrder>(
        builder: (_) => OrderScreen(selected: _order),
      ),
    );
    if (order != null && mounted) setState(() => _order = order);
  }

  Widget _switches() => MatchSetupCard(
    children: [
      for (final (
            String title,
            String subtitle,
            bool value,
            ValueChanged<bool> change,
          )
          in [
            (
              'Keep results sealed',
              'Hidden until there is an answer',
              _sealed,
              (bool on) => _sealed = on,
            ),
            (
              'Count in Progress',
              'Adds these putts to your totals and hit rate',
              _countInProgress,
              (bool on) => _countInProgress = on,
            ),
          ])
        Material(
          type: MaterialType.transparency,
          child: SwitchListTile.adaptive(
            contentPadding: EdgeInsets.zero,
            value: value,
            onChanged: (bool on) => setState(() => change(on)),
            title: AppText.bodySmall(title, fontWeight: FontWeight.bold),
            subtitle: AppText.label(subtitle),
            activeTrackColor: context.appColors.secondary,
          ),
        ),
    ],
  );
}
