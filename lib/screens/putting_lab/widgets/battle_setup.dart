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
import 'package:dgputt/screens/putting_lab/putters_screen.dart';
import 'package:dgputt/screens/putting_lab/widgets/distance_advice_row.dart';
import 'package:dgputt/services/putting_lab/distance_advice.dart';
import 'package:dgputt/services/putting_lab/putter_battle.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// Picks the putters of a battle.
class BattlePutters extends StatelessWidget {
  const BattlePutters({super.key, required this.setup});

  final PutterBattleSetupProvider setup;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Row(
        children: [
          const Expanded(child: MatchSetupHeading('Who is in?')),
          AppButton.text(
            label: 'Your putters',
            icon: Icons.bar_chart,
            size: AppButtonSize.compact,
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute<void>(builder: (_) => const PuttersScreen()),
            ),
          ),
        ],
      ),
      const VerticalGap.small(),
      _PutterChoices(setup: setup),
    ],
  );
}

/// Distance and rounds of a battle, and what that comes to.
class BattleSettings extends StatelessWidget {
  const BattleSettings({super.key, required this.setup});

  final PutterBattleSetupProvider setup;

  @override
  Widget build(BuildContext context) {
    final List<String> distances = context.watch<SettingsProvider>().dst;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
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
            if (setup.advice case final DistanceAdvice advice) ...[
              const VerticalGap.tiny(),
              DistanceAdviceRow(
                advice: advice,
                isChosen: setup.distanceIndex == advice.best,
                winner: 'a better putter',
              ),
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
