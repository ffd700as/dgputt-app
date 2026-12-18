import 'package:material_ui/material_ui.dart';

import '../../design_system/app_theme_extension.dart';

InputDecorationTheme inputDecorationTheme(ThemeData theme) {
  const borderRadius = BorderRadius.all(Radius.circular(8));
  final appColors = theme.appColors;
  final appText = theme.appText;

  OutlineInputBorder outline(Color color, double width) {
    return OutlineInputBorder(
      borderRadius: borderRadius,
      borderSide: BorderSide(color: color, width: width),
    );
  }

  final labelStyle = appText.bodySmall.copyWith(
    fontWeight: FontWeight.w600,
    color: appColors.textPrimary,
  );

  return InputDecorationTheme(
    filled: true,
    fillColor: appColors.surface,
    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
    labelStyle: labelStyle,
    floatingLabelStyle: labelStyle,
    hintStyle: appText.bodySmall.copyWith(
      color: appColors.textPrimary.withValues(alpha: 0.6),
    ),
    helperStyle: appText.label.copyWith(
      color: appColors.textPrimary.withValues(alpha: 0.8),
    ),
    errorStyle: appText.label.copyWith(
      color: appColors.error,
      fontWeight: FontWeight.w600,
    ),
    enabledBorder: outline(appColors.textPrimary.withValues(alpha: 0.2), 1),
    focusedBorder: outline(appColors.secondary, 2),
    errorBorder: outline(appColors.error, 2),
    focusedErrorBorder: outline(appColors.error, 2),
    floatingLabelBehavior: FloatingLabelBehavior.auto,
  );
}
