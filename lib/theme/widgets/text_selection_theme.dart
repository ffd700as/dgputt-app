import 'package:material_ui/material_ui.dart';

import '../../design_system/app_theme_extension.dart';

TextSelectionThemeData textSelectionTheme(ThemeData theme) {
  final colors = theme.appColors;

  return TextSelectionThemeData(
    cursorColor: colors.textPrimary,
    selectionColor: colors.secondary.withValues(alpha: 0.3),
    selectionHandleColor: colors.textPrimary,
  );
}
