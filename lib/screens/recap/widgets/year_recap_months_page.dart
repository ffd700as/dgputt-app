import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/models/year_recap.dart';
import 'package:dgputt/screens/recap/widgets/year_recap_parts.dart';
import 'package:dgputt/utils/recap_format.dart';
import 'package:material_ui/material_ui.dart';

/// Putts per month, with the top month picked out.
class YearRecapMonthsPage extends StatelessWidget {
  const YearRecapMonthsPage({super.key, required this.year});

  final YearRecap year;

  static const double _chartHeight = 180;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final top = year.monthPutts[year.topMonth - 1];
    final best = year.bestMonth;
    return YearRecapPage(
      title: 'Month by month',
      children: [
        YearRecapPanel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AppText.bodySmall('Putts'),
              const VerticalGap.small(),
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  for (final (i, putts) in year.monthPutts.indexed)
                    Expanded(
                      child: Semantics(
                        label: '${recapMonthName(i + 1)}: $putts putts',
                        excludeSemantics: true,
                        child: Column(
                          children: [
                            Container(
                              height: top == 0 ? 0 : _chartHeight * putts / top,
                              margin: const EdgeInsets.symmetric(horizontal: 3),
                              decoration: BoxDecoration(
                                color: i + 1 == year.topMonth
                                    ? colors.primary
                                    : colors.ctaPrimary,
                                borderRadius: const BorderRadius.vertical(
                                  top: Radius.circular(3),
                                ),
                              ),
                            ),
                            const VerticalGap.tiny(),
                            AppText.label(recapMonthName(i + 1)[0]),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
        YearRecapStatRow(
          stats: [
            YearRecapStat(
              value: recapMonthName(year.topMonth),
              label: 'most putts, ${recapNumber(top)}',
            ),
            if (best != null)
              YearRecapStat(
                value: recapMonthName(best.month),
                label:
                    'best ${best.isC1x ? 'C1X' : 'hit rate'}, '
                    '${best.pct.round()}%',
              ),
          ],
        ),
      ],
    );
  }
}
