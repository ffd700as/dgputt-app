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

  static const int maxStations = 36;

  /// Most points one hit can give.
  static const int maxPointsPerHit = 10;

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

  /// Whether [config] is a game the practice screen can play: every station
  /// once for points, all from standard distances. A game changed into
  /// something else in the league's format editor is left out.
  static bool isPlayable(FormatConfig config) =>
      config.roundEnd == RoundEnd.allStations &&
      !config.isByMakes &&
      !config.isTimeLimit &&
      !config.isScoreTiesOnTime &&
      config.savesToStats &&
      config.stations.every((s) => s.points.isPlain) &&
      config.validate() == null;

  int get totalPutts => config.stations.fold(0, (sum, s) => sum + s.putts);

  int get maxScore =>
      config.stations.fold(0, (sum, s) => sum + s.putts * s.weight);

  /// Every hit is one point, so the score is the number of hits.
  bool get scoreIsHits => config.stations.every((s) => s.weight == 1);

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

  /// The same game with [stations], numbered in order.
  CustomGame withStations(List<StationDef> stations) => copyWith(
    config: config.copyWith(
      stations: [
        for (int i = 0; i < stations.length; i++)
          stations[i].copyWith(key: 'S${i + 1}'),
      ],
    ),
  );

  /// Adds a copy of the last station, one distance further out, since most
  /// games step through the distances.
  CustomGame withAddedStation() {
    final last = config.stations.last;
    final next = (last.distanceIndex! + 1).clamp(
      0,
      FormatConfig.standardDistanceCount - 1,
    );
    return withStations([
      ...config.stations,
      last.copyWith(distanceIndex: next),
    ]);
  }
}
