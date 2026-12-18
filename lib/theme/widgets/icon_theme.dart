import 'package:material_ui/material_ui.dart';

import '../../design_system/app_theme_extension.dart';

IconThemeData iconTheme(ThemeData theme) {
  final colors = theme.appColors;

  return IconThemeData(size: 24, color: colors.textPrimary);
}
