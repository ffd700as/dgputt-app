import 'package:dgputt/models/format_config.dart';
import 'package:dgputt/models/league_models.dart';
import 'package:flutter_test/flutter_test.dart';

const _first = FormatConfig(
  id: 'custom',
  name: 'Short',
  version: 1,
  stations: [
    StationDef(key: 'S1', putts: 3),
    StationDef(key: 'S2', putts: 3),
  ],
  roundEnd: RoundEnd.allStations,
);

const _second = FormatConfig(
  id: 'custom',
  name: 'Long',
  version: 1,
  stations: [
    StationDef(key: 'S1', putts: 5, weight: 2),
    StationDef(key: 'S2', putts: 5, weight: 2),
    StationDef(key: 'S3', putts: 5, weight: 2),
  ],
  roundEnd: RoundEnd.allStations,
);

Map<String, dynamic> _eventJson({Object? roundFormats}) => <String, dynamic>{
  'title': 'Weekly',
  'format': 'stations',
  'playerMode': 'singles',
  'formatConfig': _second.toJson(),
  'roundFormats': ?roundFormats,
};

void main() {
  group('Per-round station formats', () {
    test('a round without its own format plays the event format', () {
      final LeagueEvent e = LeagueEvent.fromJson(_eventJson());

      expect(e.hasRoundFormats, isFalse);
      expect(e.formatConfigForRound(0)?.name, 'Long');
      expect(e.formatConfigForRound(null)?.name, 'Long');
    });

    test('an earlier round keeps the format it was played with', () {
      final LeagueEvent e = LeagueEvent.fromJson(
        _eventJson(roundFormats: LeagueEvent.roundFormatsToJson({0: _first})),
      );

      expect(e.formatConfigForRound(0)?.name, 'Short');
      expect(e.formatConfigForRound(1)?.name, 'Long');
      expect(e.requiredPuttsPerStationForRound(0), [3, 3]);
      expect(e.requiredPuttsPerStationForRound(1), [5, 5, 5]);
      expect(e.totalPuttsRequiredForRound(0), 6);
      expect(e.totalPuttsRequiredForRound(1), 15);
      expect(e.stationWeightsForRound(0), [1, 1]);
      expect(e.stationWeightsForRound(1), [2, 2, 2]);
    });

    test('reads the list the Realtime Database makes of round keys', () {
      // Keys '0' and '2' come back as a list with a gap.
      final LeagueEvent e = LeagueEvent.fromJson(
        _eventJson(roundFormats: [_first.toJson(), null, _first.toJson()]),
      );

      expect(e.roundFormats.keys, unorderedEquals([0, 2]));
      expect(e.formatConfigForRound(1)?.name, 'Long');
      expect(e.formatConfigForRound(2)?.name, 'Short');
    });

    test('round formats survive a write and a read', () {
      final LeagueEvent e = LeagueEvent.fromJson(
        _eventJson(roundFormats: LeagueEvent.roundFormatsToJson({0: _first})),
      );
      final LeagueEvent reloaded = LeagueEvent.fromJson(e.toJson());

      expect(reloaded.formatConfigForRound(0)?.name, 'Short');
      expect(reloaded.formatConfigForRound(1)?.name, 'Long');
    });

    test('scores add up: each round scores with its own stations', () {
      final LeagueEvent e = LeagueEvent.fromJson(
        _eventJson(roundFormats: LeagueEvent.roundFormatsToJson({0: _first})),
      );

      expect(e.formatConfigForRound(0)!.roundPoints([2, 3]), 5);
      expect(e.formatConfigForRound(1)!.roundPoints([2, 3, 4]), 18);
    });
  });
}
