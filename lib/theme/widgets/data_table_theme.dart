import 'package:material_ui/material_ui.dart';

import '../../design_system/app_theme_extension.dart';

DataTableThemeData dataTableTheme(ThemeData theme) {
  final colors = theme.appColors;
  final text = theme.appText;

  return DataTableThemeData(
    headingRowColor: WidgetStateProperty.all(colors.secondary),
    dataRowColor: WidgetStateProperty.all(colors.surface),
    dividerThickness: 0,
    dataTextStyle: text.bodySmall.copyWith(color: colors.textPrimary),
    headingTextStyle: text.body.copyWith(
      fontWeight: FontWeight.w700,
      color: colors.textOnSecondary,
    ),
  );
}
