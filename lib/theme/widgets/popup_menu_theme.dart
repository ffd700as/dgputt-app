import 'package:material_ui/material_ui.dart';

import '../../design_system/app_theme_extension.dart';

PopupMenuThemeData popupMenuTheme(ThemeData theme) {
  final colors = theme.appColors;
  final text = theme.appText;

  return PopupMenuThemeData(
    color: colors.surface,
    surfaceTintColor: colors.surface,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    textStyle: text.bodySmall.copyWith(color: colors.textPrimary),
  );
}
