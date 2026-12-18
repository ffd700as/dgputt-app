import 'package:material_ui/material_ui.dart';

import '../../design_system/app_theme_extension.dart';

DatePickerThemeData datePickerTheme(ThemeData theme) {
  final colors = theme.appColors;
  final text = theme.appText;

  return DatePickerThemeData(
    cancelButtonStyle: TextButton.styleFrom(
      foregroundColor: colors.ctaPrimary,
      textStyle: text.body.copyWith(fontWeight: FontWeight.w600),
    ),
    confirmButtonStyle: TextButton.styleFrom(
      foregroundColor: colors.onCtaPrimary,
      backgroundColor: colors.ctaPrimary,
      textStyle: text.body.copyWith(fontWeight: FontWeight.w600),
    ),
    todayForegroundColor: WidgetStatePropertyAll(colors.onSurface),
    todayBackgroundColor: WidgetStatePropertyAll(colors.surface),
  );
}
