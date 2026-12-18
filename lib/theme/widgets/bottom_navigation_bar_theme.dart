import 'package:material_ui/material_ui.dart';

import '../../design_system/app_theme_extension.dart';

BottomNavigationBarThemeData bottomNavigationBarTheme(ThemeData theme) {
  final colors = theme.appColors;
  final text = theme.appText;

  return BottomNavigationBarThemeData(
    elevation: 2,
    selectedIconTheme: IconThemeData(opacity: 1, color: colors.secondary),
    unselectedIconTheme: IconThemeData(opacity: 1, color: colors.onSurface),
    selectedItemColor: colors.textPrimary,
    unselectedItemColor: colors.textPrimary.withValues(alpha: 0.9),
    type: BottomNavigationBarType.shifting,
    backgroundColor: colors.surface,
    selectedLabelStyle: text.bodySmall.copyWith(fontWeight: FontWeight.w600),
    unselectedLabelStyle: text.bodySmall,
  );
}
