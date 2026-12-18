import 'package:material_ui/material_ui.dart';
import 'package:dgputt/screens/progress/components/goals_helpers.dart';
import 'package:dgputt/screens/progress/components/goal_progress_bar.dart';
import 'package:dgputt/constants/constants.dart';
import 'package:dgputt/components/default_dialog.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/horizontal_gap.dart';

const TextStyle kRedHeaderT = TextStyle(
  fontSize: 24,
  fontWeight: FontWeight.bold,
  color: kRedC,
);

class DailyStreak extends StatelessWidget {
  final Map? totalUserData;
  const DailyStreak({super.key, this.totalUserData});

  @override
  Widget build(BuildContext context) {
    final streaks = calculateStreaks(totalUserData);
    final int current = streaks['current'] ?? 0;
    final int record = streaks['record'] ?? 0;
    final today = DateTime.now();
    final bool puttedToday =
        getDayPutts(
          totalUserData ?? {},
          today.year.toString(),
          today.month.toString(),
          today.day.toString(),
        ) >
        0;
    double containerWidth = context.appView.logicalWidth * 0.9;
    double percentFinished = (record == 0) ? 0 : current / record;
    Color barColor = context.appColors.secondary.withValues(
      alpha: percentFinished < .2
          ? .2
          : percentFinished >= .2 && percentFinished < 1
          ? percentFinished
          : 1,
    );
    TextStyle textStyle = (current > 0 && !puttedToday)
        ? kRedHeaderT
        : (percentFinished >= .7
              ? context.appText.heading2.copyWith(
                  color: context.appColors.onSecondary,
                )
              : context.appText.heading2);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8.0),
              child: Row(
                children: [
                  AppText.body('🔥 Daily streak', fontWeight: FontWeight.bold),
                  const HorizontalGap.tiny(),
                  InkWell(
                    onTap: () {
                      showDefaultDialog(
                        context: context,
                        title: 'Daily streak',
                        content: AppText.bodySmall(
                          "Number of days in a row with putts. The record is your all-time best streak.",
                        ),
                      );
                    },
                    child: const Icon(Icons.info_outline, size: 16),
                  ),
                ],
              ),
            ),
          ],
        ),
        Container(
          height: 80,
          width: containerWidth,
          decoration: BoxDecoration(
            color: context.appColors.surface,
            borderRadius: BorderRadius.circular(8),
          ),
          child: GoalProgressBar(
            percent: percentFinished,
            containerWidth: containerWidth,
            valueText: (current < record) ? '$current' : '$current ✅',
            barColor: barColor,
            textStyle: textStyle,
            endLabel: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  '$record',
                  style: percentFinished >= .98
                      ? context.appText.heading2.copyWith(
                          color: context.appColors.onSecondary,
                        )
                      : context.appText.heading2,
                ),
                Text(
                  'record'.toUpperCase(),
                  style: percentFinished >= .98
                      ? context.appText.label.copyWith(
                          color: context.appColors.onSecondary,
                        )
                      : context.appText.label,
                ),
              ],
            ),
          ),
        ),
        const VerticalGap.small(),
      ],
    );
  }
}
