import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/horizontal_gap.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/providers/league/active_league/stats_comparison.dart';
import 'package:dgputt/services/league/league_stats_totals_service.dart';
import 'package:material_ui/material_ui.dart';

/// The boxes at the top of the Stats tab: putts, events and hit percentage,
/// then C1 core, C1 edge and C1X next to [comparison].
class StatsSummary extends StatelessWidget {
  const StatsSummary({
    super.key,
    required this.totals,
    required this.comparison,
  });

  final LeagueStatsTotals totals;
  final StatsComparison? comparison;

  @override
  Widget build(BuildContext context) {
    final PuttTotals you = totals.player;
    if (you.putts == 0) return const SizedBox.shrink();
    final StatsComparison? comparison = this.comparison;
    final PuttTotals? other = comparison?.putts;
    final colors = context.appColors;

    return Column(
      children: [
        _BoxRow([
          _Box(value: '${you.putts}', label: 'Putts', color: colors.info),
          _Box(
            value: '${totals.events.length}',
            label: 'Events',
            color: colors.info,
          ),
          _Box(
            value: _percent(you.hitPercent),
            label: 'Hits',
            color: colors.info,
          ),
        ]),
        // Needs putts from every distance a score is made of.
        if ((you.c1Core ?? you.c1Edge) != null) ...[
          const VerticalGap.small(),
          _BoxRow([
            for (final (String label, double? mine, double? theirs) in [
              ('C1 core', you.c1Core, other?.c1Core),
              ('C1 edge', you.c1Edge, other?.c1Edge),
              ('C1X', you.c1x, other?.c1x),
            ])
              _Box(
                value: _percent(mine),
                label: label,
                note: comparison == null
                    ? null
                    : '${comparison.shortLabel} ${_percent(theirs)}',
                color: colors.warning,
              ),
          ]),
        ],
      ],
    );
  }

  static String _percent(double? value) =>
      value == null ? '-' : '${value.round()}%';
}

class _BoxRow extends StatelessWidget {
  const _BoxRow(this.boxes);

  final List<Widget> boxes;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (final (int i, Widget box) in boxes.indexed) ...[
          if (i > 0) const HorizontalGap.small(),
          Expanded(child: box),
        ],
      ],
    );
  }
}

class _Box extends StatelessWidget {
  const _Box({
    required this.value,
    required this.label,
    required this.color,
    this.note,
  });

  final String value;
  final String label;
  final String? note;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final String? note = this.note;
    return MergeSemantics(
      child: Container(
        padding: context.appDimensions.paddingMedium,
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(context.appDimensions.radiusCard),
        ),
        child: Column(
          children: [
            _line(AppText.heading2(value, maxLines: 1)),
            _line(
              AppText.bodySmall(
                label.toUpperCase(),
                fontWeight: FontWeight.w600,
                maxLines: 1,
              ),
            ),
            if (note != null) _line(AppText.bodySmall(note, maxLines: 1)),
          ],
        ),
      ),
    );
  }

  /// Shrinks a long number or large text instead of cutting it off.
  Widget _line(Widget text) => FittedBox(fit: BoxFit.scaleDown, child: text);
}
