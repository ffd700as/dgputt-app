import 'package:dgputt/models/format_config.dart';
import 'package:flutter/foundation.dart';

/// A practice game a player made: a Stations format they play on their own.
///
/// It is stored as one of the player's own station formats, so it follows the
/// same rules, statistics and scoring as Stations rounds in a league.
@immutable
class CustomGame {
  const CustomGame({required this.id, required this.config});

  /// Document id, or null for a game that isn't saved yet.
  final String? id;

  final FormatConfig config;

  String get name => config.name;

  /// Longest name that fits on a practice tile.
  static const int maxNameLength = 24;

  static const int maxStations = 36;

  /// Most points one hit can give.
  static const int maxPointsPerHit = 10;

  /// Distance index a new game starts at: 5 m / 16 ft.
  static const int _firstDistance = 1;
  static const int _firstPutts = 5;

  /// Starting point for a new game: one station, saved to the statistics.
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

  CustomGame withName(String name) => CustomGame(
    id: id,
    config: config.copyWith(name: name),
  );

  /// The same game with [stations], numbered in order.
  CustomGame withStations(List<StationDef> stations) => CustomGame(
    id: id,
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
