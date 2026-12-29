import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/horizontal_gap.dart';
import 'package:material_ui/material_ui.dart';

/// Numbered steps that explain how a game is played.
class HowToPlaySteps extends StatelessWidget {
  const HowToPlaySteps({super.key, required this.steps});

  final List<String> steps;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final spacing = context.appSpacing;
    return Column(
      children: [
        for (final (i, step) in steps.indexed)
          Padding(
            padding: EdgeInsets.only(bottom: spacing.verticalSm),
            child: Row(
              children: [
                Container(
                  width: spacing.verticalLg,
                  height: spacing.verticalLg,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: colors.primary,
                    shape: BoxShape.circle,
                  ),
                  child: AppText.bodySmall('${i + 1}', color: colors.onPrimary),
                ),
                const HorizontalGap.small(),
                Expanded(child: AppText.bodySmall(step)),
              ],
            ),
          ),
      ],
    );
  }
}
