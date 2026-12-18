import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:material_ui/material_ui.dart';

/// Switches that are on get the secondary colour as their track, on both
/// platforms (Switch.adaptive on iOS reads this too; without it the track is
/// iOS green). The off track is left to the platform defaults.
SwitchThemeData switchTheme(ThemeData theme) {
  final colors = theme.appColors;

  return SwitchThemeData(
    trackColor: WidgetStateProperty.resolveWith<Color?>(
      (Set<WidgetState> states) =>
          states.contains(WidgetState.selected) ? colors.secondary : null,
    ),
  );
}
