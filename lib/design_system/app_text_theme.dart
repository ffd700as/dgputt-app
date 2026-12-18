import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';

const _legacyTextColor = Color(0xFF212121);
const _legacyHeading1 = TextStyle(
  fontSize: 32,
  color: _legacyTextColor,
  fontWeight: FontWeight.bold,
);
const _legacyHeading2 = TextStyle(
  fontSize: 22,
  color: _legacyTextColor,
  fontWeight: FontWeight.bold,
);
const _legacyBody = TextStyle(fontSize: 16, color: _legacyTextColor);
const _legacyBodySmall = TextStyle(fontSize: 12, color: _legacyTextColor);
const _legacyLabel = TextStyle(fontSize: 8, color: _legacyTextColor);

/// Provides semantic access to the legacy text-style constants.
class AppTextTheme extends ThemeExtension<AppTextTheme> {
  const AppTextTheme({
    required this.heading1,
    required this.heading2,
    required this.body,
    required this.bodySmall,
    required this.label,
  });

  final TextStyle heading1;
  final TextStyle heading2;
  final TextStyle body;
  final TextStyle bodySmall;
  final TextStyle label;

  factory AppTextTheme.fromLegacyConstants() => const AppTextTheme(
    heading1: _legacyHeading1,
    heading2: _legacyHeading2,
    body: _legacyBody,
    bodySmall: _legacyBodySmall,
    label: _legacyLabel,
  );

  factory AppTextTheme.fromTextTheme(TextTheme textTheme) {
    final heading1Base = (textTheme.headlineMedium ?? _legacyHeading1).copyWith(
      fontSize: 26,
      fontWeight: FontWeight.w700,
    );
    final heading2Base =
        (textTheme.titleLarge ?? textTheme.titleMedium ?? _legacyHeading2)
            .copyWith(fontSize: 20, fontWeight: FontWeight.w600);
    final bodyBase =
        (textTheme.bodyLarge ?? textTheme.bodyMedium ?? _legacyBody).copyWith(
          fontSize: 16,
          fontWeight: FontWeight.w500,
        );
    final bodySmallBase =
        (textTheme.bodyMedium ?? textTheme.bodySmall ?? _legacyBodySmall)
            .copyWith(fontSize: 13, fontWeight: FontWeight.w500);
    final labelBase =
        (textTheme.labelSmall ?? textTheme.bodySmall ?? _legacyLabel).copyWith(
          fontSize: 12,
          fontWeight: FontWeight.w500,
        );

    return AppTextTheme(
      heading1: GoogleFonts.bricolageGrotesque(textStyle: heading1Base),
      heading2: GoogleFonts.bricolageGrotesque(textStyle: heading2Base),
      body: GoogleFonts.inter(textStyle: bodyBase),
      bodySmall: GoogleFonts.inter(textStyle: bodySmallBase),
      label: GoogleFonts.inter(textStyle: labelBase),
    );
  }

  /// Temporary alias while other code migrates.
  factory AppTextTheme.fromConstants() => AppTextTheme.fromLegacyConstants();

  @override
  AppTextTheme copyWith({
    TextStyle? heading1,
    TextStyle? heading2,
    TextStyle? body,
    TextStyle? bodySmall,
    TextStyle? label,
  }) {
    return AppTextTheme(
      heading1: heading1 ?? this.heading1,
      heading2: heading2 ?? this.heading2,
      body: body ?? this.body,
      bodySmall: bodySmall ?? this.bodySmall,
      label: label ?? this.label,
    );
  }

  @override
  AppTextTheme lerp(ThemeExtension<AppTextTheme>? other, double t) {
    if (other is! AppTextTheme) {
      return this;
    }

    return AppTextTheme(
      heading1: TextStyle.lerp(heading1, other.heading1, t) ?? heading1,
      heading2: TextStyle.lerp(heading2, other.heading2, t) ?? heading2,
      body: TextStyle.lerp(body, other.body, t) ?? body,
      bodySmall: TextStyle.lerp(bodySmall, other.bodySmall, t) ?? bodySmall,
      label: TextStyle.lerp(label, other.label, t) ?? label,
    );
  }
}
