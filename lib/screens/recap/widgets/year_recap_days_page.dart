import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/horizontal_gap.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/models/year_recap.dart';
import 'package:dgputt/screens/recap/widgets/year_recap_parts.dart';
import 'package:dgputt/utils/recap_format.dart';
import 'package:material_ui/material_ui.dart';

/// Every day of the year, a row per month, with the putting days filled in:
/// the stronger the color, the more putts.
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
    final levels = year.dayLevels;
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
                  _month(context, month, biggest.key, levels),
                const VerticalGap.small(),
                _legend(context),
              ],
            ),
          ),
        ),
        YearRecapStatRow(
          stats: [
            YearRecapStat(
              icon: Icons.local_fire_department,
              iconColor: context.gameColors.twenty,
              value: '$streak ${streak == 1 ? 'day' : 'days'}',
              label: 'longest streak',
            ),
            YearRecapStat(
              icon: Icons.emoji_events,
              iconColor: context.gameColors.froysa,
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

  Widget _legend(BuildContext context) => Row(
    mainAxisAlignment: MainAxisAlignment.end,
    children: [
      AppText.label('Fewer'),
      const HorizontalGap.tiny(),
      for (var level = 1; level <= 3; level++)
        Container(
          width: 12,
          height: 12,
          margin: const EdgeInsets.symmetric(horizontal: 1),
          decoration: BoxDecoration(
            color: _levelColor(context, level),
            borderRadius: BorderRadius.circular(2),
          ),
        ),
      const HorizontalGap.tiny(),
      AppText.label('More putts'),
    ],
  );

  Color _levelColor(BuildContext context, int level) => Color.alphaBlend(
    context.appColors.success.withValues(
      alpha: switch (level) {
        1 => 0.35,
        2 => 0.65,
        _ => 1,
      },
    ),
    context.appColors.surface,
  );

  Widget _month(
    BuildContext context,
    int month,
    DateTime biggest,
    Map<DateTime, int> levels,
  ) {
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
                          context,
                          DateTime(start.year, month, number),
                          biggest,
                          levels,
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
    BuildContext context,
    DateTime day,
    DateTime biggest,
    Map<DateTime, int> levels,
  ) {
    if (day == biggest) return context.appColors.primary;
    final level = levels[day];
    return level == null
        ? context.appColors.textPrimary.withValues(alpha: 0.08)
        : _levelColor(context, level);
  }
}
