import 'package:dgputt/models/format_config.dart';
import 'package:dgputt/services/league/stations/format_config_service.dart';
import 'package:flutter_test/flutter_test.dart';

/// A format saved as a template and read back.
FormatConfig _roundTrip(FormatConfig cfg) =>
    formatConfigFromFlatDoc(formatConfigToFlatDoc(name: cfg.name, config: cfg));

List<StationDef> _stations(int n, {int putts = 5}) => [
  for (int i = 0; i < n; i++)
    StationDef(key: 'S${i + 1}', putts: putts, distanceIndex: i),
];

void main() {
  group('Template documents', () {
    test('keep every format-wide setting', () {
      final FormatConfig cfg = FormatConfig(
        id: 'custom',
        name: 'Everything',
        version: 1,
        stations: _stations(3),
        distanceMode: StationDistanceMode.standard,
        roundEnd: RoundEnd.gauntlet,
        targetScore: 21,
        targetExact: true,
        maxLaps: 5,
        horseWord: 'PUTT',
        survivalLives: 4,
        survivalLivesStyle: SurvivalLivesStyle.word,
        survivalPutting: SurvivalPutting.fixedPutts,
        gauntletRoute: GauntletRoute.thereAndBack,
        gauntletAfterMiss: GauntletMiss.backToStart,
        gauntletMaxAttempts: 30,
        gauntletMakesToAdvance: 3,
        stationOrder: StationOrder.byMakes,
        byMakesAttempts: 10,
        timeMode: TimeMode.continuous,
        missPenaltySeconds: 10,
        scoreTiesOnTime: true,
        timeLimitSeconds: 180,
        rounds: 6,
      );
      final Map<String, dynamic> expected = cfg.toJson()
        ..remove('id')
        ..remove('version');
      final Map<String, dynamic> back = _roundTrip(cfg).toJson()
        ..remove('id')
        ..remove('version');
      expect(back, expected);
    });

    test('Gauntlet options survive', () {
      final FormatConfig back = _roundTrip(
        FormatConfig(
          id: 'custom',
          name: 'Ladder',
          version: 1,
          stations: _stations(4, putts: 3),
          roundEnd: RoundEnd.gauntlet,
          gauntletRoute: GauntletRoute.thereAndBack,
          gauntletAfterMiss: GauntletMiss.tryAgain,
          gauntletMaxAttempts: 30,
          gauntletMakesToAdvance: 2,
        ),
      );
      expect(back.isGauntlet, isTrue);
      expect(back.gauntletRoute, GauntletRoute.thereAndBack);
      expect(back.gauntletAfterMiss, GauntletMiss.tryAgain);
      expect(back.gauntletMaxAttempts, 30);
      expect(back.gauntletMakesToAdvance, 2);
    });

    test('Score by makes survives', () {
      final FormatConfig back = _roundTrip(
        FormatConfig(
          id: 'custom',
          name: 'JYLY',
          version: 1,
          stations: _stations(6),
          stationOrder: StationOrder.byMakes,
          byMakesAttempts: 10,
        ),
      );
      expect(back.isByMakes, isTrue);
      expect(back.byMakesAttempts, 10);
    });

    test('Exact target survives', () {
      final FormatConfig back = _roundTrip(
        FormatConfig(
          id: 'custom',
          name: '21',
          version: 1,
          stations: _stations(3),
          roundEnd: RoundEnd.targetScore,
          targetScore: 21,
          targetExact: true,
        ),
      );
      expect(back.isExactTarget, isTrue);
      expect(back.targetScore, 21);
    });

    test('templates saved before newer settings get their defaults', () {
      final FormatConfig back = formatConfigFromFlatDoc(<String, dynamic>{
        'name': 'Old',
        'roundEnd': 'gauntlet',
        'stations': [
          {'key': 'S1', 'putts': 3},
          {'key': 'S2', 'putts': 3},
        ],
        'createdAt': 'not a model field',
      });
      expect(back.name, 'Old');
      expect(back.isGauntlet, isTrue);
      expect(back.gauntletRoute, GauntletRoute.oneWay);
      expect(back.stationOrder, StationOrder.inOrder);
      expect(back.targetExact, isFalse);
      expect(back.timeLimitSeconds, 0);
      expect(back.stations.length, 2);
    });

    test('the document keeps its own name and station count', () {
      final Map<String, dynamic> doc = formatConfigToFlatDoc(
        name: 'Shown name',
        config: FormatConfig(
          id: 'abc',
          name: 'Model name',
          version: 7,
          stations: _stations(2),
        ),
      );
      expect(doc['name'], 'Shown name');
      expect(doc['stationCount'], 2);
      expect(doc.containsKey('id'), isFalse);
      expect(doc.containsKey('version'), isFalse);
    });
  });
}
