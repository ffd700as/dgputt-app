import 'package:material_ui/material_ui.dart';

import '../../design_system/app_theme_extension.dart';

CardThemeData cardThemeData(ThemeData theme) {
  final colors = theme.appColors;

  return CardThemeData(
    color: colors.surface,
    surfaceTintColor: colors.surface,
    elevation: 1,
    margin: const EdgeInsets.symmetric(horizontal: 2, vertical: 4),
  );
}
