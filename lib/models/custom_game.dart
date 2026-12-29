import 'package:dgputt/models/custom_game_color.dart';
import 'package:dgputt/models/custom_game_icon.dart';
import 'package:dgputt/models/format_config.dart';
import 'package:flutter/foundation.dart';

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

  /// What has to change before the game can be saved, or null.
  String? get problem {
    final invalid = config.validate();
    if (invalid != null) return invalid;
    if (config.hasRounds && config.rounds < 1) return 'Enter 1 or more rounds.';
    if (config.roundEnd != RoundEnd.targetScore) return null;
    final reachable = config.maxPoints * config.lapLimit;
    if (config.targetScore > reachable) {
      return 'You can reach at most $reachable points here. Lower the target '
          'score, or add laps, putts or stations.';
    }
    if (config.isExactTarget && !config.canHitExactTarget) {
      return 'No scores here add up to exactly ${config.targetScore}. Change '
          'the target score or the points, or turn off Exact score.';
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
