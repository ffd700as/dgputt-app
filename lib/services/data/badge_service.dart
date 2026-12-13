import 'package:dgputt/models/badge_progress.dart';
import 'package:dgputt/models/game_identity.dart';
import 'package:dgputt/services/data/round_summary_service.dart';
import 'package:dgputt/utils/stats_keys.dart';

/// One badge and the player's standing on it.
class PlayerBadge {
  const PlayerBadge({
    required this.label,
    required this.unit,
    required this.progress,
    this.game,
  });

  /// What the badge is called: the game's name, or the career badge's own.
  final String label;

  /// What its ladder counts, for the copy that quotes a figure.
  final BadgeUnit unit;

  final BadgeProgress progress;

  /// The game this badge belongs to, which gives it its glyph and colour.
  /// Null on the career badge, which belongs to no single game.
  final GameIdentity? game;
}

/// What a badge's ladder counts.
enum BadgeUnit {
  rounds('round', 'rounds'),
  putts('putt', 'putts');

  const BadgeUnit(this.singular, this.plural);

  final String singular;
  final String plural;

  String count(int value) => value == 1 ? singular : plural;
}

/// The badges page, read off the player's `_totalStats` snapshot.
///
/// Two ladders, both driven by counting rather than by scoring: a badge says
/// how much of a game you have played, never how well - that is what the
/// post-round summary and the personal bests are for.
class BadgeService {
  const BadgeService();

  /// Putt counts that unlock levels 2, 3, 4, … of the career badge.
  ///
  /// It runs far past the ladder a game's rounds do, and deliberately: this is
  /// the one badge no player can finish in a season, so its top levels are
  /// there to be chased for years rather than reached.
  static const List<int> puttThresholds = [
    100,
    500,
    1000,
    2000,
    5000,
    10000,
    25000,
    100000,
    1000000,
    10000000,
  ];

  /// Games whose rounds are stored under more than one stem, because the game
  /// has been renamed since. Anything absent uses its own key alone.
  static const Map<String, List<String>> _renamedKeys = {
    'cornhole': ['cornhole', 'charlotte'],
  };

  /// The career badge: every putt the player has taken, in any game.
  PlayerBadge career(Map? stats) => PlayerBadge(
    label: 'Total putts',
    unit: BadgeUnit.putts,
    progress: BadgeProgress.on(puttThresholds, _int(stats?['putts']) ?? 0),
  );

  /// A badge per game, in the order the games are listed - unplayed ones
  /// included, since a badge not yet started is still one to aim at.
  List<PlayerBadge> games(Map? stats) => [
    for (final game in GameIdentity.all) forGame(game, stats),
  ];

  PlayerBadge forGame(GameIdentity game, Map? stats) => PlayerBadge(
    label: game.name,
    unit: BadgeUnit.rounds,
    game: game,
    progress: BadgeProgress.on(
      RoundSummaryService.levelThresholds,
      roundsFor(game, stats),
    ),
  );

  /// Rounds of [game], summed across every setup it has been played at - the
  /// same reading the post-round level uses, so the two never disagree.
  int roundsFor(GameIdentity game, Map? stats) {
    final perGame = stats?['statsPerGame'];
    if (perGame is! Map) return 0;
    final prefixes = keyPrefixesFor(game);
    var rounds = 0;
    for (final entry in perGame.entries) {
      final key = entry.key;
      if (key is! String || !statsKeyIsVariantOfAny(key, prefixes)) continue;
      final node = entry.value;
      if (node is Map) rounds += _int(node['rounds']) ?? 0;
    }
    return rounds;
  }

  /// The `statsPerGame` key stems [game]'s rounds live under.
  static List<String> keyPrefixesFor(GameIdentity game) =>
      _renamedKeys[game.key] ?? [game.key];

  static int? _int(dynamic value) => value is num ? value.toInt() : null;
}
