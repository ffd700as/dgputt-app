import 'package:dgputt/design_system/game_colors.dart';
import 'package:dgputt/models/custom_game.dart';
import 'package:dgputt/models/format_config.dart';
import 'package:dgputt/models/game.dart';
import 'package:dgputt/models/station_variant.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart' show BuildContext, Color, SizedBox;
import 'package:material_ui/material_ui.dart' show IconData, Icons;

/// A card on the practice page that shows something from another tab.
///
/// Stored by [name], so a value can't be renamed.
enum HomeShortcut {
  nextEvent('Next event', 'In a league you follow', Icons.groups),
  c1('C1 putting', 'Your hit rate in circle 1', Icons.bar_chart_sharp),
  week('This week', 'Putts and practice days', Icons.calendar_month),
  challenges(
    'Challenges',
    'Matches waiting for you',
    Icons.emoji_events_outlined,
  ),
  round('Round', 'Start tracking a round', Icons.crop_7_5_rounded);

  const HomeShortcut(this.label, this.description, this.icon);

  final String label;
  final String description;
  final IconData icon;

  /// Whether it opens something that takes a subscription.
  bool get needsFullAccess => switch (this) {
    nextEvent || challenges => false,
    c1 || week || round => true,
  };
}

/// What the player has put on the practice page, and in which order.
@immutable
class PracticeHome {
  const PracticeHome({this.games, this.shortcuts = const [], this.updatedAt});

  static const int maxShortcuts = 4;

  /// Ids of the games shown ([PracticeGame.id]), or null for a player who has
  /// never changed the page. May hold games that no longer exist.
  final List<String>? games;

  final List<HomeShortcut> shortcuts;

  /// When it was last changed, in milliseconds. Decides which copy is newer.
  final int? updatedAt;

  PracticeHome copyWith({
    List<String>? games,
    List<HomeShortcut>? shortcuts,
    int? updatedAt,
  }) => PracticeHome(
    games: games ?? this.games,
    shortcuts: shortcuts ?? this.shortcuts,
    updatedAt: updatedAt ?? this.updatedAt,
  );

  Map<String, Object?> toJson() => {
    // The database drops empty lists, so this tells "no games" from "never
    // changed".
    'customized': games != null,
    'games': games,
    'shortcuts': [for (final s in shortcuts) s.name],
    'updatedAt': updatedAt,
  };

  factory PracticeHome.fromJson(Map<Object?, Object?> json) => PracticeHome(
    games: json['customized'] == true ? _strings(json['games']) : null,
    shortcuts: [
      for (final name in _strings(json['shortcuts']))
        ...HomeShortcut.values.where((s) => s.name == name),
    ].take(maxShortcuts).toList(),
    updatedAt: (json['updatedAt'] as num?)?.toInt(),
  );

  static List<String> _strings(Object? value) => value is List
      ? value.whereType<String>().toSet().toList()
      : const <String>[];
}

/// A game that can be on the practice page: one of the built-in ones, or one
/// the player made.
class PracticeGame {
  PracticeGame.builtIn(Game game, {required bool fullAccess})
    : id = game.dbString,
      tile = game,
      own = null,
      winCondition = _winConditionOf(gameTypeFromKey(game.dbString)),
      locked = !fullAccess && !game.free;

  PracticeGame.own(CustomGame game, {required bool fullAccess})
    : id = ownId(game),
      tile = Game(
        title: game.name,
        subtitle:
            'Your game. ${game.config.roundEnd.label}, '
            '${game.config.stations.length} '
            '${game.config.stations.length == 1 ? 'station' : 'stations'}'
            '${game.config.playedRounds > 1 ? ', ${game.config.playedRounds} rounds' : ''}',
        dbString: StationVariant.gameKeyFor(game.config),
        short: '',
        description: const [],
        putters: '',
        icon: game.icon.data,
        time: 0,
        game: const SizedBox.shrink(),
        free: false,
      ),
      own = game,
      winCondition = game.config.roundEnd,
      locked = !fullAccess;

  static String ownId(CustomGame game) => 'own:${game.id}';

  final String id;

  /// How the game is drawn in a tile or a list.
  final Game tile;

  final CustomGame? own;

  /// How the game is won, in the same terms as own games.
  final RoundEnd winCondition;

  /// The win condition each built-in game comes closest to.
  static RoundEnd _winConditionOf(GameType? type) => switch (type) {
    // 100 hits, and first to 11 or 7 points.
    GameType.hundred ||
    GameType.cornhole ||
    GameType.sevens => RoundEnd.targetScore,
    // Streak is survival with a single life.
    GameType.survival || GameType.streak => RoundEnd.survival,
    // Up and down the distances, where hits decide when to move on.
    GameType.runsjo => RoundEnd.gauntlet,
    GameType.stormputt ||
    GameType.twenty ||
    GameType.fifty ||
    GameType.froysa ||
    GameType.shuffle ||
    GameType.aim ||
    GameType.jyly ||
    GameType.jylylong ||
    null => RoundEnd.allStations,
  };

  /// Whether it takes a subscription the player doesn't have.
  final bool locked;

  Color color(BuildContext context) =>
      own?.color.of(context) ?? context.gameColors.colorForKey(tile.dbString);

  /// The first line of what the game is about.
  String get summary => tile.subtitle.split(RegExp(r'\n|\\n')).first;

  /// Every game there is, the built-in ones first.
  static List<PracticeGame> all({
    required List<Game> builtIn,
    required List<CustomGame> own,
    required bool fullAccess,
  }) => [
    for (final g in builtIn) PracticeGame.builtIn(g, fullAccess: fullAccess),
    for (final g in own) PracticeGame.own(g, fullAccess: fullAccess),
  ];

  /// The ids on the page: the player's choice, or until they make one, every
  /// game except the built-in ones that are locked.
  static List<String> idsOn(PracticeHome home, List<PracticeGame> all) =>
      home.games ??
      [
        for (final g in all)
          if (!g.locked || g.own != null) g.id,
      ];

  /// The games on the page, in order.
  static List<PracticeGame> on(PracticeHome home, List<PracticeGame> all) {
    final byId = {for (final g in all) g.id: g};
    return [for (final id in idsOn(home, all)) ?byId[id]];
  }
}
