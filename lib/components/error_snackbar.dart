import 'package:material_ui/material_ui.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';

dynamic showErrorSnackbar(String title, message, BuildContext context) {
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AppText.body(
            title,
            fontWeight: FontWeight.bold,
            color: context.appColors.onSecondary,
          ),
          AppText.bodySmall(message, color: context.appColors.onSecondary),
        ],
      ),
      backgroundColor: context.appColors.error,
    ),
  );
}
