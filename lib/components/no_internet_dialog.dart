import 'package:material_ui/material_ui.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';

dynamic showNoInternetDialog(BuildContext context) {
  showDialog(
    context: context,
    builder: (_) => AlertDialog(
      title: AppText.body('No Internet connection', context: context),
      content: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        mainAxisSize: MainAxisSize.min,
        children: [
          AppText.bodySmall('You do not have an Internet connection.'),
          AppText.bodySmall(
            'dgputt requires Internet connection to work properly.',
            fontWeight: FontWeight.bold,
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () {
            Navigator.of(context).pop();
          },
          style: TextButton.styleFrom(
            backgroundColor: context.appColors.success,
          ),
          child: AppText.body(
            'OK',
            fontWeight: FontWeight.bold,
            color: context.appColors.onSecondary,
          ),
        ),
      ],
    ),
  );
}
