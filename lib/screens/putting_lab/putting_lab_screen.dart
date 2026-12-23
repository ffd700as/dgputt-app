import 'package:dgputt/design_system/app_button.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/horizontal_gap.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/models/experiment.dart';
import 'package:dgputt/providers/putting_lab/putting_lab_provider.dart';
import 'package:dgputt/providers/setting_provider.dart';
import 'package:dgputt/screens/putting_lab/battle_setup_screen.dart';
import 'package:dgputt/screens/putting_lab/experiment_screen.dart';
import 'package:dgputt/screens/putting_lab/experiment_setup_screen.dart';
import 'package:dgputt/screens/putting_lab/widgets/lab_widgets.dart';
import 'package:dgputt/screens/putting_lab/widgets/putting_lab_app_bar.dart';
import 'package:dgputt/services/putting_lab/experiment_result.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// The player's experiments, and the way to new ones and to battles.
class PuttingLabScreen extends StatefulWidget {
  const PuttingLabScreen({super.key});

  @override
  State<PuttingLabScreen> createState() => _PuttingLabScreenState();
}

class _PuttingLabScreenState extends State<PuttingLabScreen> {
  /// What to test, for a player without ideas.
  static const List<(String, LabParameter)> _ideas = [
    ('Two putters', LabParameter.putter),
    ('Stance', LabParameter.stance),
    ('Spin or push', LabParameter.style),
    ('Aim point', LabParameter.aimPoint),
    ('Routine', LabParameter.routine),
    ('Music', LabParameter.music),
  ];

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

  Widget _content(PuttingLabProvider lab) {
    final List<(LabExperiment, LabResult)> all = [
      for (final LabExperiment e in lab.experiments) (e, LabResult(e.current)),
    ];
    // A sealed answer is not finished until the player has opened it.
    bool finished((LabExperiment, LabResult) e) =>
        e.$2.verdict != LabVerdict.open && !(e.$1.sealed && e.$1.guess == null);
    final double gap = context.appSpacing.verticalSm;

    return LabPage(
      buttons: [
        Row(
          spacing: gap,
          children: [
            Expanded(
              child: AppButton.primary(
                label: 'Experiment',
                icon: Icons.add,
                onPressed: () => _open(const ExperimentSetupScreen()),
              ),
            ),
            Expanded(
              child: AppButton.outlined(
                label: 'Putter battle',
                icon: Icons.emoji_events,
                onPressed: () => _open(const BattleSetupScreen()),
              ),
            ),
          ],
        ),
      ],
      children: [
        if (all.isEmpty) ...[
          LabHeadline(
            icon: Icons.science,
            color: context.gameColors.puttingLab,
            title: 'What makes you hit more?',
            body:
                'Compare two putters, two stances or anything else. Putt '
                'with both until the answer is clear.',
          ),
          const VerticalGap.large(),
        ],
        for (final (String heading, bool done) in [
          ('Running', false),
          ('Finished', true),
        ])
          if (all.any((e) => finished(e) == done)) ...[
            AppText.heading2(heading),
            const VerticalGap.small(),
            for (final (LabExperiment, LabResult) e in all)
              if (finished(e) == done)
                Padding(
                  padding: EdgeInsets.only(bottom: gap),
                  child: _ExperimentCard(
                    experiment: e.$1,
                    result: e.$2,
                    onTap: () => _open(ExperimentScreen(experimentId: e.$1.id)),
                  ),
                ),
            const VerticalGap.medium(),
          ],
        AppText.heading2('Ideas to test'),
        const VerticalGap.small(),
        Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (final (String label, LabParameter parameter) in _ideas)
              ActionChip(
                label: AppText.bodySmall(label),
                backgroundColor: context.appColors.surface,
                onPressed: () =>
                    _open(ExperimentSetupScreen(parameter: parameter)),
              ),
          ],
        ),
      ],
    );
  }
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
    final (
      IconData icon,
      Color color,
      String status,
    ) = switch (result.verdict) {
      LabVerdict.open => (
        Icons.hourglass_top,
        lab,
        result.putts[0] < LabResult.minPutts ? 'Just started' : 'Not clear yet',
      ),
      _ when experiment.sealed && experiment.guess == null => (
        Icons.science,
        lab,
        'The answer is in',
      ),
      LabVerdict.winner => (
        Icons.emoji_events,
        colors.success,
        '${experiment.options[result.leader!].name} is better',
      ),
      LabVerdict.noDifference => (
        Icons.drag_handle,
        colors.info,
        'No real difference',
      ),
    };
    return LabCard(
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
                    AppText.body(experiment.title, fontWeight: FontWeight.bold),
                    AppText.bodySmall(
                      [
                        experiment.parameter.label,
                        for (final int d in experiment.distances) ladder[d],
                        labCount(result.totalPutts, 'putt'),
                      ].join(', '),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right, color: colors.textMuted),
            ],
          ),
          if (result.verdict == LabVerdict.open)
            LabProgressBar(result.progress),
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
}
