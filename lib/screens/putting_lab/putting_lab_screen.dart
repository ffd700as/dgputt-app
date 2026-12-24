import 'dart:math' as math;

import 'package:dgputt/components/full_width_toggle_buttons.dart';
import 'package:dgputt/design_system/app_button.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/horizontal_gap.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/models/battle_entry.dart';
import 'package:dgputt/models/battle_record.dart';
import 'package:dgputt/models/experiment.dart';
import 'package:dgputt/providers/putting_lab/experiment_setup_provider.dart';
import 'package:dgputt/providers/putting_lab/putting_lab_provider.dart';
import 'package:dgputt/providers/setting_provider.dart';
import 'package:dgputt/screens/putting_lab/battle_result_screen.dart';
import 'package:dgputt/screens/putting_lab/battle_screen.dart';
import 'package:dgputt/screens/putting_lab/experiment_screen.dart';
import 'package:dgputt/screens/putting_lab/experiment_setup_screen.dart';
import 'package:dgputt/screens/putting_lab/widgets/battle_names.dart';
import 'package:dgputt/screens/putting_lab/widgets/lab_widgets.dart';
import 'package:dgputt/screens/putting_lab/widgets/putting_lab_app_bar.dart';
import 'package:dgputt/services/putting_lab/experiment_result.dart';
import 'package:dgputt/services/putting_lab/putter_battle.dart';
import 'package:dgputt/services/putting_lab/unfinished_battles.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// The player's experiments and battles, and the way to new ones.
class PuttingLabScreen extends StatefulWidget {
  const PuttingLabScreen({super.key});

  @override
  State<PuttingLabScreen> createState() => _PuttingLabScreenState();
}

class _PuttingLabScreenState extends State<PuttingLabScreen> {
  /// What to test, for a player without ideas.
  static const List<(String, Widget)> _ideas = [
    ('Compare putters', ExperimentSetupScreen()),
    ('Putter battle', ExperimentSetupScreen(mode: LabMode.battle)),
    ('Stance', ExperimentSetupScreen(parameter: LabParameter.stance)),
    ('Spin or push', ExperimentSetupScreen(parameter: LabParameter.style)),
    ('Aim point', ExperimentSetupScreen(parameter: LabParameter.aimPoint)),
    ('Routine', ExperimentSetupScreen(parameter: LabParameter.routine)),
    ('Music', ExperimentSetupScreen(parameter: LabParameter.music)),
  ];

  bool _showFinished = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<PuttingLabProvider>().load();
    });
  }

  void _open(Widget screen) =>
      Navigator.push(context, MaterialPageRoute<void>(builder: (_) => screen));

  @override
  Widget build(BuildContext context) {
    final PuttingLabProvider lab = context.watch<PuttingLabProvider>();
    return Scaffold(
      appBar: const PuttingLabAppBar(title: 'putting lab', showInfo: true),
      body: SafeArea(
        child: lab.loaded
            ? _content(lab)
            : lab.failed
            ? LabLoadFailed(what: 'your experiments', onRetry: lab.load)
            : const Center(child: CircularProgressIndicator.adaptive()),
      ),
    );
  }

  void _openBattle(PuttingLabProvider lab, UnfinishedBattle b) => _open(
    BattleScreen(
      battle: b.battle,
      battleId: b.id,
      entries: lab.entries(b.battle.putterIds, b.battle.names),
      service: lab.service,
    ),
  );

  Future<void> _deleteBattle(PuttingLabProvider lab, String id) async {
    final bool? delete = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialog) => AlertDialog(
        title: AppText.heading2('Delete this battle?'),
        content: AppText.body('Its rounds so far are lost.'),
        actions: [
          AppButton.text(
            label: 'Keep it',
            onPressed: () => Navigator.pop(dialog, false),
          ),
          AppButton.destructive(
            label: 'Delete',
            onPressed: () => Navigator.pop(dialog, true),
          ),
        ],
      ),
    );
    if (delete == true) await lab.dropBattle(lab.service.uid, id);
  }

  Widget _content(PuttingLabProvider lab) {
    final List<(LabExperiment, LabResult)> all = [
      for (final LabExperiment e in lab.experiments) (e, LabResult.of(e)),
    ];
    // A sealed answer is not finished until the player has opened it.
    bool finished((LabExperiment, LabResult) e) =>
        (e.$1.finished || e.$2.verdict != LabVerdict.open) && !e.$1.isUnopened;

    return LabPage(
      buttons: [
        AppButton.primary(
          label: 'New experiment',
          icon: Icons.add,
          onPressed: () => _open(const ExperimentSetupScreen()),
        ),
      ],
      children: [
        FullWidthToggleButtons<bool>(
          values: const [false, true],
          selected: _showFinished,
          labelOf: (bool done) => done ? 'Finished' : 'Running',
          onChanged: (bool done) => setState(() => _showFinished = done),
        ),
        const VerticalGap.medium(),
        if (_showFinished)
          ..._finished(lab, [
            for (final (LabExperiment, LabResult) e in all)
              if (finished(e)) e,
          ])
        else
          ..._running(lab, [
            for (final (LabExperiment, LabResult) e in all)
              if (!finished(e)) e,
          ], isNew: all.isEmpty && lab.battles.isEmpty),
      ],
    );
  }

  Widget _spaced(Widget card) => Padding(
    padding: EdgeInsets.only(bottom: context.appSpacing.verticalSm),
    child: card,
  );

  Widget _experiment((LabExperiment, LabResult) e) => _spaced(
    _ExperimentCard(
      experiment: e.$1,
      result: e.$2,
      onTap: () => _open(ExperimentScreen(experimentId: e.$1.id)),
    ),
  );

  List<Widget> _running(
    PuttingLabProvider lab,
    List<(LabExperiment, LabResult)> experiments, {
    required bool isNew,
  }) {
    final double gap = context.appSpacing.verticalSm;
    final List<UnfinishedBattle> battles = lab.unfinishedBattles;
    return [
      if (isNew && battles.isEmpty) ...[
        LabHeadline(
          icon: Icons.science,
          color: context.gameColors.puttingLab,
          title: 'What makes you hit more?',
          body:
              'Test 2 to 10 putters, stances or anything else. Let them '
              'battle it out, or compare them until you are satisfied with '
              'the answer.',
        ),
        const VerticalGap.large(),
      ],
      for (final UnfinishedBattle b in battles)
        _spaced(
          _UnfinishedBattleCard(
            battle: b.battle,
            entries: lab.entries(b.battle.putterIds, b.battle.names),
            onTap: () => _openBattle(lab, b),
            onDelete: () => _deleteBattle(lab, b.id),
          ),
        ),
      for (final (LabExperiment, LabResult) e in experiments) _experiment(e),
      if (battles.isNotEmpty || experiments.isNotEmpty)
        const VerticalGap.medium(),
      AppText.heading2('Ideas to test'),
      const VerticalGap.small(),
      Wrap(
        spacing: gap,
        runSpacing: gap,
        children: [
          for (final (String label, Widget setup) in _ideas)
            ActionChip(
              label: AppText.bodySmall(label),
              backgroundColor: context.appColors.surface,
              onPressed: () => _open(setup),
            ),
        ],
      ),
    ];
  }

  /// Experiments and battles together, latest first.
  List<Widget> _finished(
    PuttingLabProvider lab,
    List<(LabExperiment, LabResult)> experiments,
  ) {
    int putted(LabExperiment e) => e.current.fold(
      e.createdAt,
      (int last, LabSession s) => math.max(last, s.finishedAt),
    );
    final List<(int, Widget)> cards = [
      for (final (LabExperiment, LabResult) e in experiments)
        (putted(e.$1), _experiment(e)),
      for (final BattleRecord b in lab.battles)
        if (lab.entries(b.hits.keys, b.names)
            case final Map<String, BattleEntry> entries
            when b.hits.isNotEmpty && entries.length == b.hits.length)
          (
            b.finishedAt,
            _spaced(
              _FinishedBattleCard(
                battle: b,
                entries: entries,
                onTap: () => _open(
                  BattleResultScreen(
                    record: b,
                    entries: entries,
                    service: lab.service,
                  ),
                ),
              ),
            ),
          ),
    ]..sort(((int, Widget) a, (int, Widget) b) => b.$1.compareTo(a.$1));
    if (cards.isEmpty) {
      return [
        AppText.body(
          'Finished battles and experiments with an answer show here.',
          textAlign: TextAlign.center,
        ),
      ];
    }
    return [for (final (_, Widget card) in cards) card];
  }
}

class _UnfinishedBattleCard extends StatelessWidget {
  const _UnfinishedBattleCard({
    required this.battle,
    required this.entries,
    required this.onTap,
    required this.onDelete,
  });

  final PutterBattle battle;
  final Map<String, BattleEntry> entries;
  final VoidCallback onTap;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final List<String> leaders = entryNames([
      for (final String id in battle.champions) ?entries[id],
    ]);
    return _LabItemCard(
      title: battle.parameter.battleTitle,
      details: [
        context.watch<SettingsProvider>().dst[battle.distanceIndex],
        '${battle.putterCount} ${battle.parameter.plural}',
        '${battle.rounds} of ${battle.plannedRounds} rounds',
      ].join(', '),
      trailing: IconButton(
        icon: Icon(Icons.close, color: context.appColors.textMuted),
        tooltip: 'Delete battle',
        onPressed: onDelete,
      ),
      progress: battle.rounds / battle.plannedRounds,
      icon: Icons.emoji_events,
      color: context.gameColors.puttingLab,
      status: battle.isOver
          ? 'Ready for the result'
          : battle.hidden
          ? 'Results are hidden'
          : leaders.length == 1
          ? '${leaders.single} leads'
          : '${leaders.length} ${battle.parameter.plural} share the lead',
      onTap: onTap,
    );
  }
}

class _FinishedBattleCard extends StatelessWidget {
  const _FinishedBattleCard({
    required this.battle,
    required this.entries,
    required this.onTap,
  });

  final BattleRecord battle;
  final Map<String, BattleEntry> entries;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => _LabItemCard(
    title: battle.parameter.battleTitle,
    details: [
      context.watch<SettingsProvider>().dst[battle.distanceIndex],
      '${battle.hits.length} ${battle.parameter.plural}',
      labCount(battle.totalPutts, 'putt'),
    ].join(', '),
    icon: Icons.emoji_events,
    color: context.appColors.success,
    status: championsLine(battle, entries),
    onTap: onTap,
  );
}

class _ExperimentCard extends StatelessWidget {
  const _ExperimentCard({
    required this.experiment,
    required this.result,
    required this.onTap,
  });

  final LabExperiment experiment;
  final LabResult result;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final Color lab = context.gameColors.puttingLab;
    final List<String> ladder = context.watch<SettingsProvider>().dst;
    final bool open = result.verdict == LabVerdict.open;
    final String? leader = switch (result.leader) {
      final int o => experiment.options[o].name,
      null => null,
    };
    final (
      IconData icon,
      Color color,
      String status,
    ) = experiment.isUnopened && !open
        ? (Icons.science, lab, 'The answer is in')
        : result.verdict == LabVerdict.noDifference
        ? (Icons.drag_handle, colors.info, 'No real difference')
        : leader != null && (experiment.finished || !open)
        ? (Icons.emoji_events, colors.success, '$leader is your best')
        : (
            Icons.hourglass_top,
            lab,
            experiment.isUnopened
                ? 'Results are hidden'
                : !result.hasAll
                ? 'Just started'
                : leader == null
                ? 'Level so far'
                : '$leader is ahead, '
                      '${labChance(result.chances[result.leader!])} sure',
          );
    return _LabItemCard(
      title: experiment.title,
      details: [
        experiment.parameter.label,
        for (final int d in experiment.distances) ladder[d],
        labCount(result.totalPutts, 'putt'),
      ].join(', '),
      progress: open && !experiment.finished ? result.progress : null,
      icon: icon,
      color: color,
      status: status,
      onTap: onTap,
    );
  }
}

/// An experiment or a battle in the list.
class _LabItemCard extends StatelessWidget {
  const _LabItemCard({
    required this.title,
    required this.details,
    required this.icon,
    required this.color,
    required this.status,
    required this.onTap,
    this.progress,
    this.trailing,
  });

  final String title;
  final String details;
  final IconData icon;
  final Color color;
  final String status;
  final VoidCallback onTap;

  /// 0 to 1, null when it is finished.
  final double? progress;

  /// In place of the arrow.
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => LabCard(
    onTap: onTap,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: context.appSpacing.verticalSm,
      children: [
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  AppText.body(title, fontWeight: FontWeight.bold),
                  AppText.bodySmall(details),
                ],
              ),
            ),
            trailing ??
                Icon(Icons.chevron_right, color: context.appColors.textMuted),
          ],
        ),
        if (progress case final double progress) LabProgressBar(progress),
        Row(
          children: [
            Icon(icon, size: 18, color: color),
            const HorizontalGap.small(),
            Expanded(
              child: AppText.bodySmall(status, fontWeight: FontWeight.bold),
            ),
          ],
        ),
      ],
    ),
  );
}
