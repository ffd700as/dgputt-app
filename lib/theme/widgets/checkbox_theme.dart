import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:material_ui/material_ui.dart';

CheckboxThemeData checkboxTheme(ThemeData theme) {
  final colors = theme.appColors;
  final dimensions = theme.appDimensions;

  return CheckboxThemeData(
    fillColor: WidgetStateProperty.all<Color>(colors.secondary),
    checkColor: WidgetStateProperty.all<Color>(colors.onSecondary),
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(dimensions.radiusSmall),
    ),
  );
}
