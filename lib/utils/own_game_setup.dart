import 'dart:math' as math;

import 'package:dgputt/models/format_config.dart';
import 'package:dgputt/models/own_game_way.dart';

/// Who decides which stations there are in a player's own game.
enum StationPlan {
  /// The player, one by one.
  free,

  /// One station, which is all that is played.
  single,

  /// One per number of makes.
  perMake,

  /// One per distance between the first and the last.
  ladder,
}

/// How the settings of a player's own game depend on each other.
extension OwnGameSetup on FormatConfig {
  OwnGameWay get way => OwnGameWay.of(this);

  StationPlan get stationPlan => switch (way) {
    OwnGameWay.makes => StationPlan.perMake,
    OwnGameWay.gauntlet when gauntletLadder => StationPlan.ladder,
    OwnGameWay.survival
        when survivalIncreasing ||
            (lives > 1 && survivalPutting == SurvivalPutting.losePutts) =>
      StationPlan.single,
    _ => StationPlan.free,
  };

  /// This game played another way, starting from what suits it.
  FormatConfig playedAs(OwnGameWay to) {
    if (to == way) return this;
    return copyWith(
      roundEnd: to.roundEnd,
      stationOrder: to == OwnGameWay.makes
          ? StationOrder.byMakes
          : StationOrder.inOrder,
      timeLimitSeconds: to == OwnGameWay.clock
          ? FormatConfig.defaultTimeLimitSeconds
          : 0,
      // Points left empty can't be filled in where they don't count.
      stations: to.usesPoints
          ? null
          : [
              for (final s in stations)
                s.weight < 0 ? s.copyWith(weight: 1) : s,
            ],
      // Only a Gauntlet builds its stations as a ladder.
      gauntletLadder: to == OwnGameWay.gauntlet && gauntletLadder,
      maxLaps: _lapsFor(to),
    )._withReachableTarget(to);
  }

  /// Target and Survival go on until the points are reached or the lives are
  /// gone unless the player says otherwise. Laps they picked themselves are
  /// kept.
  int _lapsFor(OwnGameWay to) {
    if (to.hasMaxLaps == way.hasMaxLaps) return maxLaps;
    if (to.hasMaxLaps && maxLaps == FormatConfig.defaultMaxLaps) {
      return FormatConfig.unlimitedLaps;
    }
    return !to.hasMaxLaps && !hasLapLimit
        ? FormatConfig.defaultMaxLaps
        : maxLaps;
  }

  /// A new target game starts with a score that can be reached: two thirds of
  /// the most there is to get.
  FormatConfig _withReachableTarget(OwnGameWay to) {
    if (to != OwnGameWay.target) return this;
    final most = maxPoints * lapLimit;
    return targetScore <= most
        ? this
        : copyWith(targetScore: math.max(1, most * 2 ~/ 3));
  }

  /// The stations in line with the rest of the settings: how many there are,
  /// and what the way to play decides about them.
  FormatConfig get withFittingStations => copyWith(
    stations: numbered(switch (stationPlan) {
      StationPlan.free => stations,
      StationPlan.single => [_single],
      StationPlan.perMake => _perMake,
      StationPlan.ladder => ladderFrom(
        stations.first.distanceIndex ?? 0,
        stations.last.distanceIndex ?? 0,
        stations.first.putts,
      ),
    }),
  );

  StationDef get _single {
    final losePutts = isLosePutts;
    return stations.first.copyWith(
      putts: losePutts ? math.min(lives, StationDef.maxPutts) : null,
      // It steps up from a set distance. A random one becomes its shortest.
      maxDistanceIndex: survivalIncreasing
          ? null
          : stations.first.maxDistanceIndex,
      choosesDistance: survivalIncreasing ? false : null,
    );
  }

  /// One station per number of makes, all with the putts of the first. New
  /// ones are one distance further out.
  List<StationDef> get _perMake {
    final putts = stations.first.putts;
    final result = [
      for (final s in stations.take(putts + 1)) s.copyWith(putts: putts),
    ];
    while (result.length < putts + 1) {
      final last = result.last;
      result.add(
        last.hasOpenDistance
            ? last
            : last.copyWith(
                distanceIndex: math.min(
                  (last.distanceIndex ?? 0) + 1,
                  FormatConfig.standardDistanceCount - 1,
                ),
              ),
      );
    }
    return result;
  }

  /// The first ladder of a game, from its shortest to its longest distance, or
  /// some steps out when they are the same.
  List<StationDef> get suggestedLadder {
    final distances = [for (final s in stations) s.distanceIndex ?? 0];
    final from = distances.reduce(math.min);
    final to = distances.reduce(math.max);
    const steps = 5;
    const last = FormatConfig.standardDistanceCount - 1;
    return from != to
        ? ladderFrom(from, to, stations.first.putts)
        : ladderFrom(
            math.min(from, last - steps),
            math.min(from, last - steps) + steps,
            stations.first.putts,
          );
  }

  /// The JYLY game: 5 putts, 20 attempts and six distances from [firstIndex],
  /// each worth its distance in meters per hit whatever unit the player uses.
  FormatConfig asJyly(int firstIndex) {
    // The standard distances start at 4 m, with one meter between them.
    const shortest = 4;
    return copyWith(
      byMakesAttempts: FormatConfig.defaultByMakesAttempts,
      stations: numbered([
        for (int i = firstIndex; i <= firstIndex + 5; i++)
          StationDef(key: '', putts: 5, distanceIndex: i, weight: i + shortest),
      ]),
    );
  }

  static List<StationDef> ladderFrom(int first, int last, int putts) =>
      FormatConfig.ladderStations(
        mode: StationDistanceMode.standard,
        unit: 'meter',
        first: first,
        last: last,
        putts: putts,
      );

  static List<StationDef> numbered(List<StationDef> stations) => [
    for (final (i, s) in stations.indexed) s.copyWith(key: 'S${i + 1}'),
  ];
}
