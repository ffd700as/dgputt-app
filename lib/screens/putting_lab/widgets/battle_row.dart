import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/horizontal_gap.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/models/battle_entry.dart';
import 'package:dgputt/screens/putting_lab/widgets/lab_option.dart';
import 'package:dgputt/services/putting_lab/round_taps.dart';
import 'package:material_ui/material_ui.dart';

/// Where a putter stands: its place, its hits, and how far its bar goes, 0
/// to 1.
typedef RowScore = ({int place, int hits, double part});

/// One putter in a round where all are thrown at once. Every tap adds a miss
/// or a hit.
class BattleRow extends StatelessWidget {
  const BattleRow({
    super.key,
    required this.id,
    required this.entry,
    required this.option,
    required this.score,
    required this.taps,
    required this.compact,
    required this.onTap,
    required this.barDuration,
  });

  final String id;
  final BattleEntry entry;

  /// Its number among the options, for the letter it has without a place.
  final int option;

  /// Null while the results are hidden.
  final RowScore? score;
  final RoundTaps taps;

  /// Name and plastic on one line, for many putters.
  final bool compact;
  final VoidCallback? onTap;
  final Duration barDuration;

  /// More than this don't fit as dots.
  static const int _mostDots = 5;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final RowScore? score = this.score;
    final BorderRadius radius = BorderRadius.circular(
      context.appDimensions.radiusCard,
    );
    final int tapped = taps.tapsOf(id);
    final bool misses = taps.tap == BattleTap.misses;
    final Color strong = misses ? colors.error : colors.success;
    final bool many = taps.puttsEach > 1;
    // One putt fills the row. With more, the dots tell how many.
    final bool filled = tapped > 0 && !many;
    final Color background = tapped == 0
        ? colors.surface
        : many
        ? Color.alphaBlend(strong.withValues(alpha: 0.16), colors.surface)
        : strong;
    final Color text = !filled
        ? colors.textPrimary
        : misses
        ? colors.onError
        : colors.onSuccess;
    final Color bar = filled
        ? colors.shadow.withValues(alpha: 0.18)
        : context.gameColors.puttingLab.withValues(alpha: 0.24);
    final bool missed = taps.hitsOf(id) == 0;
    final String said = many
        ? '$tapped of ${taps.puttsEach} ${misses ? 'missed' : 'in'}'
        : missed
        ? 'missed'
        : 'in';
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
      label: [
        entry.name,
        if (score != null) ...['${score.hits} hits', 'place ${score.place}'],
        said,
      ].join(', '),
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
              if (score != null)
                Positioned.fill(
                  child: AnimatedFractionallySizedBox(
                    duration: barDuration,
                    curve: Curves.easeOut,
                    alignment: Alignment.centerLeft,
                    widthFactor: score.part,
                    child: ColoredBox(color: bar),
                  ),
                ),
              Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: context.appSpacing.verticalMd,
                ),
                child: Row(
                  children: [
                    if (score == null)
                      LabOptionBadge(option)
                    else
                      ConstrainedBox(
                        constraints: const BoxConstraints(minWidth: 20),
                        child: AppText.body(
                          '${score.place}',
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
                    if (many) _count(context, said, tapped, strong),
                    if (score != null) ...[
                      if (many) const HorizontalGap.small(),
                      ConstrainedBox(
                        constraints: BoxConstraints(minWidth: many ? 36 : 0),
                        child: AppText.heading2(
                          '${score.hits}',
                          color: text,
                          textAlign: TextAlign.end,
                        ),
                      ),
                    ],
                    if (!many) ...[
                      const HorizontalGap.small(),
                      Icon(
                        missed ? Icons.close : Icons.check,
                        size: 28,
                        color: filled
                            ? text
                            : missed
                            ? colors.textMuted
                            : colors.success,
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// `2 of 5 missed`, with a dot for every putt. Only one of them when there
  /// is little room.
  Widget _count(BuildContext context, String said, int tapped, Color strong) {
    final bool dots = taps.puttsEach <= _mostDots;
    return SizedBox(
      width: 88,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerRight,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            if (!compact || !dots)
              AppText.bodySmall(said, fontWeight: FontWeight.w600),
            if (!compact && dots) const VerticalGap.tiny(),
            if (dots)
              Row(
                spacing: context.appSpacing.verticalXs,
                children: [
                  for (int i = 0; i < taps.puttsEach; i++)
                    Container(
                      width: 14,
                      height: 14,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: i < tapped ? strong : null,
                        border: Border.all(
                          color: i < tapped
                              ? strong
                              : context.appColors.textMuted,
                          width: 2,
                        ),
                      ),
                    ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}
