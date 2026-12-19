import 'package:material_ui/material_ui.dart';

import '../../design_system/app_theme_extension.dart';

ChipThemeData chipTheme(ThemeData theme) {
  final colors = theme.appColors;
  final text = theme.appText;

  return ChipThemeData(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
    labelStyle: text.bodySmall,
    backgroundColor: colors.surface,
    selectedColor: colors.secondary.withAlpha(80),
    disabledColor: colors.surface.withAlpha(60),
    secondarySelectedColor: colors.secondary,
    showCheckmark: false,
    side: BorderSide(color: colors.textMuted),
    surfaceTintColor: colors.surface,
  );
}
