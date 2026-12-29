import 'package:dgputt/models/custom_game_color.dart';
import 'package:dgputt/models/custom_game_icon.dart';
import 'package:dgputt/models/format_config.dart';
import 'package:flutter/foundation.dart';

/// Where in a [CustomGame] something is set up.
enum GamePart { way, stations, laps }

typedef GameFault = ({GamePart part, String text});

/// A practice game a player made: a Stations format they play on their own.
///
/// It is stored as one of the player's own station formats, so it follows the
/// same rules, statistics and scoring as Stations rounds in a league.
@immutable
class CustomGame {
  const CustomGame({
    required this.id,
    required this.config,
    this.description = '',
    this.icon = CustomGameIcon.golf,
    this.color = CustomGameColor.blue,
    this.countInTotals = true,
  });

  /// Document id, or null for a game that isn't saved yet.
  final String? id;

  final FormatConfig config;

  /// The player's own words about the game. Empty when there are none.
  final String description;

  final CustomGameIcon icon;

  final CustomGameColor color;

  /// Whether rounds count in the player's statistics. They are saved and
  /// listed either way.
  final bool countInTotals;

  String get name => config.name;

  /// Longest name that fits on a practice tile.
  static const int maxNameLength = 24;

  static const int maxDescriptionLength = 300;

  /// Distance index a new game starts at: 5 m / 16 ft.
  static const int _firstDistance = 1;
  static const int _firstPutts = 5;

  /// Starting point for a new game: one station.
  ///
  /// `saveToStats` is what lets a round be stored at all, so it is always on.
  /// [countInTotals] is the player's own choice.
  factory CustomGame.draft() => CustomGame(
    id: null,
    config: FormatConfig.starter(name: '').copyWith(
      saveToStats: true,
      stations: const [
        StationDef(
          key: 'S1',
          distanceIndex: _firstDistance,
          putts: _firstPutts,
        ),
      ],
    ),
  );

  /// Whether [config] can be played alone: any way to play, all from standard
  /// distances. A stored game that can't be is left out.
  static bool isPlayable(FormatConfig config) =>
      config.savesToStats && config.validate() == null;

  /// What has to change before the game can be saved, or null. The name is
  /// not looked at.
  GameFault? get fault {
    if (config.hasRounds && config.rounds < 1) {
      return const (part: GamePart.laps, text: 'Enter 1 or more laps.');
    }
    for (final (i, s) in config.stations.indexed) {
      if (!config.onePointPerHit && s.weight < 0) {
        return (
          part: GamePart.stations,
          text: 'Enter the points per hit at station ${i + 1}.',
        );
      }
    }
    final target = config.roundEnd == RoundEnd.targetScore;
    if (target && config.targetScore < FormatConfig.minTargetScore) {
      return const (part: GamePart.way, text: 'Enter the points to reach.');
    }
    if (config.isHorse && config.usesWord && config.horseWord.isEmpty) {
      return const (part: GamePart.way, text: 'Enter a word.');
    }
    // As it is saved, when it also has a name.
    final invalid = simplified().withName('x').config.validate();
    if (invalid != null) return (part: GamePart.stations, text: invalid);
    if (!target) return null;
    final reachable = config.maxPoints * config.lapLimit;
    if (config.targetScore > reachable) {
      return (
        part: GamePart.way,
        text:
            'You can reach at most $reachable points here. Lower the points '
            'to reach, or add laps, putts or stations.',
      );
    }
    if (config.isExactTarget && !config.canHitExactTarget) {
      return (
        part: GamePart.way,
        text:
            'No scores here add up to exactly ${config.targetScore}. Change '
            'the points to reach or the points per hit, or turn off Land on '
            'it exactly.',
      );
    }
    return null;
  }

  /// Every station once for points, with every hit worth one: the score is the
  /// number of hits.
  bool get scoreIsHits =>
      config.roundEnd == RoundEnd.allStations &&
      !config.isCyclingRound &&
      config.stations.every((s) => s.weight == 1 && s.points.isPlain);

  CustomGame copyWith({
    String? id,
    FormatConfig? config,
    String? description,
    CustomGameIcon? icon,
    CustomGameColor? color,
    bool? countInTotals,
  }) => CustomGame(
    id: id ?? this.id,
    config: config ?? this.config,
    description: description ?? this.description,
    icon: icon ?? this.icon,
    color: color ?? this.color,
    countInTotals: countInTotals ?? this.countInTotals,
  );

  /// Whether it makes a difference how the putting is done in Survival. With
  /// one life the first miss ends the round, however it is set.
  static bool puttingMatters(FormatConfig config) =>
      !config.isHorse || config.lives > 1;

  /// The game without a choice that makes no difference, so games that play
  /// the same have the same statistics. Settling an equal score on time is
  /// for events only, and would put a clock on the round.
  CustomGame simplified() => copyWith(
    config: config.copyWith(
      scoreTiesOnTime: false,
      rounds: config.playedRounds,
      survivalPutting: puttingMatters(config)
          ? config.survivalPutting
          : SurvivalPutting.makeAll,
      stations: [
        for (final s in config.stations)
          s.maxDistanceIndex == s.distanceIndex
              ? s.copyWith(maxDistanceIndex: null)
              : s,
      ],
    ),
  );

  CustomGame withName(String name) =>
      copyWith(config: config.copyWith(name: name));
}
