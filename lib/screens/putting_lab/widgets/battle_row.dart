import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/horizontal_gap.dart';
import 'package:dgputt/models/battle_entry.dart';
import 'package:dgputt/services/putting_lab/putter_battle.dart';
import 'package:material_ui/material_ui.dart';

/// One putter or other option in the standings: its place and total, and the button that
/// scores it.
class BattleRow extends StatelessWidget {
  const BattleRow({
    super.key,
    required this.entry,
    required this.standing,
    required this.plannedRounds,
    required this.missed,
    required this.tapped,
    required this.compact,
    required this.onTap,
    required this.barDuration,
  });

  final BattleEntry entry;
  final BattleStanding standing;
  final int plannedRounds;
  final bool missed;

  /// Whether the player has tapped it this round. Stands out in full colour.
  final bool tapped;

  /// Name and plastic on one line, for many putters.
  final bool compact;
  final VoidCallback? onTap;
  final Duration barDuration;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final BorderRadius radius = BorderRadius.circular(
      context.appDimensions.radiusCard,
    );
    final Color background = !tapped
        ? colors.surface
        : missed
        ? colors.error
        : colors.success;
    final Color text = !tapped
        ? colors.textPrimary
        : missed
        ? colors.onError
        : colors.onSuccess;
    final Color bar = tapped
        ? colors.shadow.withValues(alpha: 0.18)
        : context.gameColors.puttingLab.withValues(alpha: 0.24);
    final Widget name = AppText.heading2(
      entry.shortName,
      color: text,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    );
    final bool alone = entry.secondLine.isEmpty;
    final Widget second = AppText.bodySmall(
      entry.secondLine,
      color: text,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    );

    return Semantics(
      button: true,
      enabled: onTap != null,
      label:
          '${entry.name}, ${standing.hits} hits, '
          'place ${standing.place}, ${missed ? 'missed' : 'in'}',
      excludeSemantics: true,
      onTap: onTap,
      child: Material(
        color: background,
        elevation: 1,
        borderRadius: radius,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Stack(
            fit: StackFit.expand,
            children: [
              Positioned.fill(
                child: AnimatedFractionallySizedBox(
                  duration: barDuration,
                  curve: Curves.easeOut,
                  alignment: Alignment.centerLeft,
                  widthFactor: standing.hits / plannedRounds,
                  child: ColoredBox(color: bar),
                ),
              ),
              Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: context.appSpacing.verticalMd,
                ),
                child: Row(
                  children: [
                    ConstrainedBox(
                      constraints: const BoxConstraints(minWidth: 20),
                      child: AppText.body(
                        '${standing.place}',
                        color: text,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const HorizontalGap.small(),
                    Expanded(
                      child: compact
                          ? Row(
                              children: [
                                Flexible(child: name),
                                if (!alone) ...[
                                  const HorizontalGap.small(),
                                  Flexible(child: second),
                                ],
                              ],
                            )
                          : Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [name, if (!alone) second],
                            ),
                    ),
                    const HorizontalGap.small(),
                    AppText.heading2('${standing.hits}', color: text),
                    const HorizontalGap.small(),
                    Icon(
                      missed ? Icons.close : Icons.check,
                      size: 28,
                      color: tapped
                          ? text
                          : missed
                          ? colors.textMuted
                          : colors.success,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
