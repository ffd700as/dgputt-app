import 'package:material_ui/material_ui.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';

dynamic showNoFutureSnackbar(BuildContext context) {
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AppText.body(
            'We can\'t show you the future...',
            fontWeight: FontWeight.bold,
            color: context.appColors.onSecondary,
          ),
          AppText.bodySmall(
            '... which might as well be for the best.',
            color: context.appColors.onSecondary,
          ),
        ],
      ),
      backgroundColor: context.appColors.error,
    ),
  );
}
