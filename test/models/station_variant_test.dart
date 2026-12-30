import 'package:dgputt/models/format_config.dart';
import 'package:dgputt/models/game.dart';
import 'package:dgputt/models/station_variant.dart';
import 'package:dgputt/services/data/convert_services.dart';
import 'package:dgputt/utils/stats_keys.dart';
import 'package:flutter_test/flutter_test.dart';

FormatConfig _cfg({
  RoundEnd end = RoundEnd.allStations,
  List<StationDef>? stations,
  String name = 'Test',
}) => FormatConfig(
  id: 'custom',
  name: name,
  version: 1,
  distanceMode: StationDistanceMode.standard,
  roundEnd: end,
  stations:
      stations ??
      const [
        StationDef(key: 'S1', distanceIndex: 1, putts: 3),
        StationDef(key: 'S2', distanceIndex: 4, putts: 2),
      ],
);

void main() {
  test('ids are permanent: never edit these to make the test pass', () {
    expect(
      {
        for (final r in RoundEnd.values)
          r: StationVariant.gameKeyFor(_cfg(end: r)),
      },
      {
        RoundEnd.allStations: 'stations_score0f063e4cb4a',
        RoundEnd.targetScore: 'stations_target0effa2e4ecb',
        RoundEnd.survival: 'stations_lives0233c3bb70f',
        RoundEnd.time: 'stations_time0f6706879ab',
        RoundEnd.gauntlet: 'stations_gauntlet082c9f1bbc6',
      },
    );
  });

  test('names, tags and the save option do not change the id', () {
    final base = _cfg();
    final other = base.copyWith(
      name: 'Another name',
      saveToStats: true,
      distanceUnit: 'meter',
      stations: [
        base.stations[0].copyWith(
          key: 'x',
          labelOverride: 'Hill',
          tags: ['Downhill'],
        ),
        base.stations[1],
      ],
    );
    expect(StationVariant.idFor(other), StationVariant.idFor(base));
  });

  test('a config keeps its id through storage', () {
    for (final r in RoundEnd.values) {
      final cfg = _cfg(end: r);
      expect(
        StationVariant.idFor(FormatConfig.fromJson(cfg.toJson())),
        StationVariant.idFor(cfg),
      );
    }
  });

  test('settings the win condition ignores do not change the id', () {
    final survival = _cfg(end: RoundEnd.survival);
    expect(
      StationVariant.idFor(
        survival.copyWith(
          missPenaltySeconds: 20,
          targetScore: 99,
          timeLimitSeconds: 60,
          stations: [for (final s in survival.stations) s.copyWith(weight: 7)],
        ),
      ),
      StationVariant.idFor(survival),
    );
  });

  test('rounds share the id of the same stations written out', () {
    for (final end in [RoundEnd.allStations, RoundEnd.time]) {
      final once = _cfg(end: end);
      final twice = once.copyWith(rounds: 2);
      final byHand = once.copyWith(
        stations: [...once.stations, ...once.stations],
      );
      expect(StationVariant.idFor(twice), StationVariant.idFor(byHand));
      expect(StationVariant.idFor(twice), isNot(StationVariant.idFor(once)));
    }
    final target = _cfg(end: RoundEnd.targetScore);
    expect(
      StationVariant.idFor(target.copyWith(rounds: 2)),
      StationVariant.idFor(target),
    );
  });

  test('a word and the same number of lives are one variant', () {
    final lives = _cfg(end: RoundEnd.survival).copyWith(survivalLives: 5);
    expect(
      StationVariant.idFor(
        lives.copyWith(
          survivalLivesStyle: SurvivalLivesStyle.word,
          horseWord: 'HORSE',
        ),
      ),
      StationVariant.idFor(lives),
    );
  });

  test('rules, putts, distances and station order change the id', () {
    final base = _cfg();
    final time = _cfg(end: RoundEnd.time);
    final a = base.stations[0], b = base.stations[1];
    final ids = {
      for (final c in [
        base,
        base.copyWith(stations: [b, a]),
        base.copyWith(stations: [a.copyWith(putts: 4), b]),
        base.copyWith(stations: [a.copyWith(distanceIndex: 2), b]),
        base.copyWith(stations: [a.copyWith(maxDistanceIndex: 2), b]),
        base.copyWith(stations: [a.copyWith(maxDistanceIndex: 3), b]),
        base.copyWith(stations: [a.copyWith(weight: 2), b]),
        base.copyWith(timeLimitSeconds: 60),
        base.copyWith(scoreTiesOnTime: true),
      ])
        StationVariant.idFor(c),
    };
    expect(ids, hasLength(9));
    expect(
      StationVariant.idFor(time.copyWith(missPenaltySeconds: 10)),
      isNot(StationVariant.idFor(time)),
    );
  });

  test('stored names are not taken for another game', () {
    for (final r in RoundEnd.values) {
      final key = StationVariant.gameKeyFor(_cfg(end: r));
      expect(gameTypeFromKey(key), isNull);
      expect(StationVariant.roundEndOf(key), r);
      expect(statsKeyIsVariantOf(key, StationVariant.gameFor(r)), isTrue);
    }
    expect(
      ConvertServices().convertDbGameString('stations_lives0abc'),
      'Stations Survival',
    );
    expect(ConvertServices().convertDstIndexToMeterFeet('stations_lives0'), '');
    expect(StationVariant.nameOf('survival2s'), isNull);
  });

  group('saving to statistics', () {
    test('needs a standard distance on every station', () {
      final ok = _cfg().copyWith(saveToStats: true);
      expect(ok.savesToStats, isTrue);
      expect(ok.validate(), isNull);
      for (final bad in [
        ok.copyWith(
          stations: [
            ok.stations[0],
            ok.stations[1].copyWith(distanceIndex: -1),
          ],
        ),
        ok.copyWith(distanceMode: StationDistanceMode.custom),
        ok.copyWith(distanceMode: StationDistanceMode.none),
      ]) {
        expect(bad.savesToStats, isFalse);
        expect(bad.validate(), contains('standard distance'));
        expect(bad.copyWith(saveToStats: false).validate(), isNull);
      }
    });

    test('is off for formats saved before the option', () {
      final json = _cfg().toJson()..remove('saveToStats');
      expect(FormatConfig.fromJson(json).saveToStats, isFalse);
    });
  });
}
