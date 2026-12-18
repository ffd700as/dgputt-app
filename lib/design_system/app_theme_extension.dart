import 'dart:ui';

import 'package:material_ui/material_ui.dart';

import 'app_colors_theme.dart';
import 'app_dimensions_theme.dart';
import 'app_spacing_theme.dart';
import 'app_text_theme.dart';
export 'game_colors.dart';
export 'app_view_extensions.dart';

extension AppTheme on ThemeData {
  AppColorsTheme get appColors => extension<AppColorsTheme>()!;
  AppTextTheme get appText => extension<AppTextTheme>()!;
  AppSpacingTheme get appSpacing => extension<AppSpacingTheme>()!;
  AppDimensionsTheme get appDimensions => extension<AppDimensionsTheme>()!;
}

extension AppThemeContext on BuildContext {
  AppColorsTheme get appColors => Theme.of(this).appColors;
  AppTextTheme get appText => Theme.of(this).appText;
  AppSpacingTheme get appSpacing => Theme.of(this).appSpacing;
  AppDimensionsTheme get appDimensions => Theme.of(this).appDimensions;

  /// Access the current FlutterView with DS helpers (logicalWidth, breakpoints, etc.).
  FlutterView get appView => View.of(this);
}
