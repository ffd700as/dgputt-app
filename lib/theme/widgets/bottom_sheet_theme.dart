import 'package:material_ui/material_ui.dart';

import '../../design_system/app_theme_extension.dart';

BottomSheetThemeData bottomSheetTheme(ThemeData theme) {
  final colors = theme.appColors;

  return BottomSheetThemeData(
    modalElevation: 8,
    elevation: 4,
    backgroundColor: colors.surface,
    modalBackgroundColor: Colors.transparent,
  );
}
