import 'package:dgputt/models/custom_game.dart';
import 'package:dgputt/models/format_config.dart';
import 'package:dgputt/models/station_variant.dart';
import 'package:dgputt/services/league/stations/format_config_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  CustomGame withStations(CustomGame game, List<StationDef> stations) =>
      game.copyWith(config: game.config.copyWith(stations: stations));

  final CustomGame ladder = withStations(
    CustomGame.draft().withName('Garage ladder'),
    [
      for (int i = 1; i <= 3; i++)
        StationDef(key: 'S$i', distanceIndex: i, putts: 5),
    ],
  );

  test('a new game only needs a name', () {
    expect(
      CustomGame.isPlayable(CustomGame.draft().withName('A').config),
      true,
    );
  });

  test('a Score game is saved without a clock', () {
    final timed = ladder.copyWith(
      config: ladder.config.copyWith(scoreTiesOnTime: true),
    );
    expect(timed.config.isTimed, true);
    expect(timed.simplified().config.isTimed, false);
  });

  test('the score is the hits only when every hit is one point', () {
    expect(ladder.scoreIsHits, true);
    final weighted = withStations(ladder, [
      const StationDef(key: 'S1', distanceIndex: 1, putts: 5, weight: 2),
    ]);
    expect(weighted.scoreIsHits, false);
    final target = ladder.copyWith(
      config: ladder.config.copyWith(roundEnd: RoundEnd.targetScore),
    );
    expect(target.scoreIsHits, false);
  });

  test('a target out of reach has to be changed', () {
    // 3 stations of 5 putts, 3 laps: 45 points at most.
    CustomGame target(int score) => ladder.copyWith(
      config: ladder.config.copyWith(
        roundEnd: RoundEnd.targetScore,
        targetScore: score,
        maxLaps: 3,
      ),
    );
    expect(target(45).fault?.text, isNull);
    expect(target(46).fault?.text, contains('at most 45 points'));
  });

  group('an exact target', () {
    CustomGame exact(int score, List<StationDef> stations, {int maxLaps = 0}) =>
        withStations(ladder, stations).copyWith(
          config: ladder.config.copyWith(
            stations: stations,
            roundEnd: RoundEnd.targetScore,
            targetScore: score,
            targetExact: true,
            maxLaps: maxLaps,
          ),
        );
    const twos = StationDef(key: 'S1', distanceIndex: 1, putts: 5, weight: 2);
    const ones = StationDef(key: 'S2', distanceIndex: 2, putts: 1);

    test('has to be a score the stations can add up to', () {
      expect(exact(11, [twos]).fault?.text, contains('exactly 11'));
      expect(exact(12, [twos]).fault?.text, isNull);
      expect(exact(11, [twos, ones]).fault?.text, isNull);
    });

    test('only counts the laps there are', () {
      expect(exact(11, [twos, ones], maxLaps: 1).fault?.text, isNull);
      const threes = StationDef(
        key: 'S1',
        distanceIndex: 1,
        putts: 5,
        weight: 3,
      );
      expect(exact(17, [threes, ones], maxLaps: 1).fault?.text, isNotNull);
      expect(exact(17, [threes, ones], maxLaps: 2).fault?.text, isNull);
    });

    test('can use a bonus', () {
      final bonus = twos.copyWith(
        points: const StationPointsRules(
          firstBonus: StationBonus(enabled: true, points: 1),
        ),
      );
      expect(exact(11, [bonus]).fault?.text, isNull);
    });

    test('an ordinary target may be passed instead', () {
      final game = exact(11, [twos]);
      expect(
        game
            .copyWith(config: game.config.copyWith(targetExact: false))
            .fault
            ?.text,
        isNull,
      );
    });
  });

  test('survives being stored', () {
    final stored = formatConfigToFlatDoc(
      name: ladder.name,
      config: ladder.config,
    );
    final read = formatConfigFromFlatDoc({
      ...stored,
      'stations': [
        for (final s in stored['stations'] as List)
          Map<String, dynamic>.from(s as Map),
      ],
      'practiceGame': true,
    });
    expect(CustomGame.isPlayable(read), true);
    expect(read.name, 'Garage ladder');
    expect(read.stations.map((s) => s.distanceIndex), [1, 2, 3]);
  });

  test('every way to play can be played alone', () {
    for (final end in RoundEnd.values) {
      expect(
        CustomGame.isPlayable(ladder.config.copyWith(roundEnd: end)),
        true,
        reason: end.name,
      );
    }
  });

  test('leaves out formats that cannot be played or saved', () {
    final cfg = ladder.config;
    expect(CustomGame.isPlayable(cfg.copyWith(saveToStats: false)), false);
    expect(
      CustomGame.isPlayable(
        withStations(ladder, [
          const StationDef(key: 'S1', distanceIndex: -1, putts: 2),
        ]).config,
      ),
      false,
    );
    expect(
      CustomGame.isPlayable(
        cfg.copyWith(
          roundEnd: RoundEnd.survival,
          survivalPutting: SurvivalPutting.losePutts,
        ),
      ),
      false,
    );
  });

  test('a chosen distance is kept when saved', () {
    CustomGame chosen(int placeholder) => withStations(ladder, [
      StationDef(
        key: 'S1',
        distanceIndex: placeholder,
        choosesDistance: true,
        putts: 5,
      ),
    ]);
    final back = formatConfigFromFlatDoc(
      formatConfigToFlatDoc(name: 'Mine', config: chosen(1).config),
    );
    expect(back.stations.single.choosesDistance, true);
    expect(chosen(1).fault?.text, isNull);
    // What distance it held before says nothing about the game.
    expect(StationVariant.idFor(back), StationVariant.idFor(chosen(6).config));
  });

  test('a random distance is kept when saved, and has to be a range', () {
    CustomGame between(int min, int max) => withStations(ladder, [
      StationDef(
        key: 'S1',
        distanceIndex: min,
        maxDistanceIndex: max,
        putts: 5,
      ),
    ]);
    final back = formatConfigFromFlatDoc(
      formatConfigToFlatDoc(name: 'Mine', config: between(1, 4).config),
    ).stations.single;
    expect((back.distanceIndex, back.maxDistanceIndex), (1, 4));
    expect(back.isRandom, true);
    expect(between(4, 1).fault?.text, isNotNull);
    expect(
      between(1, FormatConfig.standardDistanceCount).fault?.text,
      isNotNull,
    );
    expect(between(2, 2).simplified().config.stations.single.isRandom, false);
  });
}
