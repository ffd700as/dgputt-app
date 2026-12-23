import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:material_ui/material_ui.dart';

/// The color of option A or B.
Color labOptionColor(BuildContext context, int option) =>
    option == 0 ? context.gameColors.shuffle : context.gameColors.twenty;

/// Readable on [labOptionColor]. B is a light color in dark mode.
Color onLabOptionColor(BuildContext context, int option) =>
    ThemeData.estimateBrightnessForColor(labOptionColor(context, option)) ==
        Brightness.dark
    ? context.appColors.onPrimary
    : context.appColors.background;

/// The letter of an option, so that color is never all that tells them apart.
/// Null is "either".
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
          option == null ? '?' : 'AB'[option],
          fontWeight: FontWeight.bold,
          color: option == null
              ? context.appColors.surface
              : onLabOptionColor(context, option),
        ),
      ),
    );
  }
}

/// A pattern such as `ABBA`; `?` is either.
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
          LabOptionBadge(letter == '?' ? null : 'AB'.indexOf(letter)),
      ],
    ),
  );
}
