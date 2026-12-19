import 'package:material_ui/material_ui.dart';

import '../../design_system/app_theme_extension.dart';

AppBarTheme appBarThemeData(ThemeData theme) {
  final colors = theme.appColors;
  final text = theme.appText;

  return AppBarTheme(
    backgroundColor: colors.background,
    foregroundColor: colors.onBackground,
    elevation: 0,
    centerTitle: false,
    toolbarHeight: 69,
    titleTextStyle: text.heading2,
  );
}
