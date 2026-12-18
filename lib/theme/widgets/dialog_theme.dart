import 'package:material_ui/material_ui.dart';

import '../../design_system/app_theme_extension.dart';

DialogThemeData dialogThemeData(ThemeData theme) {
  final colors = theme.appColors;
  final text = theme.appText;

  return DialogThemeData(
    backgroundColor: colors.surface,
    surfaceTintColor: colors.surface,
    actionsPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
    titleTextStyle: text.heading2,
    contentTextStyle: text.body,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
  );
}
