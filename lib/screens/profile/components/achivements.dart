import 'package:material_ui/material_ui.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';

class Acchievements extends StatelessWidget {
  const Acchievements({super.key});

  @override
  Widget build(BuildContext context) {
    final List<Map<String, dynamic>> achivements = [
      {
        'title': '1000',
        'color': context.gameColors.fifty,
        'textStyle': context.appText.heading1.copyWith(
          color: context.appColors.onSecondary,
        ),
      },
      {
        'title': '500',
        'color': context.appColors.primary,
        'textStyle': context.appText.heading1,
      },
      {
        'title': 'Survive',
        'color': context.gameColors.hundred,
        'textStyle': context.appText.heading1.copyWith(
          color: context.appColors.onSecondary,
        ),
      },
      {
        'title': 'League',
        'color': context.gameColors.jyly,
        'textStyle': context.appText.heading1.copyWith(
          color: context.appColors.onSecondary,
        ),
      },
      {
        'title': 'Custom Tag',
        'color': context.gameColors.shuffle,
        'textStyle': context.appText.heading1.copyWith(
          color: context.appColors.onSecondary,
        ),
      },
      {
        'title': 'Liked News',
        'color': context.gameColors.twenty,
        'textStyle': context.appText.heading1.copyWith(
          color: context.appColors.onSecondary,
        ),
      },
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Card(
          elevation: 0,
          child: Container(
            height: 60,
            width: double.infinity,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              color: context.appColors.primary,
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8.0),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  AppText.body('dgputt points', fontWeight: FontWeight.bold),
                  Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      AppText.heading2('27600'),
                      AppText.bodySmall(
                        'Level 21',
                        fontWeight: FontWeight.bold,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
        const VerticalGap.small(),
        GridView.builder(
          shrinkWrap: true,
          itemCount: achivements.length,
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 6,
            childAspectRatio: 1,
            crossAxisSpacing: 8,
            mainAxisSpacing: 8,
          ),
          itemBuilder: (BuildContext context, int index) {
            return Container(
              padding: const EdgeInsets.all(8),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: achivements[index]['title'] == '500'
                    ? achivements[index]['color']
                    : achivements[index]['color'].withValues(alpha: 0.4),
                borderRadius: BorderRadius.circular(50),
              ),
              child: FittedBox(
                child: Text(
                  achivements[index]['title'] == '500'
                      ? achivements[index]['title']
                      : '?',
                  style: achivements[index]['textStyle'],
                ),
              ),
            );
          },
        ),
      ],
    );
  }
}
