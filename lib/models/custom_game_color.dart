import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:flutter/widgets.dart';

/// The colours a player can choose between for their own game: those of the
/// built-in games, so they fit in and have a dark version.
///
/// Games and played rounds are stored with [name], so a name can never change
/// or be removed.
enum CustomGameColor {
  blue('Blue'),
  navy('Navy'),
  lightBlue('Light blue'),
  slate('Slate'),
  turquoise('Turquoise'),
  teal('Teal'),
  green('Green'),
  amber('Amber'),
  orange('Orange'),
  rust('Rust'),
  coral('Coral'),
  red('Red'),
  purple('Purple'),
  grey('Grey');

  const CustomGameColor(this.label);

  final String label;

  Color of(BuildContext context) {
    final games = context.gameColors;
    return switch (this) {
      blue => context.appColors.ctaPrimary,
      navy => games.shuffle,
      lightBlue => games.cornholeAccent,
      slate => games.stormputt,
      turquoise => games.runsjo,
      teal => games.sevens,
      green => games.hundred,
      amber => games.froysa,
      orange => games.aim,
      rust => games.twenty,
      coral => games.cornhole,
      red => games.fifty,
      purple => games.survival,
      grey => games.jyly,
    };
  }

  /// The colour stored as [name], or [blue] when there is none this version
  /// knows.
  static CustomGameColor fromName(Object? name) =>
      values.asNameMap()['$name'] ?? blue;
}
