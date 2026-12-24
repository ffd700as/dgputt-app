import 'dart:async';

import 'package:dgputt/components/error_snackbar.dart';
import 'package:dgputt/components/full_width_toggle_buttons.dart';
import 'package:dgputt/design_system/app_button.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/horizontal_gap.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/models/experiment.dart';
import 'package:dgputt/providers/putting_lab/experiment_setup_provider.dart';
import 'package:dgputt/providers/putting_lab/putting_lab_provider.dart';
import 'package:dgputt/providers/setting_provider.dart';
import 'package:dgputt/screens/compete/matches/widgets/match_setup_widgets.dart';
import 'package:dgputt/screens/putting_lab/battle_screen.dart';
import 'package:dgputt/screens/putting_lab/experiment_putt_screen.dart';
import 'package:dgputt/screens/putting_lab/order_screen.dart';
import 'package:dgputt/screens/putting_lab/widgets/distance_advice_row.dart';
import 'package:dgputt/screens/putting_lab/widgets/lab_option.dart';
import 'package:dgputt/screens/putting_lab/widgets/lab_widgets.dart';
import 'package:dgputt/screens/putting_lab/widgets/putting_lab_app_bar.dart';
import 'package:dgputt/screens/putting_lab/widgets/setup_advice.dart';
import 'package:dgputt/screens/putting_lab/widgets/setup_options.dart';
import 'package:dgputt/services/putting_lab/distance_advice.dart';
import 'package:dgputt/services/putting_lab/putter_battle.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// Sets up an experiment: what to test, how many putts at a time, when it ends
/// and from where.
class ExperimentSetupScreen extends StatefulWidget {
  const ExperimentSetupScreen({
    super.key,
    this.parameter = LabParameter.putter,
    this.mode = LabMode.comparison,
    this.putterIds = const [],
    this.names = const [],
    this.distanceIndex,
  });

  final LabParameter parameter;
  final LabMode mode;

  /// The putters to start with.
  final List<String> putterIds;

  /// The options to start with when they are not putters, else the usual ones.
  final List<String> names;

  /// Where to start, else the recommended distance.
  final int? distanceIndex;

  @override
  State<ExperimentSetupScreen> createState() => _ExperimentSetupScreenState();
}

class _ExperimentSetupScreenState extends State<ExperimentSetupScreen> {
  late final ExperimentSetupProvider _setup = ExperimentSetupProvider(
    lab: context.read<PuttingLabProvider>(),
    parameter: widget.parameter,
    mode: widget.mode,
    putterIds: widget.putterIds,
    names: widget.names,
    distanceIndex: widget.distanceIndex,
  );
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final PuttingLabProvider lab = context.read<PuttingLabProvider>();
      unawaited(lab.adviseDistance().then(_setup.recommend));
      if (!lab.loaded) lab.load();
    });
  }

  @override
  void dispose() {
    _setup.dispose();
    super.dispose();
  }

  Future<void> _start(PuttingLabProvider lab) async {
    if (_setup.isBattle) {
      final PutterBattle battle = _setup.newBattle();
      // Leaving the battle goes back to Putting Lab, not to its setup.
      _replaceWith(
        BattleScreen(
          battle: battle,
          entries: _setup.entriesOf(battle),
          service: lab.service,
        ),
      );
      return;
    }
    setState(() => _saving = true);
    final LabExperiment experiment = _setup.newExperiment();
    try {
      await lab.saveExperiment(experiment);
      if (!mounted) return;
      _replaceWith(ExperimentPuttScreen(experimentId: experiment.id));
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

  void _replaceWith(Widget screen) => Navigator.pushReplacement(
    context,
    MaterialPageRoute<void>(builder: (_) => screen),
  );

  @override
  Widget build(BuildContext context) {
    final PuttingLabProvider lab = context.watch<PuttingLabProvider>();
    return Scaffold(
      appBar: const PuttingLabAppBar(title: 'new experiment', showInfo: true),
      body: SafeArea(
        child: lab.loaded
            ? ListenableBuilder(
                listenable: _setup,
                builder: (_, _) => _page(lab),
              )
            : lab.failed
            ? LabLoadFailed(what: 'your putters', onRetry: lab.load)
            : const Center(child: CircularProgressIndicator.adaptive()),
      ),
    );
  }

  Widget _page(PuttingLabProvider lab) => LabPage(
    buttons: [
      AppButton.primary(
        label: _setup.isBattle ? 'Start the battle' : 'Start putting',
        isLoading: _saving,
        disabled: _setup.options == null,
        onPressed: () => _start(lab),
      ),
    ],
    children: [
      MatchSetupCard(
        children: [
          const MatchSetupHeading('What are you testing?'),
          const VerticalGap.small(),
          LabPulldown<LabParameter>(
            label: 'Type',
            values: LabParameter.values,
            selected: _setup.parameter,
            labelOf: (LabParameter p) => p.label,
            onSelected: _setup.setParameter,
          ),
          const VerticalGap.medium(),
          SetupOptions(setup: _setup),
        ],
      ),
      const VerticalGap.medium(),
      MatchSetupCard(
        children: [
          const MatchSetupHeading('How do you putt?'),
          const VerticalGap.small(),
          AppText.bodySmall(
            _setup.isPutters
                ? 'Throw all your putters, then tap what missed.'
                : 'A set with one ${_setup.parameter.single}, then the next.',
          ),
          const VerticalGap.small(),
          _Stepper(
            label: _setup.isPutters ? 'Putts per putter' : 'Putts per set',
            value: _setup.puttsPerSet,
            less: 'Fewer putts',
            more: 'More putts',
            min: LabExperiment.minPuttsPerSet,
            max: _setup.maxPuttsPerSet,
            onChange: _setup.changePuttsPerSet,
          ),
          if (_setup.isPutters) ...[
            const VerticalGap.small(),
            AppText.bodySmall('Use as many as you have of every putter.'),
          ] else
            _order(),
        ],
      ),
      const VerticalGap.medium(),
      MatchSetupCard(
        children: [
          const MatchSetupHeading('When does it end?'),
          const VerticalGap.small(),
          FullWidthToggleButtons<LabMode>(
            values: LabMode.values,
            selected: _setup.mode,
            labelOf: (LabMode m) => m.label,
            onChanged: _setup.setMode,
          ),
          const VerticalGap.small(),
          AppText.bodySmall(_setup.mode.description),
          if (_setup.isBattle) ...[
            const VerticalGap.small(),
            _Stepper(
              label: 'Rounds',
              value: _setup.rounds,
              less: 'Fewer rounds',
              more: 'More rounds',
              min: ExperimentSetupProvider.minRounds,
              max: ExperimentSetupProvider.maxRounds,
              onChange: _setup.changeRounds,
            ),
          ],
          const VerticalGap.small(),
          _switch(
            'Hide results while you putt',
            'Seeing the score can affect how you putt',
            _setup.hidden,
            _setup.setHidden,
          ),
        ],
      ),
      const VerticalGap.medium(),
      _settings(),
      const VerticalGap.medium(),
      SetupAdvice(setup: _setup),
    ],
  );

  Widget _settings() {
    final List<String> ladder = context.watch<SettingsProvider>().dst;
    final List<int> distances = _setup.distances;
    return MatchSetupCard(
      children: [
        const MatchSetupHeading('Settings'),
        const VerticalGap.small(),
        for (int i = 0; i < distances.length; i++)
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
                        if (d == distances[i] || !distances.contains(d)) d,
                    ],
                    selectedIndex: distances[i],
                    onSelected: (int d) => _setup.setDistance(d, at: i),
                  ),
                ),
                if (distances.length > 1)
                  IconButton(
                    icon: const Icon(Icons.close),
                    tooltip: 'Remove ${ladder[distances[i]]}',
                    onPressed: () => _setup.removeDistance(i),
                  ),
              ],
            ),
          ),
        if (_setup.advice case final DistanceAdvice advice)
          DistanceAdviceRow(
            advice: advice,
            isChosen: distances.contains(advice.best),
            winner: _setup.isPutters ? 'the best putter' : 'the best option',
          ),
        if (_setup.canAddDistance)
          AppButton.text(
            label: 'Add a distance, up to three',
            icon: Icons.add,
            onPressed: () => _setup.addDistance(ladder.length),
          ),
        _switch(
          'Count in Progress',
          'Adds these putts to your totals and hit rate',
          _setup.countInProgress,
          _setup.setCountInProgress,
        ),
      ],
    );
  }

  // The card's own color would hide the ink.
  Widget _order() => Material(
    type: MaterialType.transparency,
    child: InkWell(
      onTap: _pickOrder,
      child: Padding(
        padding: EdgeInsets.symmetric(vertical: context.appSpacing.verticalSm),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  AppText.bodySmall('Order', fontWeight: FontWeight.bold),
                  AppText.bodySmall(_setup.order.label),
                ],
              ),
            ),
            LabPattern(_setup.order.example(_setup.rows.length)),
            const HorizontalGap.tiny(),
            Icon(Icons.chevron_right, color: context.appColors.textMuted),
          ],
        ),
      ),
    ),
  );

  Future<void> _pickOrder() async {
    final LabOrder? order = await Navigator.push(
      context,
      MaterialPageRoute<LabOrder>(
        builder: (_) => OrderScreen(
          selected: _setup.order,
          orders: _setup.orders,
          options: _setup.rows.length,
        ),
      ),
    );
    if (order != null && mounted) _setup.setOrder(order);
  }

  Widget _switch(
    String title,
    String subtitle,
    bool value,
    ValueChanged<bool> onChanged,
  ) => Material(
    type: MaterialType.transparency,
    child: SwitchListTile.adaptive(
      contentPadding: EdgeInsets.zero,
      value: value,
      onChanged: onChanged,
      title: AppText.bodySmall(title, fontWeight: FontWeight.bold),
      subtitle: AppText.label(subtitle),
      activeTrackColor: context.appColors.secondary,
    ),
  );
}

/// A number with a minus and a plus.
class _Stepper extends StatelessWidget {
  const _Stepper({
    required this.label,
    required this.value,
    required this.less,
    required this.more,
    required this.min,
    required this.max,
    required this.onChange,
  });

  final String label;
  final int value;
  final String less;
  final String more;
  final int min;
  final int max;

  /// Called with -1 or 1.
  final ValueChanged<int> onChange;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(child: AppText.bodySmall(label, fontWeight: FontWeight.bold)),
      IconButton.filledTonal(
        icon: const Icon(Icons.remove),
        tooltip: less,
        onPressed: value > min ? () => onChange(-1) : null,
      ),
      const HorizontalGap.medium(),
      AppText.heading2('$value'),
      const HorizontalGap.medium(),
      IconButton.filledTonal(
        icon: const Icon(Icons.add),
        tooltip: more,
        onPressed: value < max ? () => onChange(1) : null,
      ),
    ],
  );
}
