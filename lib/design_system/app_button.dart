import 'package:material_ui/material_ui.dart';

import 'app_theme_extension.dart';

/// Design-system button for dgputt. Use the factory constructors
/// (primary, secondary, ghost, outlined, text, destructive) instead of raw Material buttons.
class AppButton extends StatelessWidget {
  const AppButton._({
    required this.label,
    required this.onPressed,
    required this.isLoading,
    required this.disabled,
    required this._variant,
    this.size = AppButtonSize.regular,
    this.icon,
    this.width,
  });

  /// Primary CTA button.
  factory AppButton.primary({
    required String label,
    required VoidCallback? onPressed,
    bool isLoading = false,
    bool disabled = false,
    IconData? icon,
    double? width,
    AppButtonSize size = AppButtonSize.regular,
  }) {
    return AppButton._(
      label: label,
      onPressed: onPressed,
      isLoading: isLoading,
      disabled: disabled,
      variant: _AppButtonVariant.primary,
      icon: icon,
      width: width,
      size: size,
    );
  }

  /// Secondary supporting action.
  factory AppButton.secondary({
    required String label,
    required VoidCallback? onPressed,
    bool isLoading = false,
    bool disabled = false,
    IconData? icon,
    double? width,
    AppButtonSize size = AppButtonSize.regular,
  }) {
    return AppButton._(
      label: label,
      onPressed: onPressed,
      isLoading: isLoading,
      disabled: disabled,
      variant: _AppButtonVariant.secondary,
      icon: icon,
      width: width,
      size: size,
    );
  }

  /// Neutral action with an outline.
  factory AppButton.outlined({
    required String label,
    required VoidCallback? onPressed,
    bool isLoading = false,
    bool disabled = false,
    IconData? icon,
    double? width,
    AppButtonSize size = AppButtonSize.regular,
  }) {
    return AppButton._(
      label: label,
      onPressed: onPressed,
      isLoading: isLoading,
      disabled: disabled,
      variant: _AppButtonVariant.outlined,
      icon: icon,
      width: width,
      size: size,
    );
  }

  /// Low-emphasis text button.
  factory AppButton.text({
    required String label,
    required VoidCallback? onPressed,
    bool isLoading = false,
    bool disabled = false,
    IconData? icon,
    double? width,
    AppButtonSize size = AppButtonSize.regular,
  }) {
    return AppButton._(
      label: label,
      onPressed: onPressed,
      isLoading: isLoading,
      disabled: disabled,
      variant: _AppButtonVariant.text,
      icon: icon,
      width: width,
      size: size,
    );
  }

  /// Destructive action button.
  factory AppButton.destructive({
    required String label,
    required VoidCallback? onPressed,
    bool isLoading = false,
    bool disabled = false,
    IconData? icon,
    double? width,
    AppButtonSize size = AppButtonSize.regular,
  }) {
    return AppButton._(
      label: label,
      onPressed: onPressed,
      isLoading: isLoading,
      disabled: disabled,
      variant: _AppButtonVariant.destructive,
      icon: icon,
      width: width,
      size: size,
    );
  }

  /// Ghost button with a subtle background.
  factory AppButton.ghost({
    required String label,
    required VoidCallback? onPressed,
    bool isLoading = false,
    bool disabled = false,
    IconData? icon,
    double? width,
    AppButtonSize size = AppButtonSize.regular,
  }) {
    return AppButton._(
      label: label,
      onPressed: onPressed,
      isLoading: isLoading,
      disabled: disabled,
      variant: _AppButtonVariant.ghost,
      icon: icon,
      width: width,
      size: size,
    );
  }

  final String label;
  final VoidCallback? onPressed;
  final bool isLoading;
  final bool disabled;
  final _AppButtonVariant _variant;
  final IconData? icon;
  final double? width;
  final AppButtonSize size;

  bool get _isDisabled => disabled || isLoading || onPressed == null;
  bool get _isCompact => size == AppButtonSize.compact;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final textTheme = context.appText;
    final dimensions = context.appDimensions;
    final borderRadius = BorderRadius.circular(dimensions.radiusButton);
    final filledPadding = _isCompact
        ? dimensions.paddingButtonCompact
        : dimensions.paddingButton;
    final textPadding = _isCompact
        ? dimensions.paddingButtonTextCompact
        : dimensions.paddingButtonText;
    final minHeight = _isCompact
        ? dimensions.buttonHeightCompact
        : dimensions.buttonHeight;
    final disabledBackground = colors.onBackground.withValues(
      alpha: 0.12,
    ); // neutral disabled fill
    final disabledForeground = colors.onBackground.withValues(
      alpha: 0.38,
    ); // neutral disabled text/icon

    final textStyle = textTheme.body.copyWith(fontWeight: FontWeight.w600);

    final ButtonStyle style;
    TextStyle resolvedTextStyle;

    switch (_variant) {
      case _AppButtonVariant.primary:
        style = _filledStyle(
          background: colors.ctaPrimary,
          foreground: colors.onCtaPrimary,
          disabledBackground: disabledBackground,
          disabledForeground: disabledForeground,
          context: context,
          borderRadius: borderRadius,
          padding: filledPadding,
          minHeight: minHeight,
        );
        resolvedTextStyle = textStyle.copyWith(
          color: _isDisabled ? disabledForeground : colors.onCtaPrimary,
        );
        break;
      case _AppButtonVariant.secondary:
        style = _filledStyle(
          background: colors.secondary,
          foreground: colors.onSecondary,
          disabledBackground: disabledBackground,
          disabledForeground: disabledForeground,
          context: context,
          borderRadius: borderRadius,
          padding: filledPadding,
          minHeight: minHeight,
        );
        resolvedTextStyle = textStyle.copyWith(
          color: _isDisabled ? disabledForeground : colors.onSecondary,
        );
        break;
      case _AppButtonVariant.outlined:
        style = _outlinedStyle(
          foreground: colors.ctaPrimary,
          borderColor: colors.ctaPrimary,
          disabledForeground: disabledForeground,
          context: context,
          borderRadius: borderRadius,
          padding: filledPadding,
          minHeight: minHeight,
        );
        resolvedTextStyle = textStyle.copyWith(
          color: _isDisabled ? disabledForeground : colors.ctaPrimary,
        );
        break;
      case _AppButtonVariant.text:
        style = _textStyle(
          foreground: colors.ctaPrimary,
          disabledForeground: disabledForeground,
          context: context,
          borderRadius: borderRadius,
          padding: textPadding,
          minHeight: minHeight,
        );
        resolvedTextStyle = textStyle.copyWith(
          color: _isDisabled ? disabledForeground : colors.ctaPrimary,
        );
        break;
      case _AppButtonVariant.destructive:
        style = _filledStyle(
          background: colors.error,
          foreground: colors.onError,
          disabledBackground: disabledBackground,
          disabledForeground: disabledForeground,
          context: context,
          borderRadius: borderRadius,
          padding: filledPadding,
          minHeight: minHeight,
        );
        resolvedTextStyle = textStyle.copyWith(
          color: _isDisabled ? disabledForeground : colors.onError,
        );
        break;
      case _AppButtonVariant.ghost:
        style = _filledStyle(
          background: colors.background,
          foreground: colors.onBackground,
          disabledBackground: disabledBackground,
          disabledForeground: disabledForeground,
          context: context,
          borderRadius: borderRadius,
          padding: filledPadding,
          minHeight: minHeight,
        );
        resolvedTextStyle = textStyle.copyWith(
          color: _isDisabled ? disabledForeground : colors.onBackground,
        );
        break;
    }

    final child = _AppButtonContent(
      label: label,
      textStyle: resolvedTextStyle,
      isLoading: isLoading,
      icon: icon,
    );

    Widget button;
    switch (_variant) {
      case _AppButtonVariant.primary:
      case _AppButtonVariant.secondary:
      case _AppButtonVariant.destructive:
      case _AppButtonVariant.ghost:
        button = FilledButton(
          onPressed: _isDisabled ? null : onPressed,
          style: style,
          child: child,
        );
        break;
      case _AppButtonVariant.outlined:
        button = OutlinedButton(
          onPressed: _isDisabled ? null : onPressed,
          style: style,
          child: child,
        );
        break;
      case _AppButtonVariant.text:
        button = TextButton(
          onPressed: _isDisabled ? null : onPressed,
          style: style,
          child: child,
        );
        break;
    }

    if (width != null) {
      return SizedBox(width: width, child: button);
    }

    return button;
  }

  ButtonStyle _filledStyle({
    required Color background,
    required Color foreground,
    required Color disabledBackground,
    required Color disabledForeground,
    required BuildContext context,
    required BorderRadius borderRadius,
    required EdgeInsetsGeometry padding,
    required double minHeight,
  }) {
    final shape = RoundedRectangleBorder(borderRadius: borderRadius);

    return FilledButton.styleFrom(
      minimumSize: Size(0, minHeight),
      backgroundColor: background,
      foregroundColor: foreground,
      disabledBackgroundColor: disabledBackground,
      disabledForegroundColor: disabledForeground,
      padding: padding,
      shape: shape,
      textStyle: context.appText.body.copyWith(
        fontWeight: FontWeight.w600,
        color: foreground,
      ),
    );
  }

  ButtonStyle _outlinedStyle({
    required Color foreground,
    required Color borderColor,
    required Color disabledForeground,
    required BuildContext context,
    required BorderRadius borderRadius,
    required EdgeInsetsGeometry padding,
    required double minHeight,
  }) {
    final shape = RoundedRectangleBorder(borderRadius: borderRadius);

    return OutlinedButton.styleFrom(
      minimumSize: Size(0, minHeight),
      foregroundColor: foreground,
      padding: padding,
      shape: shape,
      side: BorderSide(color: borderColor),
      textStyle: context.appText.body.copyWith(
        fontWeight: FontWeight.w600,
        color: foreground,
      ),
    ).copyWith(
      overlayColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.disabled)
            ? Colors.transparent
            : foreground.withValues(alpha: 0.1),
      ),
      side: WidgetStateProperty.resolveWith(
        (states) => BorderSide(
          color: states.contains(WidgetState.disabled)
              ? borderColor.withValues(alpha: 0.4)
              : borderColor,
        ),
      ),
      foregroundColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.disabled)
            ? disabledForeground
            : foreground,
      ),
    );
  }

  ButtonStyle _textStyle({
    required Color foreground,
    required Color disabledForeground,
    required BuildContext context,
    required BorderRadius borderRadius,
    required EdgeInsetsGeometry padding,
    required double minHeight,
  }) {
    return TextButton.styleFrom(
      minimumSize: Size(0, minHeight),
      foregroundColor: foreground,
      padding: padding,
      shape: RoundedRectangleBorder(borderRadius: borderRadius),
      textStyle: context.appText.body.copyWith(
        fontWeight: FontWeight.w600,
        color: foreground,
      ),
    ).copyWith(
      foregroundColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.disabled)
            ? disabledForeground
            : foreground,
      ),
    );
  }
}

class _AppButtonContent extends StatelessWidget {
  const _AppButtonContent({
    required this.label,
    required this.textStyle,
    required this.isLoading,
    this.icon,
  });

  final String label;
  final TextStyle textStyle;
  final bool isLoading;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final children = <Widget>[];

    if (isLoading) {
      children.add(
        SizedBox(
          width: 20,
          height: 20,
          child: CircularProgressIndicator.adaptive(
            strokeWidth: 2.5,
            valueColor: AlwaysStoppedAnimation<Color>(textStyle.color!),
          ),
        ),
      );
    } else if (icon != null) {
      children.add(Icon(icon, size: 20, color: textStyle.color));
    }

    if (children.isNotEmpty) {
      children.add(const SizedBox(width: 8));
    }

    final textScale = MediaQuery.textScalerOf(context)
        .scale(1)
        .clamp(1.0, 1.3)
        .toDouble();

    children.add(
      // A label too long for its button gets smaller instead of running out.
      Flexible(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            label,
            style: textStyle,
            textAlign: TextAlign.center,
            textScaler: TextScaler.linear(textScale),
          ),
        ),
      ),
    );

    return Row(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: children,
    );
  }
}

enum _AppButtonVariant {
  primary,
  secondary,
  outlined,
  text,
  destructive,
  ghost,
}

enum AppButtonSize { regular, compact }
