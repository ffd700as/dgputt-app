import 'package:material_ui/material_ui.dart';

import '../../design_system/app_theme_extension.dart';

ExpansionTileThemeData expansionTileTheme(ThemeData theme) {
  final colors = theme.appColors;

  return ExpansionTileThemeData(
    backgroundColor: colors.surface,
    collapsedBackgroundColor: colors.surface,
    textColor: colors.onSurface,
    iconColor: colors.onSurface,
    collapsedIconColor: colors.onSurface,
    collapsedTextColor: colors.onSurface,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(16),
      side: BorderSide(color: colors.surface),
    ),
    collapsedShape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(16),
      side: BorderSide(color: colors.surface),
    ),
    childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
  );
}
