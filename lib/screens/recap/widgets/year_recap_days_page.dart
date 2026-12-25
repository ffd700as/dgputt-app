import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/models/year_recap.dart';
import 'package:dgputt/screens/recap/widgets/year_recap_parts.dart';
import 'package:dgputt/utils/recap_format.dart';
import 'package:material_ui/material_ui.dart';

/// Every day of the year, a row per month, with the putting days filled in.
class YearRecapDaysPage extends StatelessWidget {
  const YearRecapDaysPage({super.key, required this.year, required this.start});

  final YearRecap year;

  /// First day of the year.
  final DateTime start;

  @override
  Widget build(BuildContext context) {
    final biggest = year.biggestDay!;
    final streak = year.longestStreak;
    final weekday = year.favoriteWeekday;
    return YearRecapPage(
      title: 'Your putting days',
      children: [
        YearRecapPanel(
          child: Semantics(
            label: '${year.dayPutts.length} days with putts',
            excludeSemantics: true,
            child: Column(
              children: [
                for (var month = 1; month <= 12; month++)
                  _month(context, month, biggest.key),
              ],
            ),
          ),
        ),
        YearRecapStatRow(
          stats: [
            YearRecapStat(
              value: '$streak ${streak == 1 ? 'day' : 'days'}',
              label: 'longest streak',
            ),
            YearRecapStat(
              value: '${recapNumber(biggest.value)} putts',
              label:
                  'biggest day, ${biggest.key.day} '
                  '${recapMonthName(biggest.key.month).substring(0, 3)}',
            ),
          ],
        ),
        if (weekday != null)
          AppText.body(
            'You putted most often on ${recapWeekdayName(weekday)}s',
            textAlign: TextAlign.center,
          ),
      ],
    );
  }

  Widget _month(BuildContext context, int month, DateTime biggest) {
    final colors = context.appColors;
    final days = DateTime(start.year, month + 1, 0).day;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          SizedBox(
            width: 18,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: AppText.label(recapMonthName(month)[0]),
            ),
          ),
          // Always 31 wide, so the same date lines up in every month.
          for (var number = 1; number <= 31; number++)
            Expanded(
              child: Container(
                height: 14,
                margin: const EdgeInsets.symmetric(horizontal: 0.75),
                decoration: BoxDecoration(
                  color: number > days
                      ? null
                      : _color(
                          colors.primary,
                          colors.success,
                          colors.textPrimary.withValues(alpha: 0.08),
                          DateTime(start.year, month, number),
                          biggest,
                        ),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Color _color(
    Color top,
    Color putted,
    Color empty,
    DateTime day,
    DateTime biggest,
  ) {
    if (day == biggest) return top;
    return year.dayPutts.containsKey(day) ? putted : empty;
  }
}
