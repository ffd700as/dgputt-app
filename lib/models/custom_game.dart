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
    this.icon = CustomGameIcon.golf,
    this.countInTotals = true,
  });

  /// Document id, or null for a game that isn't saved yet.
  final String? id;

  final FormatConfig config;

  final CustomGameIcon icon;

  /// Whether rounds count in the player's statistics. They are saved and
  /// listed either way.
  final bool countInTotals;

  String get name => config.name;

  /// Longest name that fits on a practice tile.
  static const int maxNameLength = 24;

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
  /// distances. A game made unplayable in the league's format editor is left
  /// out.
  static bool isPlayable(FormatConfig config) =>
      config.savesToStats && config.validate() == null;

  /// What has to change before the game can be saved, or null.
  String? get problem {
    final invalid = config.validate();
    if (invalid != null) return invalid;
    if (config.roundEnd != RoundEnd.targetScore) return null;
    final reachable = config.maxPoints * config.lapLimit;
    if (config.targetScore <= reachable) return null;
    return 'You can reach at most $reachable points here. Lower the target '
        'score, or add laps, putts or stations.';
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
    CustomGameIcon? icon,
    bool? countInTotals,
  }) => CustomGame(
    id: id ?? this.id,
    config: config ?? this.config,
    icon: icon ?? this.icon,
    countInTotals: countInTotals ?? this.countInTotals,
  );

  CustomGame withName(String name) =>
      copyWith(config: config.copyWith(name: name));
}
