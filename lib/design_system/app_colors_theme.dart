import 'package:material_ui/material_ui.dart';

/// Application color palette backed by semantic tokens tuned for accessibility.
class AppColorsTheme extends ThemeExtension<AppColorsTheme> {
  const AppColorsTheme({
    required this.primary,
    required this.onPrimary,
    required this.secondary,
    required this.onSecondary,
    required this.background,
    required this.onBackground,
    required this.surface,
    required this.onSurface,
    required this.surfaceMuted,
    required this.surfaceMutedStrong,
    required this.error,
    required this.onError,
    required this.success,
    required this.onSuccess,
    required this.successMuted,
    required this.successMutedStrong,
    required this.warning,
    required this.info,
    required this.textPrimary,
    required this.textMuted,
    required this.ctaPrimary,
    required this.onCtaPrimary,
    required this.errorMuted,
    required this.link,
    required this.gameStormputt,
    required this.gameTwenty,
    required this.gameFifty,
    required this.gameHundred,
    required this.gameJyly,
    required this.gameJylyLong,
    required this.gameRunsjo,
    required this.gameShuffle,
    required this.gameAim,
    required this.gameSurvival,
    required this.gameFroysa,
    required this.gameCornhole,
    required this.gameCornholeAccent,
    required this.gameSevens,
    required this.gameStreak,
    required this.gamePuttingLab,
    required this.roundHighlight,
    required this.shadow,
  });

  final Color primary;
  final Color onPrimary;
  final Color secondary;
  final Color onSecondary;
  final Color background;
  final Color onBackground;
  final Color surface;
  final Color onSurface;
  final Color surfaceMuted;
  final Color surfaceMutedStrong;
  final Color error;
  final Color onError;
  final Color success;
  final Color onSuccess;
  final Color successMuted;
  final Color successMutedStrong;
  final Color warning;
  final Color info;
  final Color textPrimary;
  final Color textMuted;
  final Color ctaPrimary;
  final Color onCtaPrimary;
  final Color errorMuted;
  final Color link;
  final Color gameStormputt;
  final Color gameTwenty;
  final Color gameFifty;
  final Color gameHundred;
  final Color gameJyly;
  final Color gameJylyLong;
  final Color gameRunsjo;
  final Color gameShuffle;
  final Color gameAim;
  final Color gameSurvival;
  final Color gameFroysa;
  final Color gameCornhole;
  final Color gameCornholeAccent;
  final Color gameSevens;
  final Color gameStreak;
  final Color gamePuttingLab;
  final Color roundHighlight;

  /// Drop shadow for something sitting on content the theme does not own,
  /// such as the pin on a map or a glyph over a photo.
  ///
  /// Dark in both themes on purpose. A shadow that followed the theme turned
  /// pale in dark mode, where it is over the same satellite imagery as in
  /// light mode and still needs to separate the glyph from it.
  final Color shadow;

  /// Backwards-compatible aliases used in the legacy codebase.
  Color get textOnPrimary => onPrimary;
  Color get textOnSecondary => onSecondary;

  static const Color _primaryYellow = Color(0xFFFDD700);
  static const Color _ctaBlue = Color(0xFF4280AD);
  static const Color _secondaryBlue = Color(0xFF2DA4FA);
  static const Color _background = Color(0xFFF8F8F8);
  static const Color _surface = Color(0xFFFFFFFF);
  static const Color _textPrimary = Color(0xFF212121);
  static const Color _textMuted = Color(0xFF8B8B8B);
  static const Color _successGreen = Color(0xFF009E73);
  static const Color _warningOrange = Color(0xFFFF9900);
  static const Color _infoBlue = Color(0xFF4280AD);
  static const Color _errorRed = Color(0xFFCC3311);
  static const Color _linkBlue = Color(0xFF000DFF);
  static const Color _stormputtBlue = Color(0xFF778DA5);
  static const Color _twentyBurnt = Color(0xFFBB3E03);
  static const Color _fiftyRed = Color(0xFFDC3545);
  static const Color _hundredGreen = Color(0xFF38C757);
  static const Color _jylyGray = Color(0xFF4B4B4B);
  static const Color _shuffleBlue = Color(0xFF1E3A8A);
  static const Color _aimOrange = Color(0xFFE85D04);
  static const Color _aimOrangeDark = Color(0xFFFF8C42);
  static const Color _runsjoTeal = Color(0xFF17A2B8);
  static const Color _survivalPurple = Color(0xFF6F42C1);
  static const Color _froysaAmber = Color(0xFFEE9B00);
  static const Color _cornholePrimary = Color(0xFFFF6A62);
  static const Color _cornholeAccent = Color(0xFF6BA1FF);
  static const Color _sevensTeal = Color(0xFF0D9488);
  static const Color _roundOrange = Color(0xFFFF914D);
  static const Color _twentyBurntDark = Color(0xFFFB7232);
  static const Color _fiftyRedDark = Color(0xFFE87B86);
  static const Color _hundredGreenDark = Color(0xFF7DDA91);
  static const Color _jylyGrayDark = Color(0xFF8A8A8A);
  static const Color _shuffleBlueDark = Color(0xFF486DD7);
  static const Color _runsjoTealDark = Color(0xFF4FD4E9);
  static const Color _survivalPurpleDark = Color(0xFFA184D6);
  static const Color _froysaAmberDark = Color(0xFFFFC14E);
  static const Color _cornholePrimaryDark = Color(0xFFFE9E98);
  static const Color _cornholeAccentDark = Color(0xFF9EC1FF);
  static const Color _sevensTealDark = Color(0xFF2DD4BF);
  static const Color _streakOrange = Color(0xFFFF6B35);
  static const Color _streakOrangeDark = Color(0xFFFF9A73);
  static const Color _puttingLabPurple = Color(0xFFA6188A);
  static const Color _puttingLabPurpleDark = Color(0xFFE77BD0);
  static const Color _roundOrangeDark = Color(0xFFFFB78B);

  static const Color _darkBackground = Color(0xFF121212);
  static const Color _darkSurface = Color(0xFF1E1E1E);
  static const Color _darkTextPrimary = Color(0xFFF5F5F5);
  static const Color _darkTextMuted = Color(0xFFB0B0B0);
  static const Color _darkOnPrimary = Color(0xFF101010);
  static const Color _darkSecondaryBlue = Color(0xFF1F7ED1);
  static const Color _darkCtaBlue = Color(0xFF2C6DD3);

  static const Color _shadow = Color(0x61000000);

  static final AppColorsTheme _light = AppColorsTheme(
    primary: _primaryYellow,
    onPrimary: _textPrimary,
    secondary: _secondaryBlue,
    onSecondary: Colors.white,
    background: _background,
    onBackground: _textPrimary,
    surface: _surface,
    onSurface: _textPrimary,
    surfaceMuted: _surface.withValues(alpha: 0.3),
    surfaceMutedStrong: _surface.withValues(alpha: 0.4),
    error: _errorRed,
    onError: Colors.white,
    success: _successGreen,
    onSuccess: Colors.white,
    successMuted: _successGreen.withValues(alpha: 0.1),
    successMutedStrong: _successGreen.withValues(alpha: 0.2),
    warning: _warningOrange,
    info: _infoBlue,
    textPrimary: _textPrimary,
    textMuted: _textMuted,
    ctaPrimary: _ctaBlue,
    onCtaPrimary: Colors.white,
    errorMuted: _errorRed.withValues(alpha: 0.1),
    link: _linkBlue,
    gameStormputt: _stormputtBlue,
    gameTwenty: _twentyBurnt,
    gameFifty: _fiftyRed,
    gameHundred: _hundredGreen,
    gameJyly: _jylyGray,
    gameJylyLong: _jylyGray,
    gameRunsjo: _runsjoTeal,
    gameShuffle: _shuffleBlue,
    gameAim: _aimOrange,
    gameSurvival: _survivalPurple,
    gameFroysa: _froysaAmber,
    gameCornhole: _cornholePrimary,
    gameCornholeAccent: _cornholeAccent,
    gameSevens: _sevensTeal,
    gameStreak: _streakOrange,
    gamePuttingLab: _puttingLabPurple,
    roundHighlight: _roundOrange,
    shadow: _shadow,
  );

  static final AppColorsTheme _dark = AppColorsTheme(
    primary: _primaryYellow,
    onPrimary: _darkOnPrimary,
    secondary: _darkSecondaryBlue,
    onSecondary: Colors.white,
    background: _darkBackground,
    onBackground: _darkTextPrimary,
    surface: _darkSurface,
    onSurface: _darkTextPrimary,
    surfaceMuted: _darkSurface.withValues(alpha: 0.7),
    surfaceMutedStrong: _darkSurface.withValues(alpha: 0.9),
    error: _errorRed,
    onError: Colors.white,
    success: _successGreen,
    onSuccess: Colors.white,
    successMuted: _successGreen.withValues(alpha: 0.2),
    successMutedStrong: _successGreen.withValues(alpha: 0.3),
    warning: _warningOrange,
    info: _infoBlue,
    textPrimary: _darkTextPrimary,
    textMuted: _darkTextMuted,
    ctaPrimary: _darkCtaBlue,
    onCtaPrimary: Colors.white,
    errorMuted: _errorRed.withValues(alpha: 0.2),
    link: _linkBlue,
    gameStormputt: _stormputtBlue,
    gameTwenty: _twentyBurntDark,
    gameFifty: _fiftyRedDark,
    gameHundred: _hundredGreenDark,
    gameJyly: _jylyGrayDark,
    gameJylyLong: _jylyGrayDark,
    gameRunsjo: _runsjoTealDark,
    gameShuffle: _shuffleBlueDark,
    gameAim: _aimOrangeDark,
    gameSurvival: _survivalPurpleDark,
    gameFroysa: _froysaAmberDark,
    gameCornhole: _cornholePrimaryDark,
    gameCornholeAccent: _cornholeAccentDark,
    gameSevens: _sevensTealDark,
    gameStreak: _streakOrangeDark,
    gamePuttingLab: _puttingLabPurpleDark,
    roundHighlight: _roundOrangeDark,
    shadow: _shadow,
  );

  factory AppColorsTheme.light() => _light;
  factory AppColorsTheme.dark() => _dark;

  @override
  AppColorsTheme copyWith({
    Color? primary,
    Color? onPrimary,
    Color? secondary,
    Color? onSecondary,
    Color? background,
    Color? onBackground,
    Color? surface,
    Color? onSurface,
    Color? surfaceMuted,
    Color? surfaceMutedStrong,
    Color? error,
    Color? onError,
    Color? success,
    Color? onSuccess,
    Color? successMuted,
    Color? successMutedStrong,
    Color? warning,
    Color? info,
    Color? textPrimary,
    Color? textMuted,
    Color? ctaPrimary,
    Color? onCtaPrimary,
    Color? errorMuted,
    Color? link,
    Color? gameStormputt,
    Color? gameTwenty,
    Color? gameFifty,
    Color? gameHundred,
    Color? gameJyly,
    Color? gameJylyLong,
    Color? gameRunsjo,
    Color? gameShuffle,
    Color? gameAim,
    Color? gameSurvival,
    Color? gameFroysa,
    Color? gameCornhole,
    Color? gameCornholeAccent,
    Color? gameSevens,
    Color? gameStreak,
    Color? gamePuttingLab,
    Color? roundHighlight,
    Color? shadow,
  }) {
    return AppColorsTheme(
      primary: primary ?? this.primary,
      onPrimary: onPrimary ?? this.onPrimary,
      secondary: secondary ?? this.secondary,
      onSecondary: onSecondary ?? this.onSecondary,
      background: background ?? this.background,
      onBackground: onBackground ?? this.onBackground,
      surface: surface ?? this.surface,
      onSurface: onSurface ?? this.onSurface,
      surfaceMuted: surfaceMuted ?? this.surfaceMuted,
      surfaceMutedStrong: surfaceMutedStrong ?? this.surfaceMutedStrong,
      error: error ?? this.error,
      onError: onError ?? this.onError,
      success: success ?? this.success,
      onSuccess: onSuccess ?? this.onSuccess,
      successMuted: successMuted ?? this.successMuted,
      successMutedStrong: successMutedStrong ?? this.successMutedStrong,
      warning: warning ?? this.warning,
      info: info ?? this.info,
      textPrimary: textPrimary ?? this.textPrimary,
      textMuted: textMuted ?? this.textMuted,
      ctaPrimary: ctaPrimary ?? this.ctaPrimary,
      onCtaPrimary: onCtaPrimary ?? this.onCtaPrimary,
      errorMuted: errorMuted ?? this.errorMuted,
      link: link ?? this.link,
      gameStormputt: gameStormputt ?? this.gameStormputt,
      gameTwenty: gameTwenty ?? this.gameTwenty,
      gameFifty: gameFifty ?? this.gameFifty,
      gameHundred: gameHundred ?? this.gameHundred,
      gameJyly: gameJyly ?? this.gameJyly,
      gameJylyLong: gameJylyLong ?? this.gameJylyLong,
      gameRunsjo: gameRunsjo ?? this.gameRunsjo,
      gameShuffle: gameShuffle ?? this.gameShuffle,
      gameAim: gameAim ?? this.gameAim,
      gameSurvival: gameSurvival ?? this.gameSurvival,
      gameFroysa: gameFroysa ?? this.gameFroysa,
      gameCornhole: gameCornhole ?? this.gameCornhole,
      gameCornholeAccent: gameCornholeAccent ?? this.gameCornholeAccent,
      gameSevens: gameSevens ?? this.gameSevens,
      gameStreak: gameStreak ?? this.gameStreak,
      gamePuttingLab: gamePuttingLab ?? this.gamePuttingLab,
      roundHighlight: roundHighlight ?? this.roundHighlight,
      shadow: shadow ?? this.shadow,
    );
  }

  @override
  AppColorsTheme lerp(ThemeExtension<AppColorsTheme>? other, double t) {
    if (other is! AppColorsTheme) {
      return this;
    }

    return AppColorsTheme(
      primary: Color.lerp(primary, other.primary, t) ?? primary,
      onPrimary: Color.lerp(onPrimary, other.onPrimary, t) ?? onPrimary,
      secondary: Color.lerp(secondary, other.secondary, t) ?? secondary,
      onSecondary: Color.lerp(onSecondary, other.onSecondary, t) ?? onSecondary,
      background: Color.lerp(background, other.background, t) ?? background,
      onBackground:
          Color.lerp(onBackground, other.onBackground, t) ?? onBackground,
      surface: Color.lerp(surface, other.surface, t) ?? surface,
      onSurface: Color.lerp(onSurface, other.onSurface, t) ?? onSurface,
      surfaceMuted:
          Color.lerp(surfaceMuted, other.surfaceMuted, t) ?? surfaceMuted,
      surfaceMutedStrong:
          Color.lerp(surfaceMutedStrong, other.surfaceMutedStrong, t) ??
          surfaceMutedStrong,
      error: Color.lerp(error, other.error, t) ?? error,
      onError: Color.lerp(onError, other.onError, t) ?? onError,
      success: Color.lerp(success, other.success, t) ?? success,
      onSuccess: Color.lerp(onSuccess, other.onSuccess, t) ?? onSuccess,
      successMuted:
          Color.lerp(successMuted, other.successMuted, t) ?? successMuted,
      successMutedStrong:
          Color.lerp(successMutedStrong, other.successMutedStrong, t) ??
          successMutedStrong,
      warning: Color.lerp(warning, other.warning, t) ?? warning,
      info: Color.lerp(info, other.info, t) ?? info,
      textPrimary: Color.lerp(textPrimary, other.textPrimary, t) ?? textPrimary,
      textMuted: Color.lerp(textMuted, other.textMuted, t) ?? textMuted,
      ctaPrimary: Color.lerp(ctaPrimary, other.ctaPrimary, t) ?? ctaPrimary,
      onCtaPrimary:
          Color.lerp(onCtaPrimary, other.onCtaPrimary, t) ?? onCtaPrimary,
      errorMuted: Color.lerp(errorMuted, other.errorMuted, t) ?? errorMuted,
      link: Color.lerp(link, other.link, t) ?? link,
      gameStormputt:
          Color.lerp(gameStormputt, other.gameStormputt, t) ?? gameStormputt,
      gameTwenty: Color.lerp(gameTwenty, other.gameTwenty, t) ?? gameTwenty,
      gameFifty: Color.lerp(gameFifty, other.gameFifty, t) ?? gameFifty,
      gameHundred: Color.lerp(gameHundred, other.gameHundred, t) ?? gameHundred,
      gameJyly: Color.lerp(gameJyly, other.gameJyly, t) ?? gameJyly,
      gameJylyLong:
          Color.lerp(gameJylyLong, other.gameJylyLong, t) ?? gameJylyLong,
      gameRunsjo: Color.lerp(gameRunsjo, other.gameRunsjo, t) ?? gameRunsjo,
      gameShuffle: Color.lerp(gameShuffle, other.gameShuffle, t) ?? gameShuffle,
      gameAim: Color.lerp(gameAim, other.gameAim, t) ?? gameAim,
      gameSurvival:
          Color.lerp(gameSurvival, other.gameSurvival, t) ?? gameSurvival,
      gameFroysa: Color.lerp(gameFroysa, other.gameFroysa, t) ?? gameFroysa,
      gameCornhole:
          Color.lerp(gameCornhole, other.gameCornhole, t) ?? gameCornhole,
      gameCornholeAccent:
          Color.lerp(gameCornholeAccent, other.gameCornholeAccent, t) ??
          gameCornholeAccent,
      gameSevens: Color.lerp(gameSevens, other.gameSevens, t) ?? gameSevens,
      gameStreak: Color.lerp(gameStreak, other.gameStreak, t) ?? gameStreak,
      gamePuttingLab:
          Color.lerp(gamePuttingLab, other.gamePuttingLab, t) ?? gamePuttingLab,
      roundHighlight:
          Color.lerp(roundHighlight, other.roundHighlight, t) ?? roundHighlight,
      shadow: Color.lerp(shadow, other.shadow, t) ?? shadow,
    );
  }
}
