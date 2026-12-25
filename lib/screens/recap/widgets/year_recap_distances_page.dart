import 'package:dgputt/components/games/share/recap_parts.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/horizontal_gap.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/models/recap.dart';
import 'package:dgputt/screens/recap/widgets/year_recap_parts.dart';
import 'package:dgputt/utils/recap_format.dart';
import 'package:material_ui/material_ui.dart';

/// The hit rate per distance as bars, with the year before marked on them, and
/// the distance that rose the most.
class YearRecapDistancesPage extends StatelessWidget {
  const YearRecapDistancesPage({super.key, required this.recap});

  final Recap recap;

  static const double _barHeight = 20;
  static const double _markWidth = 3;

  @override
  Widget build(BuildContext context) {
    final improved = recap.mostImproved;
    return YearRecapPage(
      title: 'Your distances',
      children: [
        YearRecapPanel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AppText.bodySmall('Hit rate'),
              Table(
                defaultVerticalAlignment: TableCellVerticalAlignment.middle,
                defaultColumnWidth: const IntrinsicColumnWidth(),
                columnWidths: const {1: FlexColumnWidth()},
                children: [for (final row in recap.rows) _row(context, row)],
              ),
              if (recap.rows.any((row) => row.previousHitPct != null)) ...[
                const VerticalGap.small(),
                Row(
                  children: [
                    _mark(context, height: 16),
                    const HorizontalGap.small(),
                    AppText.bodySmall(recap.previousName),
                  ],
                ),
              ],
            ],
          ),
        ),
        if (improved != null)
          YearRecapStat(
            icon: Icons.trending_up,
            iconColor: context.appColors.success,
            value: improved.distance,
            label: 'most improved',
            change: RecapChange.forHitPct(improved.hitPctGain),
          ),
      ],
    );
  }

  TableRow _row(BuildContext context, RecapRow row) => TableRow(
    children: [
      AppText.body(row.distance, fontWeight: FontWeight.bold),
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
        child: _bar(context, row),
      ),
      AppText.body(
        '${row.hitPct.round()}%',
        textAlign: TextAlign.right,
        fontWeight: FontWeight.bold,
      ),
      Padding(
        padding: const EdgeInsets.only(left: 4),
        child:
            RecapChange.forHitPct(row.hitPctDelta) ?? const SizedBox.shrink(),
      ),
    ],
  );

  Widget _bar(BuildContext context, RecapRow row) {
    final colors = context.appColors;
    final previous = row.previousHitPct;
    final radius = BorderRadius.circular(4);
    return SizedBox(
      height: _barHeight + 6,
      child: Stack(
        alignment: Alignment.centerLeft,
        children: [
          Container(
            height: _barHeight,
            decoration: BoxDecoration(
              color: colors.textPrimary.withValues(alpha: 0.08),
              borderRadius: radius,
            ),
          ),
          FractionallySizedBox(
            widthFactor: row.hitPct / 100,
            child: Container(
              height: _barHeight,
              decoration: BoxDecoration(
                color: colors.ctaPrimary,
                borderRadius: radius,
              ),
            ),
          ),
          if (previous != null)
            Align(
              alignment: Alignment(previous / 50 - 1, 0),
              child: _mark(context, height: _barHeight + 6),
            ),
        ],
      ),
    );
  }

  /// The surface around it keeps it apart from the bar.
  Widget _mark(BuildContext context, {required double height}) => Container(
    width: _markWidth + 2,
    height: height,
    decoration: BoxDecoration(
      color: context.appColors.textPrimary,
      border: Border.symmetric(
        vertical: BorderSide(color: context.appColors.surface),
      ),
    ),
  );
}
