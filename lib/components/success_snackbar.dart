import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:material_ui/material_ui.dart';

dynamic showSuccessSnackbar(String title, message, BuildContext context) {
  final colors = context.appColors;
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AppText.body(
            title,
            context: context,
            fontWeight: FontWeight.bold,
            color: colors.onCtaPrimary,
          ),
          AppText.bodySmall(
            message,
            context: context,
            color: colors.onCtaPrimary,
          ),
        ],
      ),
      backgroundColor: colors.success,
    ),
  );
}
