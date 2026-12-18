import 'package:material_ui/material_ui.dart';

import '../../design_system/app_theme_extension.dart';

ElevatedButtonThemeData elevatedButtonTheme(ThemeData theme) {
  final colors = theme.appColors;
  final text = theme.appText;

  return ElevatedButtonThemeData(
    style: FilledButton.styleFrom(
      minimumSize: const Size.fromHeight(48),
      backgroundColor: colors.ctaPrimary,
      foregroundColor: colors.onCtaPrimary,
      textStyle: text.body.copyWith(fontWeight: FontWeight.w600),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    ),
  );
}
