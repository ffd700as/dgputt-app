import 'package:dgputt/design_system/app_button.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/screens/home/home.dart';
import 'package:material_ui/material_ui.dart';

dynamic showExitDialog(BuildContext context) {
  final colors = context.appColors;
  showDialog(
    context: context,
    builder: (_) => AlertDialog(
      content: AppText.body(
        'Are you sure you want to exit?\nAll data from this round will be lost.',
        context: context,
        color: colors.textPrimary,
      ),
      title: AppText.heading2(
        'Exit',
        context: context,
        color: colors.textPrimary,
      ),
      actions: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AppButton.text(
              label: 'Cancel',
              onPressed: () {
                Navigator.of(context).pop();
              },
            ),
            const VerticalGap.medium(),
            AppButton.destructive(
              label: 'Exit',
              onPressed: () {
                Navigator.pushAndRemoveUntil(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const Home(btmNavBarIndex: 2),
                  ),
                  (route) => false,
                );
              },
            ),
          ],
        ),
      ],
    ),
  );
}
