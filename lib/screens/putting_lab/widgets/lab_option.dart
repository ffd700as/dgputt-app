import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/models/experiment.dart';
import 'package:material_ui/material_ui.dart';

/// The color of an option, A first.
Color labOptionColor(BuildContext context, int option) {
  final colors = context.gameColors;
  return [
    colors.shuffle,
    colors.twenty,
    colors.sevens,
    colors.survival,
    colors.froysa,
    colors.fifty,
    colors.jyly,
    colors.hundred,
    colors.cornhole,
    colors.stormputt,
  ][option];
}

/// White or dark, whichever reads best on [labOptionColor].
Color onLabOptionColor(BuildContext context, int option) {
  final colors = context.appColors;
  final Color light = colors.onSecondary;
  final Color dark = Theme.of(context).brightness == Brightness.dark
      ? colors.background
      : colors.textPrimary;
  final double background =
      labOptionColor(context, option).computeLuminance() + 0.05;
  final double onLight = (light.computeLuminance() + 0.05) / background;
  final double onDark = background / (dark.computeLuminance() + 0.05);
  return onLight >= onDark ? light : dark;
}

/// The letter of an option, so that color is never all that tells them apart.
/// Null is "any of them".
class LabOptionBadge extends StatelessWidget {
  const LabOptionBadge(this.option, {super.key, this.size = 24});

  final int? option;
  final double size;

  @override
  Widget build(BuildContext context) {
    final int? option = this.option;
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: option == null
            ? context.appColors.textMuted
            : labOptionColor(context, option),
        borderRadius: BorderRadius.circular(size / 4),
      ),
      child: FittedBox(
        child: AppText.bodySmall(
          option == null ? '?' : labLetters[option],
          fontWeight: FontWeight.bold,
          color: option == null
              ? context.appColors.surface
              : onLabOptionColor(context, option),
        ),
      ),
    );
  }
}

/// A pattern from [LabOrder.example].
class LabPattern extends StatelessWidget {
  const LabPattern(this.pattern, {super.key});

  final String pattern;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Row(
      mainAxisSize: MainAxisSize.min,
      spacing: context.appSpacing.verticalXs,
      children: [
        for (final String letter in pattern.split(''))
          if (letter == '…')
            AppText.bodySmall(letter)
          else
            LabOptionBadge(
              letter == '?' ? null : labLetters.indexOf(letter),
              size: 20,
            ),
      ],
    ),
  );
}
