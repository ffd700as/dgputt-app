import 'dart:ui';

/// Helpers that expose logical metrics and basic breakpoints for the app.
extension AppViewExtension on FlutterView {
  /// Logical width ignoring device pixel ratio.
  double get logicalWidth => physicalSize.width / devicePixelRatio;

  /// Logical height ignoring device pixel ratio.
  double get logicalHeight => physicalSize.height / devicePixelRatio;

  /// Logical width inside the safe area.
  double get logicalWidthSA =>
      logicalWidth -
      ((viewPadding.left + viewPadding.right) / devicePixelRatio);

  /// Logical height inside the safe area.
  double get logicalHeightSA =>
      logicalHeight -
      ((viewPadding.top + viewPadding.bottom) / devicePixelRatio);

  /// True when the safe-area width matches compact mobile devices (<360dp).
  bool get isSmallSmartphone => logicalWidthSA < 360;

  /// True for typical phones (<420dp safe-area width).
  bool get isRegularSmartphoneOrLess => logicalWidthSA < 420;

  /// True for phone-sized devices and compact tablets (<600dp safe-area width).
  bool get isSmallTabletOrLess => logicalWidthSA < 600;

  /// True for tablets up to medium size (<720dp safe-area width).
  bool get isRegularTabletOrLess => logicalWidthSA < 720;
}
