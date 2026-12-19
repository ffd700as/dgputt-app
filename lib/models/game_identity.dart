import 'package:dgputt/design_system/game_colors.dart';
import 'package:dgputt/models/game.dart';
import 'package:material_ui/material_ui.dart';

/// Everything that says *which game* a surface is about: the key it is looked
/// up by, the name it is called by, and the glyph and colour it wears.
///
/// A game screen states its identity once and every surface reads it from
/// there - the app bar, the summary, the highlight badge and the share card all
/// dressed from one place instead of each carrying its own copy of the name and
/// its own guess at the colour.
///
/// [key] is the identifier the app resolves a game by, and matches the
/// `gameKey` the share card and summary take. It is deliberately *not* offered
/// as the value to store a round under: several games write a different
/// spelling to the database (`Fifty`, `Hundred`, `Aim`) or a per-distance
/// variant (`twenty4`), and those stored strings are data - see
/// `convertDbGameString`, which reads them back and knows about legacy spellings
/// this does not.
@immutable
class GameIdentity {
  const GameIdentity._(
    this.type,
    this.key,
    this.name,
    this.icon,
    this.iconRounded,
  );

  /// The canonical game this identifies.
  final GameType type;

  /// Lowercase lookup key, e.g. `twenty`.
  final String key;

  /// Display name, e.g. `Twenty` - what the game is called to the player.
  final String name;

  /// The game's glyph. Colours are not held here: they are theme tokens and
  /// come from the design system, which is light/dark aware.
  final IconData icon;

  /// The same glyph in Material's rounded style, for surfaces built out of
  /// circles - the badges, whose whole construction is round.
  final IconData iconRounded;

  static const GameIdentity stormputt = GameIdentity._(
    GameType.stormputt,
    'stormputt',
    'Stormputt',
    Icons.thunderstorm,
    Icons.thunderstorm_rounded,
  );
  static const GameIdentity twenty = GameIdentity._(
    GameType.twenty,
    'twenty',
    'Twenty',
    Icons.data_saver_off,
    Icons.data_saver_off_rounded,
  );
  static const GameIdentity fifty = GameIdentity._(
    GameType.fifty,
    'fifty',
    'Fifty',
    Icons.donut_large,
    Icons.donut_large_rounded,
  );
  static const GameIdentity hundred = GameIdentity._(
    GameType.hundred,
    'hundred',
    'Hundred',
    Icons.money,
    Icons.money_rounded,
  );
  static const GameIdentity survival = GameIdentity._(
    GameType.survival,
    'survival',
    'Survival',
    Icons.monitor_heart,
    Icons.monitor_heart_rounded,
  );
  static const GameIdentity runsjo = GameIdentity._(
    GameType.runsjo,
    'runsjo',
    'Runsjø',
    Icons.deblur,
    Icons.deblur_rounded,
  );
  static const GameIdentity froysa = GameIdentity._(
    GameType.froysa,
    'froysa',
    'Frøysa',
    Icons.light,
    Icons.light_rounded,
  );
  static const GameIdentity shuffle = GameIdentity._(
    GameType.shuffle,
    'shuffle',
    'Shuffle',
    Icons.shuffle,
    Icons.shuffle_rounded,
  );
  static const GameIdentity aim = GameIdentity._(
    GameType.aim,
    'aim',
    'Aim',
    Icons.gps_fixed,
    Icons.gps_fixed_rounded,
  );
  static const GameIdentity jyly = GameIdentity._(
    GameType.jyly,
    'jyly',
    'Jyly',
    Icons.diamond,
    Icons.diamond_rounded,
  );
  static const GameIdentity jylyLong = GameIdentity._(
    GameType.jylylong,
    'jylylong',
    'Jyly Long',
    Icons.diamond,
    Icons.diamond_rounded,
  );
  static const GameIdentity cornhole = GameIdentity._(
    GameType.cornhole,
    'cornhole',
    'Cornhole',
    Icons.sports_esports,
    Icons.sports_esports_rounded,
  );
  static const GameIdentity sevens = GameIdentity._(
    GameType.sevens,
    'sevens',
    'Sevens',
    Icons.scoreboard,
    Icons.scoreboard_rounded,
  );
  static const GameIdentity streak = GameIdentity._(
    GameType.streak,
    'streak',
    'Streak',
    Icons.local_fire_department,
    Icons.local_fire_department_rounded,
  );

  static const List<GameIdentity> all = <GameIdentity>[
    stormputt,
    twenty,
    fifty,
    hundred,
    survival,
    runsjo,
    froysa,
    shuffle,
    aim,
    jyly,
    jylyLong,
    cornhole,
    sevens,
    streak,
  ];

  /// The identity of [type].
  static GameIdentity of(GameType type) =>
      all.firstWhere((identity) => identity.type == type);

  /// The identity [raw] names, or null when it names no game we know.
  ///
  /// Goes through [gameTypeFromKey], so every spelling and per-distance variant
  /// of a game resolves to one identity.
  static GameIdentity? forKey(String raw) {
    final type = gameTypeFromKey(raw);
    return type == null ? null : of(type);
  }

  /// The game's accent colour, from the design system's tokens.
  Color color(BuildContext context) => context.gameColors.colorFor(type);

  /// The colour for a game named by [raw], falling back to the app's CTA colour
  /// when it names no game we know.
  static Color colorForKey(BuildContext context, String raw) =>
      context.gameColors.colorForKey(raw);

  /// The glyph for a game named by [raw], falling back to a neutral golf icon.
  static IconData iconForKey(String raw) =>
      forKey(raw)?.icon ?? Icons.sports_golf;
}
