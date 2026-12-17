import 'dart:ui' show FlutterView;

import 'package:dgputt/theme/widgets/app_bar_theme.dart';
import 'package:dgputt/theme/widgets/bottom_navigation_bar_theme.dart';
import 'package:dgputt/theme/widgets/bottom_sheet_theme.dart';
import 'package:dgputt/theme/widgets/card_theme.dart';
import 'package:dgputt/theme/widgets/checkbox_theme.dart';
import 'package:dgputt/theme/widgets/chip_theme.dart';
import 'package:dgputt/theme/widgets/data_table_theme.dart';
import 'package:dgputt/theme/widgets/date_picker_theme.dart';
import 'package:dgputt/theme/widgets/dialog_theme.dart';
import 'package:dgputt/theme/widgets/elevated_button_theme.dart';
import 'package:dgputt/theme/widgets/expansion_tile_theme.dart';
import 'package:dgputt/theme/widgets/floating_action_button_theme.dart';
import 'package:dgputt/theme/widgets/icon_theme.dart' as icon_theme_helper;
import 'package:dgputt/theme/widgets/input_decoration.dart';
import 'package:dgputt/theme/widgets/popup_menu_theme.dart';
import 'package:dgputt/theme/widgets/snack_bar_theme.dart';
import 'package:dgputt/theme/widgets/switch_theme.dart';
import 'package:dgputt/theme/widgets/text_selection_theme.dart';
import 'package:dgputt/theme/widgets/time_picker_theme.dart';
import 'package:dgputt/theme/widgets/toggle_buttons_theme.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../design_system/app_dimensions_theme.dart';
import '../design_system/app_colors_theme.dart';
import '../design_system/app_spacing_theme.dart';
import '../design_system/app_text_theme.dart';

ThemeData buildAppTheme(Brightness brightness, FlutterView view) {
  final isLight = brightness == Brightness.light;
  final baseColorScheme = isLight
      ? const ColorScheme.light()
      : const ColorScheme.dark();

  final base = ThemeData(
    brightness: brightness,
    splashColor: Colors.transparent,
    visualDensity: VisualDensity.adaptivePlatformDensity,
    useMaterial3: true,
    colorScheme: baseColorScheme,
  );

  // GoogleFonts.interTextTheme uses material_ui's TextTheme.
  final baseTextTheme = base.textTheme;
  final textTheme = TextTheme(
    displayLarge: GoogleFonts.inter(textStyle: baseTextTheme.displayLarge),
    displayMedium: GoogleFonts.inter(textStyle: baseTextTheme.displayMedium),
    displaySmall: GoogleFonts.inter(textStyle: baseTextTheme.displaySmall),
    headlineLarge: GoogleFonts.inter(textStyle: baseTextTheme.headlineLarge),
    headlineMedium: GoogleFonts.inter(textStyle: baseTextTheme.headlineMedium),
    headlineSmall: GoogleFonts.inter(textStyle: baseTextTheme.headlineSmall),
    titleLarge: GoogleFonts.inter(textStyle: baseTextTheme.titleLarge),
    titleMedium: GoogleFonts.inter(textStyle: baseTextTheme.titleMedium),
    titleSmall: GoogleFonts.inter(textStyle: baseTextTheme.titleSmall),
    bodyLarge: GoogleFonts.inter(textStyle: baseTextTheme.bodyLarge),
    bodyMedium: GoogleFonts.inter(textStyle: baseTextTheme.bodyMedium),
    bodySmall: GoogleFonts.inter(textStyle: baseTextTheme.bodySmall),
    labelLarge: GoogleFonts.inter(textStyle: baseTextTheme.labelLarge),
    labelMedium: GoogleFonts.inter(textStyle: baseTextTheme.labelMedium),
    labelSmall: GoogleFonts.inter(textStyle: baseTextTheme.labelSmall),
  );
  final colors = isLight ? AppColorsTheme.light() : AppColorsTheme.dark();

  final withExtensions = base.copyWith(
    textTheme: textTheme,
    extensions: <ThemeExtension<dynamic>>[
      colors,
      AppTextTheme.fromTextTheme(textTheme),
      AppSpacingTheme.standard(),
      AppDimensionsTheme.main(view),
    ],
  );

  final colorScheme = _appColorScheme(colors, brightness);

  final themed = withExtensions.copyWith(
    colorScheme: colorScheme,
    scaffoldBackgroundColor: colors.background,
    canvasColor: colors.surface,
    inputDecorationTheme: inputDecorationTheme(withExtensions),
    dataTableTheme: dataTableTheme(withExtensions),
    bottomNavigationBarTheme: bottomNavigationBarTheme(withExtensions),
    toggleButtonsTheme: toggleButtonsTheme(withExtensions),
    dialogTheme: dialogThemeData(withExtensions),
    floatingActionButtonTheme: floatingActionButtonTheme(withExtensions),
    datePickerTheme: datePickerTheme(withExtensions),
    timePickerTheme: timePickerTheme(withExtensions),
    chipTheme: chipTheme(withExtensions),
    popupMenuTheme: popupMenuTheme(withExtensions),
    expansionTileTheme: expansionTileTheme(withExtensions),
    cardTheme: cardThemeData(withExtensions),
    textSelectionTheme: textSelectionTheme(withExtensions),
    iconTheme: icon_theme_helper.iconTheme(withExtensions),
    appBarTheme: appBarThemeData(withExtensions),
    bottomSheetTheme: bottomSheetTheme(withExtensions),
    snackBarTheme: snackBarTheme(withExtensions),
    elevatedButtonTheme: elevatedButtonTheme(withExtensions),
    checkboxTheme: checkboxTheme(withExtensions),
    switchTheme: switchTheme(withExtensions),
  );

  return themed;
}

ThemeData theme(FlutterView view) => buildAppTheme(Brightness.light, view);

ThemeData darkTheme(FlutterView view) => buildAppTheme(Brightness.dark, view);

ColorScheme _appColorScheme(AppColorsTheme colors, Brightness brightness) {
  final base = brightness == Brightness.light
      ? const ColorScheme.light()
      : const ColorScheme.dark();
  return base.copyWith(
    primary: colors.primary,
    onPrimary: colors.onPrimary,
    secondary: colors.secondary,
    onSecondary: colors.onSecondary,
    error: colors.error,
    onError: colors.onError,
    surface: colors.surface,
    onSurface: colors.onSurface,
    tertiary: colors.ctaPrimary,
    onTertiary: colors.onCtaPrimary,
  );
}
