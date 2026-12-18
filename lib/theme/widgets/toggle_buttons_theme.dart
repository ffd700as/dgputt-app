import 'package:material_ui/material_ui.dart';

import '../../design_system/app_theme_extension.dart';

ToggleButtonsThemeData toggleButtonsTheme(ThemeData theme) {
  final colors = theme.appColors;
  final text = theme.appText;

  return ToggleButtonsThemeData(
    borderRadius: BorderRadius.circular(10),
    fillColor: colors.ctaPrimary,
    selectedColor: colors.onCtaPrimary,
    color: colors.textPrimary,
    borderWidth: 0,
    constraints: const BoxConstraints(minHeight: 44, minWidth: 84),
    textStyle: text.body.copyWith(fontWeight: FontWeight.w600),
    disabledColor: colors.textMuted,
  );
}
