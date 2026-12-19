import 'dart:ui' show lerpDouble;

import 'package:material_ui/material_ui.dart';

/// Captures shared spacing and motion tokens in the design system.
class AppSpacingTheme extends ThemeExtension<AppSpacingTheme> {
  const AppSpacingTheme({
    required this.verticalXs,
    required this.verticalSm,
    required this.verticalMd,
    required this.verticalLg,
    required this.verticalXl,
    required this.verticalXxl,
    required this.animationDuration,
  });

  final double verticalXs;
  final double verticalSm;
  final double verticalMd;
  final double verticalLg;
  final double verticalXl;
  final double verticalXxl;
  final Duration animationDuration;

  /// Standard spacing scale aligned with VerticalGap:
  /// tiny(4), small(8), medium(16), large(24), xLarge(32).
  factory AppSpacingTheme.standard() => const AppSpacingTheme(
    verticalXs: 4, // VerticalGap.tiny
    verticalSm: 8, // VerticalGap.small
    verticalMd: 16, // VerticalGap.medium
    verticalLg: 24, // VerticalGap.large
    verticalXl: 32, // VerticalGap.xLarge
    verticalXxl: 40, // “ekstra stor” om du trenger det
    animationDuration: Duration(milliseconds: 200),
  );

  @override
  AppSpacingTheme copyWith({
    double? verticalXs,
    double? verticalSm,
    double? verticalMd,
    double? verticalLg,
    double? verticalXl,
    double? verticalXxl,
    Duration? animationDuration,
  }) {
    return AppSpacingTheme(
      verticalXs: verticalXs ?? this.verticalXs,
      verticalSm: verticalSm ?? this.verticalSm,
      verticalMd: verticalMd ?? this.verticalMd,
      verticalLg: verticalLg ?? this.verticalLg,
      verticalXl: verticalXl ?? this.verticalXl,
      verticalXxl: verticalXxl ?? this.verticalXxl,
      animationDuration: animationDuration ?? this.animationDuration,
    );
  }

  @override
  AppSpacingTheme lerp(ThemeExtension<AppSpacingTheme>? other, double t) {
    if (other is! AppSpacingTheme) {
      return this;
    }

    return AppSpacingTheme(
      verticalXs: lerpDouble(verticalXs, other.verticalXs, t) ?? verticalXs,
      verticalSm: lerpDouble(verticalSm, other.verticalSm, t) ?? verticalSm,
      verticalMd: lerpDouble(verticalMd, other.verticalMd, t) ?? verticalMd,
      verticalLg: lerpDouble(verticalLg, other.verticalLg, t) ?? verticalLg,
      verticalXl: lerpDouble(verticalXl, other.verticalXl, t) ?? verticalXl,
      verticalXxl: lerpDouble(verticalXxl, other.verticalXxl, t) ?? verticalXxl,
      animationDuration: Duration(
        milliseconds:
            (lerpDouble(
                      animationDuration.inMilliseconds.toDouble(),
                      other.animationDuration.inMilliseconds.toDouble(),
                      t,
                    ) ??
                    animationDuration.inMilliseconds.toDouble())
                .round(),
      ),
    );
  }
}
