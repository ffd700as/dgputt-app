import 'package:material_ui/material_ui.dart';

import '../../design_system/app_theme_extension.dart';

SnackBarThemeData snackBarTheme(ThemeData theme) {
  final colors = theme.appColors;
  final text = theme.appText;

  return SnackBarThemeData(
    behavior: SnackBarBehavior.floating,
    backgroundColor: colors.surface,
    contentTextStyle: text.bodySmall.copyWith(color: colors.textPrimary),
    actionTextColor: colors.secondary,
    showCloseIcon: true,
    closeIconColor: colors.textPrimary,
  );
}
