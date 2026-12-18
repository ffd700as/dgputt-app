import 'dart:ui' show FlutterView, lerpDouble;

import 'package:material_ui/material_ui.dart';

import 'app_view_extensions.dart';

/// Captures shared radii and paddings that benefit from light responsiveness.
class AppDimensionsTheme extends ThemeExtension<AppDimensionsTheme> {
  const AppDimensionsTheme({
    required this.radiusSmall,
    required this.radiusMedium,
    required this.radiusLarge,
    required this.radiusButton,
    required this.radiusCard,
    required this.radiusSheet,
    required this.paddingSmall,
    required this.paddingMedium,
    required this.paddingLarge,
    required this.paddingPage,
    required this.paddingCard,
    required this.paddingButton,
    required this.paddingButtonCompact,
    required this.paddingButtonText,
    required this.paddingButtonTextCompact,
    required this.buttonHeight,
    required this.buttonHeightCompact,
  });

  final double radiusSmall;
  final double radiusMedium;
  final double radiusLarge;
  final double radiusButton;
  final double radiusCard;
  final double radiusSheet;

  final EdgeInsets paddingSmall;
  final EdgeInsets paddingMedium;
  final EdgeInsets paddingLarge;
  final EdgeInsets paddingPage;
  final EdgeInsets paddingCard;
  final EdgeInsets paddingButton;
  final EdgeInsets paddingButtonCompact;
  final double buttonHeight;
  final double buttonHeightCompact;
  final EdgeInsets paddingButtonText;
  final EdgeInsets paddingButtonTextCompact;

  factory AppDimensionsTheme.main(FlutterView view) {
    final isSmallPhone = view.isSmallSmartphone;
    final isRegularPhoneOrLess = view.isRegularSmartphoneOrLess;
    final isSmallTabletOrLess = view.isSmallTabletOrLess;
    final isRegularTabletOrLess = view.isRegularTabletOrLess;

    final bool isTabletOrGreater = !isSmallTabletOrLess;
    final bool isLargeTabletOrGreater = !isRegularTabletOrLess;

    final double pageHorizontal = isSmallPhone
        ? 16.0
        : isRegularPhoneOrLess
        ? 20.0
        : isSmallTabletOrLess
        ? 24.0
        : 28.0;
    final double pageVertical = isSmallPhone ? 16.0 : 24.0;

    final double cardPaddingValue = isSmallPhone
        ? 12.0
        : isTabletOrGreater
        ? 20.0
        : 16.0;
    final double buttonHorizontal = isSmallPhone
        ? 18.0
        : isLargeTabletOrGreater
        ? 24.0
        : 20.0;
    final double textButtonHorizontal = isSmallPhone
        ? 10.0
        : isLargeTabletOrGreater
        ? 14.0
        : 12.0;
    final double buttonHorizontalCompact = buttonHorizontal - 6.0;
    final double textButtonHorizontalCompact = textButtonHorizontal - 4.0;
    const double buttonVertical = 12.0;
    const double buttonVerticalCompact = 8.0;
    final double buttonHeightCompact = isSmallPhone ? 38.0 : 40.0;

    return AppDimensionsTheme(
      radiusSmall: isSmallPhone ? 4.0 : 6.0,
      radiusMedium: isSmallPhone ? 8.0 : 10.0,
      radiusLarge: isSmallPhone ? 12.0 : 14.0,
      radiusButton: isLargeTabletOrGreater ? 20.0 : 16.0,
      radiusCard: isSmallPhone
          ? 12.0
          : isTabletOrGreater
          ? 18.0
          : 14.0,
      radiusSheet: isSmallPhone
          ? 20.0
          : isTabletOrGreater
          ? 28.0
          : 24.0,
      paddingSmall: const EdgeInsets.all(4.0),
      paddingMedium: const EdgeInsets.all(8.0),
      paddingLarge: const EdgeInsets.all(12.0),
      paddingPage: EdgeInsets.symmetric(
        horizontal: pageHorizontal,
        vertical: pageVertical,
      ),
      paddingCard: EdgeInsets.all(cardPaddingValue),
      paddingButton: EdgeInsets.symmetric(
        horizontal: buttonHorizontal,
        vertical: buttonVertical,
      ),
      paddingButtonCompact: EdgeInsets.symmetric(
        horizontal: buttonHorizontalCompact,
        vertical: buttonVerticalCompact,
      ),
      paddingButtonText: EdgeInsets.symmetric(
        horizontal: textButtonHorizontal,
        vertical: buttonVertical,
      ),
      paddingButtonTextCompact: EdgeInsets.symmetric(
        horizontal: textButtonHorizontalCompact,
        vertical: buttonVerticalCompact,
      ),
      buttonHeight: 48.0,
      buttonHeightCompact: buttonHeightCompact,
    );
  }

  @override
  AppDimensionsTheme copyWith({
    double? radiusSmall,
    double? radiusMedium,
    double? radiusLarge,
    double? radiusButton,
    double? radiusCard,
    double? radiusSheet,
    EdgeInsets? paddingSmall,
    EdgeInsets? paddingMedium,
    EdgeInsets? paddingLarge,
    EdgeInsets? paddingPage,
    EdgeInsets? paddingCard,
    EdgeInsets? paddingButton,
    EdgeInsets? paddingButtonCompact,
    EdgeInsets? paddingButtonText,
    EdgeInsets? paddingButtonTextCompact,
    double? buttonHeight,
    double? buttonHeightCompact,
  }) {
    return AppDimensionsTheme(
      radiusSmall: radiusSmall ?? this.radiusSmall,
      radiusMedium: radiusMedium ?? this.radiusMedium,
      radiusLarge: radiusLarge ?? this.radiusLarge,
      radiusButton: radiusButton ?? this.radiusButton,
      radiusCard: radiusCard ?? this.radiusCard,
      radiusSheet: radiusSheet ?? this.radiusSheet,
      paddingSmall: paddingSmall ?? this.paddingSmall,
      paddingMedium: paddingMedium ?? this.paddingMedium,
      paddingLarge: paddingLarge ?? this.paddingLarge,
      paddingPage: paddingPage ?? this.paddingPage,
      paddingCard: paddingCard ?? this.paddingCard,
      paddingButton: paddingButton ?? this.paddingButton,
      paddingButtonCompact: paddingButtonCompact ?? this.paddingButtonCompact,
      paddingButtonText: paddingButtonText ?? this.paddingButtonText,
      paddingButtonTextCompact:
          paddingButtonTextCompact ?? this.paddingButtonTextCompact,
      buttonHeight: buttonHeight ?? this.buttonHeight,
      buttonHeightCompact: buttonHeightCompact ?? this.buttonHeightCompact,
    );
  }

  @override
  AppDimensionsTheme lerp(
    covariant ThemeExtension<AppDimensionsTheme>? other,
    double t,
  ) {
    if (other is! AppDimensionsTheme) {
      return this;
    }

    return AppDimensionsTheme(
      radiusSmall: lerpDouble(radiusSmall, other.radiusSmall, t) ?? radiusSmall,
      radiusMedium:
          lerpDouble(radiusMedium, other.radiusMedium, t) ?? radiusMedium,
      radiusLarge: lerpDouble(radiusLarge, other.radiusLarge, t) ?? radiusLarge,
      radiusButton:
          lerpDouble(radiusButton, other.radiusButton, t) ?? radiusButton,
      radiusCard: lerpDouble(radiusCard, other.radiusCard, t) ?? radiusCard,
      radiusSheet: lerpDouble(radiusSheet, other.radiusSheet, t) ?? radiusSheet,
      paddingSmall:
          EdgeInsets.lerp(paddingSmall, other.paddingSmall, t) ?? paddingSmall,
      paddingMedium:
          EdgeInsets.lerp(paddingMedium, other.paddingMedium, t) ??
          paddingMedium,
      paddingLarge:
          EdgeInsets.lerp(paddingLarge, other.paddingLarge, t) ?? paddingLarge,
      paddingPage:
          EdgeInsets.lerp(paddingPage, other.paddingPage, t) ?? paddingPage,
      paddingCard:
          EdgeInsets.lerp(paddingCard, other.paddingCard, t) ?? paddingCard,
      paddingButton:
          EdgeInsets.lerp(paddingButton, other.paddingButton, t) ??
          paddingButton,
      paddingButtonCompact:
          EdgeInsets.lerp(
            paddingButtonCompact,
            other.paddingButtonCompact,
            t,
          ) ??
          paddingButtonCompact,
      paddingButtonText:
          EdgeInsets.lerp(paddingButtonText, other.paddingButtonText, t) ??
          paddingButtonText,
      paddingButtonTextCompact:
          EdgeInsets.lerp(
            paddingButtonTextCompact,
            other.paddingButtonTextCompact,
            t,
          ) ??
          paddingButtonTextCompact,
      buttonHeight:
          lerpDouble(buttonHeight, other.buttonHeight, t) ?? buttonHeight,
      buttonHeightCompact:
          lerpDouble(buttonHeightCompact, other.buttonHeightCompact, t) ??
          buttonHeightCompact,
    );
  }
}
