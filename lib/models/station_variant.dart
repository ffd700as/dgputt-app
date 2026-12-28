import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:dgputt/models/format_config.dart';

/// Names and ids of Stations rounds in the personal statistics.
///
/// Every win condition is its own game (`stations_target`), and every set of
/// rules and stations played under it its own variant: the game name plus an
/// id made from the rules (`stations_target0a1b2c3d4e5`). The same setup gets
/// the same id whoever made it and whatever they called it.
///
/// IDS ARE PERMANENT. They are the keys a player's statistics are stored
/// under, so changing how one is made splits that player's history. When a
/// rule is added to [FormatConfig]:
///  * give it a default that means "as before", and never change the default;
///  * add it to [canonicalRules] only where it differs from that default and
///    only for the win conditions it affects;
///  * leave the ids in `test/models/station_variant_test.dart` as they are.
class StationVariant {
  const StationVariant._();

  /// Start of every Stations game name.
  static const String gamePrefix = 'stations_';

  /// Game name per win condition. Survival is `lives`: the app and the
  /// functions look for other games' names inside a stored name, and
  /// `survival` is a game of its own.
  static String gameFor(RoundEnd roundEnd) => switch (roundEnd) {
    RoundEnd.allStations => 'stations_score',
    RoundEnd.targetScore => 'stations_target',
    RoundEnd.survival => 'stations_lives',
    RoundEnd.time => 'stations_time',
    RoundEnd.gauntlet => 'stations_gauntlet',
  };

  static bool isStationsGame(String? game) =>
      game != null && game.startsWith(gamePrefix);

  /// Win condition a stored game name ([gameFor], with or without an id)
  /// belongs to, or null when it isn't a Stations game.
  static RoundEnd? roundEndOf(String? game) {
    if (game == null) return null;
    for (final RoundEnd r in RoundEnd.values) {
      if (game.startsWith(gameFor(r))) return r;
    }
    return null;
  }

  /// What players see: 'Stations Survival'. Null for other games.
  static String? nameOf(String? game) {
    final RoundEnd? r = roundEndOf(game);
    if (r == null) return null;
    return r == RoundEnd.targetScore
        ? 'Stations Target'
        : 'Stations ${r.label}';
  }

  /// Id of [cfg]'s rules and stations. Starts with a digit, which is what
  /// marks a variant of a game in the statistics (see `stats_keys.dart`).
  static String idFor(FormatConfig cfg) {
    final Digest digest = sha256.convert(utf8.encode(canonicalRules(cfg)));
    return '0${digest.toString().substring(0, 10)}';
  }

  /// The name a round of [cfg] is stored under.
  static String gameKeyFor(FormatConfig cfg) =>
      '${gameFor(cfg.roundEnd)}${idFor(cfg)}';

  /// Everything about [format] that changes how a round plays or scores, and
  /// nothing else: no names, tags, or settings its win condition ignores.
  static String canonicalRules(FormatConfig format) {
    final FormatConfig cfg = format.unrolled;
    final List<String> rules = <String>[
      gameFor(cfg.roundEnd),
      ...switch (cfg.roundEnd) {
        RoundEnd.allStations => <String>[
          if (cfg.isByMakes) 'byMakes=${cfg.byMakesAttempts}',
          if (cfg.isTimeLimit) 'timeLimit=${cfg.timeLimitSeconds}',
          if (cfg.isScoreTiesOnTime) 'tiesOnTime=${cfg.timeMode.name}',
        ],
        RoundEnd.targetScore => <String>[
          'target=${cfg.targetScore}',
          if (cfg.targetExact) 'exact',
          'laps=${cfg.maxLaps}',
        ],
        // A word is only another way to show the lives.
        RoundEnd.survival => <String>[
          'lives=${cfg.lives}',
          'putting=${cfg.survivalPutting.name}',
          if (cfg.survivalIncreasing) 'increasing',
          'laps=${cfg.maxLaps}',
        ],
        RoundEnd.time => <String>[
          'clock=${cfg.timeMode.name}',
          'penalty=${cfg.missPenaltySeconds}',
        ],
        RoundEnd.gauntlet => <String>[
          'route=${cfg.gauntletRoute.name}',
          'miss=${cfg.gauntletAfterMiss.name}',
          'attempts=${cfg.gauntletMaxAttempts}',
          // Needing every putt is the same rule however it is set.
          if (cfg.stations.any((s) => cfg.gauntletMakesNeeded(s) < s.putts))
            'makes=${cfg.gauntletMakesToAdvance}',
        ],
      },
      for (final StationDef s in cfg.stations) _station(cfg, s),
    ];
    return rules.join('|');
  }

  static String _station(FormatConfig cfg, StationDef s) {
    final StringBuffer out = StringBuffer(
      s.choosesDistance ? '${s.putts}@choose' : '${s.putts}@${s.distanceIndex}',
    );
    if (s.isRandom) out.write('to${s.maxDistanceIndex}');
    // One point per hit, whatever the station says.
    if (cfg.onePointPerHit) return out.toString();
    if (s.weight != 1) out.write(',w${s.weight}');
    final StationPointsRules p = s.points;
    if (p.scoring != StationScoring.fixed) out.write(',${p.scoring.name}');
    if (p.bonusesAllowed && !cfg.isTimeLimit) {
      if (p.firstBonus.enabled) out.write(',first${p.firstBonus.points}');
      if (p.lastBonus.enabled) out.write(',last${p.lastBonus.points}');
      if (p.allBonus.enabled) out.write(',all${p.allBonus.points}');
    }
    return out.toString();
  }
}
