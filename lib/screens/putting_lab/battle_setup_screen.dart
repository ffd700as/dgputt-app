import 'package:dgputt/design_system/app_button.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/horizontal_gap.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/models/putter.dart';
import 'package:dgputt/providers/putting_lab/putter_battle_setup_provider.dart';
import 'package:dgputt/providers/setting_provider.dart';
import 'package:dgputt/screens/compete/matches/widgets/match_setup_widgets.dart';
import 'package:dgputt/screens/putting_lab/pick_putters_screen.dart';
import 'package:dgputt/screens/putting_lab/battle_screen.dart';
import 'package:dgputt/screens/putting_lab/putters_screen.dart';
import 'package:dgputt/screens/putting_lab/widgets/lab_widgets.dart';
import 'package:dgputt/screens/putting_lab/widgets/putting_lab_app_bar.dart';
import 'package:dgputt/services/data/db_service.dart';
import 'package:dgputt/services/putting_lab/putter_battle.dart';
import 'package:dgputt/services/putting_lab/putting_lab_service.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// Picks the putters, distance and rounds of a putter battle.
class BattleSetupScreen extends StatelessWidget {
  const BattleSetupScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider<PutterBattleSetupProvider>(
      create: (_) {
        final DbService db = DbService();
        return PutterBattleSetupProvider(
          service: PuttingLabService(uid: db.uid),
          fetchStats: () async =>
              (await db.fetchTotalUserData()).snapshot.value,
        )..load();
      },
      child: const BattleSetupView(),
    );
  }
}

class BattleSetupView extends StatelessWidget {
  const BattleSetupView({super.key});

  @override
  Widget build(BuildContext context) {
    final PutterBattleSetupProvider setup = context
        .watch<PutterBattleSetupProvider>();
    return Scaffold(
      appBar: const PuttingLabAppBar(title: 'putter battle', showInfo: true),
      body: SafeArea(
        child: setup.loading
            ? const Center(child: CircularProgressIndicator.adaptive())
            : setup.failed
            ? LabLoadFailed(what: 'your putters', onRetry: setup.load)
            : _SetupForm(setup: setup),
      ),
    );
  }
}

class _SetupForm extends StatelessWidget {
  const _SetupForm({required this.setup});

  final PutterBattleSetupProvider setup;

  @override
  Widget build(BuildContext context) {
    final List<String> distances = context.watch<SettingsProvider>().dst;
    final EdgeInsets page = context.appDimensions.paddingPage;
    return Column(
      children: [
        Expanded(
          child: SingleChildScrollView(
            padding: page,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                MatchSetupCard(
                  children: [
                    Row(
                      children: [
                        const Expanded(child: MatchSetupHeading('Who is in?')),
                        AppButton.text(
                          label: 'Your putters',
                          icon: Icons.bar_chart,
                          size: AppButtonSize.compact,
                          onPressed: () => _openPutters(context),
                        ),
                      ],
                    ),
                    const VerticalGap.small(),
                    _PutterChoices(setup: setup),
                  ],
                ),
                const VerticalGap.medium(),
                MatchSetupCard(
                  children: [
                    const MatchSetupHeading('Battle settings'),
                    const VerticalGap.small(),
                    MatchDistancePicker(
                      label: 'Putt from',
                      distances: distances,
                      indexes: [for (int i = 0; i < distances.length; i++) i],
                      selectedIndex: setup.distanceIndex,
                      onSelected: setup.setDistance,
                    ),
                    if (setup.recommendedDistance case final int best) ...[
                      const VerticalGap.tiny(),
                      _DistanceAdvice(setup: setup, best: best),
                    ],
                    const VerticalGap.small(),
                    _Rounds(setup: setup),
                    // The card's own color would hide the tile's ink.
                    Material(
                      type: MaterialType.transparency,
                      child: SwitchListTile.adaptive(
                        contentPadding: EdgeInsets.zero,
                        value: setup.countInProgress,
                        onChanged: setup.setCountInProgress,
                        title: AppText.bodySmall(
                          'Count in Progress',
                          fontWeight: FontWeight.bold,
                        ),
                        subtitle: AppText.label(
                          'Adds these putts to your totals and hit rate',
                        ),
                        activeTrackColor: context.appColors.secondary,
                      ),
                    ),
                  ],
                ),
                const VerticalGap.medium(),
                _Summary(setup: setup),
              ],
            ),
          ),
        ),
        Padding(
          padding: page.copyWith(top: context.appSpacing.verticalSm),
          child: AppButton.primary(
            label: 'Start the battle',
            width: double.infinity,
            disabled: !setup.canStart,
            onPressed: () => _start(context),
          ),
        ),
      ],
    );
  }

  Future<void> _openPutters(BuildContext context) async {
    await Navigator.push(
      context,
      MaterialPageRoute<void>(builder: (_) => const PuttersScreen()),
    );
    try {
      await setup.reloadPutters();
    } catch (e) {
      debugPrint('Putters not read again: $e');
    }
  }

  void _start(BuildContext context) {
    final List<Putter> putters = setup.selected;
    Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => BattleScreen(
          newBattle: setup.newBattle,
          putters: {for (final Putter p in putters) p.id: p},
          service: setup.service,
        ),
      ),
    );
  }
}

/// Who is in so far, and the way to add more.
class _PutterChoices extends StatelessWidget {
  const _PutterChoices({required this.setup});

  final PutterBattleSetupProvider setup;

  @override
  Widget build(BuildContext context) {
    final double gap = context.appSpacing.verticalSm;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (setup.selected.isEmpty)
          AppText.bodySmall('Add the putters that will battle it out.'),
        LayoutBuilder(
          builder: (BuildContext context, BoxConstraints box) => Wrap(
            spacing: gap,
            runSpacing: gap,
            children: [
              for (final Putter putter in setup.selected)
                SizedBox(
                  width: (box.maxWidth - gap) / 2,
                  child: _InBattle(
                    putter: putter,
                    onRemove: () => setup.toggle(putter.id),
                  ),
                ),
            ],
          ),
        ),
        AppButton.text(
          label: 'Add putters',
          icon: Icons.add,
          onPressed: () => Navigator.push(
            context,
            MaterialPageRoute<void>(
              builder: (_) => PickPuttersScreen(picker: setup),
            ),
          ),
        ),
      ],
    );
  }
}

class _InBattle extends StatelessWidget {
  const _InBattle({required this.putter, required this.onRemove});

  final Putter putter;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) => Container(
    padding: EdgeInsets.only(left: context.appSpacing.verticalSm),
    decoration: BoxDecoration(
      color: context.appColors.background,
      borderRadius: BorderRadius.circular(context.appDimensions.radiusButton),
      border: Border.all(
        color: context.appColors.textMuted.withValues(alpha: 0.24),
      ),
    ),
    child: Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AppText.body(
                putter.shortName,
                fontWeight: FontWeight.bold,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              AppText.label(
                putter.secondLine,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
        IconButton(
          icon: const Icon(Icons.close, size: 18),
          tooltip: 'Remove ${putter.name}',
          onPressed: onRemove,
        ),
      ],
    ),
  );
}

/// Which distance shows the difference between putters best, and why.
class _DistanceAdvice extends StatelessWidget {
  const _DistanceAdvice({required this.setup, required this.best});

  final PutterBattleSetupProvider setup;
  final int best;

  @override
  Widget build(BuildContext context) {
    final String distance = context.watch<SettingsProvider>().dst[best];
    final double? rate = setup.usualRate(best);
    final String reason = rate != null
        ? 'You hit ${(100 * rate).round()}% there, so a better putter shows '
              'quickest.'
        : setup.knowsPlayer
        ? 'Judging by your other putts, a better putter shows quickest there.'
        : 'For most players a better putter shows quickest there.';
    final Color color = setup.distanceIndex == best
        ? context.appColors.success
        : context.appColors.textMuted;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(Icons.my_location, size: 16, color: color),
        const HorizontalGap.small(),
        Expanded(child: AppText.bodySmall('Recommended: $distance. $reason')),
      ],
    );
  }
}

class _Rounds extends StatelessWidget {
  const _Rounds({required this.setup});

  final PutterBattleSetupProvider setup;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: AppText.bodySmall('Rounds', fontWeight: FontWeight.bold),
        ),
        IconButton.filledTonal(
          icon: const Icon(Icons.remove),
          tooltip: 'Fewer rounds',
          onPressed: setup.rounds > PutterBattleSetupProvider.minRounds
              ? () => setup.changeRounds(-1)
              : null,
        ),
        const HorizontalGap.medium(),
        AppText.heading2('${setup.rounds}'),
        const HorizontalGap.medium(),
        IconButton.filledTonal(
          icon: const Icon(Icons.add),
          tooltip: 'More rounds',
          onPressed: setup.rounds < PutterBattleSetupProvider.maxRounds
              ? () => setup.changeRounds(1)
              : null,
        ),
      ],
    );
  }
}

class _Summary extends StatelessWidget {
  const _Summary({required this.setup});

  final PutterBattleSetupProvider setup;

  @override
  Widget build(BuildContext context) {
    final Color color = context.gameColors.puttingLab;
    final int putters = setup.selected.length;
    return Container(
      padding: context.appDimensions.paddingCard,
      decoration: BoxDecoration(
        color: Color.alphaBlend(
          color.withValues(alpha: 0.08),
          context.appColors.surface,
        ),
        borderRadius: BorderRadius.circular(context.appDimensions.radiusCard),
      ),
      child: Row(
        children: [
          Icon(Icons.emoji_events, color: color, size: 30),
          const HorizontalGap.medium(),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AppText.body(
                  '$putters ${putters == 1 ? 'putter' : 'putters'}, '
                  '${putters * setup.rounds} putts',
                  fontWeight: FontWeight.bold,
                ),
                AppText.bodySmall(
                  !setup.canStart
                      ? 'Pick at least ${PutterBattle.minPutters} putters.'
                      : setup.isFull
                      ? '${PutterBattle.maxPutters} putters is the most in '
                            'one battle.'
                      : 'One putt with each putter per round. Most hits wins.',
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
