import 'package:material_ui/material_ui.dart';

import 'app_theme_extension.dart';

enum _AppTextVariant { heading1, heading2, body, bodySmall, label }

class AppText extends StatelessWidget {
  const AppText._(
    this.text, {
    super.key,
    required _AppTextVariant variant,
    this.textAlign = TextAlign.start,
    this.color,
    this.fontWeight,
    this.maxLines,
    this.overflow,
  }) : _variant = variant;

  factory AppText.heading1(
    String text, {
    Key? key,
    BuildContext? context,
    TextAlign textAlign = TextAlign.start,
    Color? color,
    FontWeight? fontWeight,
    int? maxLines,
    TextOverflow? overflow,
  }) {
    return AppText._(
      text,
      key: key,
      variant: _AppTextVariant.heading1,
      textAlign: textAlign,
      color: color,
      fontWeight: fontWeight,
      maxLines: maxLines,
      overflow: overflow,
    );
  }

  factory AppText.heading2(
    String text, {
    Key? key,
    BuildContext? context,
    TextAlign textAlign = TextAlign.start,
    Color? color,
    FontWeight? fontWeight,
    int? maxLines,
    TextOverflow? overflow,
  }) {
    return AppText._(
      text,
      key: key,
      variant: _AppTextVariant.heading2,
      textAlign: textAlign,
      color: color,
      fontWeight: fontWeight,
      maxLines: maxLines,
      overflow: overflow,
    );
  }

  factory AppText.body(
    String text, {
    Key? key,
    BuildContext? context,
    TextAlign textAlign = TextAlign.start,
    Color? color,
    FontWeight? fontWeight,
    int? maxLines,
    TextOverflow? overflow,
  }) {
    return AppText._(
      text,
      key: key,
      variant: _AppTextVariant.body,
      textAlign: textAlign,
      color: color,
      fontWeight: fontWeight,
      maxLines: maxLines,
      overflow: overflow,
    );
  }

  factory AppText.bodySmall(
    String text, {
    Key? key,
    BuildContext? context,
    TextAlign textAlign = TextAlign.start,
    Color? color,
    FontWeight? fontWeight,
    int? maxLines,
    TextOverflow? overflow,
  }) {
    return AppText._(
      text,
      key: key,
      variant: _AppTextVariant.bodySmall,
      textAlign: textAlign,
      color: color,
      fontWeight: fontWeight,
      maxLines: maxLines,
      overflow: overflow,
    );
  }

  factory AppText.label(
    String text, {
    Key? key,
    BuildContext? context,
    TextAlign textAlign = TextAlign.start,
    Color? color,
    FontWeight? fontWeight,
    int? maxLines,
    TextOverflow? overflow,
  }) {
    return AppText._(
      text,
      key: key,
      variant: _AppTextVariant.label,
      textAlign: textAlign,
      color: color,
      fontWeight: fontWeight,
      maxLines: maxLines,
      overflow: overflow,
    );
  }

  final String text;
  final _AppTextVariant _variant;
  final TextAlign textAlign;
  final Color? color;
  final FontWeight? fontWeight;
  final int? maxLines;
  final TextOverflow? overflow;

  @override
  Widget build(BuildContext context) {
    final scaleFactor = MediaQuery.textScalerOf(context)
        .scale(1)
        .clamp(1.0, 1.3)
        .toDouble();

    final theme = context.appText;
    TextStyle baseStyle;
    switch (_variant) {
      case _AppTextVariant.heading1:
        baseStyle = theme.heading1;
        break;
      case _AppTextVariant.heading2:
        baseStyle = theme.heading2;
        break;
      case _AppTextVariant.body:
        baseStyle = theme.body;
        break;
      case _AppTextVariant.bodySmall:
        baseStyle = theme.bodySmall;
        break;
      case _AppTextVariant.label:
        baseStyle = theme.label;
        break;
    }

    final resolvedStyle = baseStyle.copyWith(
      color: color ?? baseStyle.color,
      fontWeight: fontWeight ?? baseStyle.fontWeight,
    );

    return Text(
      text,
      style: resolvedStyle,
      textAlign: textAlign,
      maxLines: maxLines,
      overflow: overflow,
      textScaler: TextScaler.linear(scaleFactor),
    );
  }
}
