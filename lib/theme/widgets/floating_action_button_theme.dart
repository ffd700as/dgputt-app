import 'package:material_ui/material_ui.dart';

import '../../design_system/app_theme_extension.dart';

FloatingActionButtonThemeData floatingActionButtonTheme(ThemeData theme) {
  final colors = theme.appColors;

  return FloatingActionButtonThemeData(
    backgroundColor: colors.ctaPrimary,
    foregroundColor: colors.onCtaPrimary,
    elevation: 8,
    shape: const CircleBorder(),
    splashColor: colors.onCtaPrimary.withValues(alpha: 0.3),
  );
}
