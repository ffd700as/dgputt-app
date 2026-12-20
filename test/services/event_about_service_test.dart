import 'package:dgputt/models/check_in_mode.dart';
import 'package:dgputt/models/event_location.dart';
import 'package:dgputt/models/format_config.dart';
import 'package:dgputt/models/league_event_enums.dart';
import 'package:dgputt/models/league_models.dart';
import 'package:dgputt/services/league/event_about_service.dart';
import 'package:flutter_test/flutter_test.dart';

const _service = EventAboutService();
const _meters = ['3 m', '4 m', '5 m', '6 m', '7 m', '8 m'];
const _feet = ['10 ft', '13 ft', '16 ft', '20 ft', '23 ft', '26 ft'];

EventAboutItem? _item(EventAboutSection? s, String label) {
  if (s == null) return null;
  for (final EventAboutItem i in s.items) {
    if (i.label == label) return i;
  }
  return null;
}

FormatConfig _stations({
  RoundEnd roundEnd = RoundEnd.allStations,
  List<StationDef>? stations,
  StationDistanceMode mode = StationDistanceMode.standard,
  bool survivalIncreasing = false,
  SurvivalLivesStyle livesStyle = SurvivalLivesStyle.count,
  SurvivalPutting putting = SurvivalPutting.makeAll,
  bool scoreTiesOnTime = false,
  String distanceUnit = 'feet',
}) => FormatConfig(
  id: 'custom',
  name: 'T',
  version: 1,
  stations:
      stations ??
      const [
        StationDef(key: 's1', putts: 3, distanceIndex: 0),
        StationDef(key: 's2', putts: 5, distanceIndex: 2, weight: 2),
      ],
  distanceMode: mode,
  roundEnd: roundEnd,
  survivalIncreasing: survivalIncreasing,
  survivalLivesStyle: livesStyle,
  survivalPutting: putting,
  scoreTiesOnTime: scoreTiesOnTime,
  distanceUnit: distanceUnit,
  maxLaps: 3,
);

LeagueEvent _event({
  EventFormat format = EventFormat.stations,
  FormatConfig? cfg,
  String type = 'classic',
}) => LeagueEvent(
  title: 'Tuesday putting',
  format: format,
  type: type,
  formatConfig: cfg,
);

void main() {
  group('sections', () {
    test('drops sections with nothing to show', () {
      final content = _service.build(
        LeagueEvent(format: EventFormat.stormputt),
        standardDistances: _meters,
      );
      final titles = content.sections.map((s) => s.title).toList();
      expect(titles, isNot(contains(EventAboutService.whenAndWhere)));
      expect(titles, isNot(contains(EventAboutService.stationsTitle)));
      expect(titles, contains(EventAboutService.formatAndType));
      expect(titles, contains(EventAboutService.registration));
      expect(content.title, 'Event');
    });

    test('when and where shows date, start and venue with address', () {
      final event = LeagueEvent(
        format: EventFormat.stormputt,
        date: '2026-11-24T18:30:00',
        locationData: const EventLocation(
          displayName: 'Slåtthaug',
          address: 'Slåtthaugvegen 1, Bergen',
        ),
      );
      final s = _service
          .build(event, standardDistances: _meters)
          .section(EventAboutService.whenAndWhere);
      expect(_item(s, 'Date')!.value, 'Tuesday 24 November 2026');
      expect(_item(s, 'Start')!.value, '18:30');
      expect(_item(s, 'Where')!.value, 'Slåtthaug');
      expect(_item(s, 'Where')!.note, 'Slåtthaugvegen 1, Bergen');
    });

    test('old Remote location reads as Online', () {
      final s = _service
          .build(
            LeagueEvent(location: 'Remote', format: EventFormat.stormputt),
            standardDistances: _meters,
          )
          .section(EventAboutService.whenAndWhere);
      expect(_item(s, 'Where')!.value, 'Online');
    });
  });

  group('rounds with their own format', () {
    test('each format gets a section with its rules and stations', () {
      final FormatConfig long = _stations(
        stations: const [StationDef(key: 's1', putts: 4, distanceIndex: 5)],
      ).copyWith(name: 'Long');
      final LeagueEvent event = _event(cfg: long)
        ..rounds = 3
        ..roundFormats = {0: _stations().copyWith(name: 'Short')};
      final content = _service.build(event, standardDistances: _meters);

      final first = content.section('Round 1: Short');
      expect(first!.stations, hasLength(2));
      expect(_item(first, 'Max points')!.value, '13');
      final rest = content.section('Rounds 2 and 3: Long');
      expect(rest!.stations.single.distance, '8 m');
      expect(_item(rest, 'Max points')!.value, '4');
      expect(content.section(EventAboutService.stationsTitle), isNull);
    });

    test('one format for all rounds keeps the single Stations section', () {
      final content = _service.build(
        _event(cfg: _stations())..rounds = 3,
        standardDistances: _meters,
      );
      expect(content.section(EventAboutService.stationsTitle), isNotNull);
    });
  });

  group('rating', () {
    test('doubles are never rated, even with rating on', () {
      final event = _event(cfg: _stations())
        ..ratingEnabled = true
        ..playerMode = PlayerMode.doubles;
      final s = _service
          .build(event, standardDistances: _meters)
          .section(EventAboutService.rating);
      expect(_item(s, 'Rating')!.value, 'Not rated');
    });

    test('rated singles event, left out of Overall', () {
      final event = _event(cfg: _stations())
        ..ratingEnabled = true
        ..countsInAllFormats = false;
      final s = _service
          .build(event, standardDistances: _meters)
          .section(EventAboutService.rating);
      expect(_item(s, 'Rating')!.value, 'Rated');
      expect(_item(s, 'Overall leaderboard')!.value, 'Not counted');
    });
  });

  group('registration', () {
    test('spots taken against the limit, and the check-in mode', () {
      final event = _event(cfg: _stations())
        ..limit = 24
        ..playerCount = 12
        ..registration = true
        ..checkInMode = CheckInMode.admin;
      final s = _service
          .build(event, standardDistances: _meters)
          .section(EventAboutService.registration);
      expect(_item(s, 'Registration')!.value, 'Open');
      expect(_item(s, 'Players')!.value, '12 of 24 spots taken');
      expect(_item(s, 'Check-in')!.value, CheckInMode.admin.label);
    });
  });

  group('cornhole', () {
    test('distance from dstIndex in the viewer unit, and set rules', () {
      final event = _event(format: EventFormat.cornhole)
        ..dstIndex = 3
        ..pointsToWin = 21
        ..winByTwo = true
        ..maxSetsEnabled = true
        ..maxSets = 5;
      final s = _service
          .build(event, standardDistances: _feet)
          .section(EventAboutService.rulesAndScoring);
      expect(_item(s, 'Distance')!.value, '20 ft');
      expect(_item(s, 'First to')!.value, '21');
      expect(_item(s, 'Max sets')!.value, '5');
      expect(s!.bullets, hasLength(2));
    });

    test('no stations section outside Stations', () {
      final content = _service.build(
        _event(format: EventFormat.cornhole, cfg: _stations()),
        standardDistances: _feet,
      );
      expect(content.section(EventAboutService.stationsTitle), isNull);
    });
  });

  group('stations', () {
    test('each station: distance in the viewer unit, putts, points', () {
      final cfg = _stations();
      final metric = _service
          .build(_event(cfg: cfg), standardDistances: _meters)
          .section(EventAboutService.stationsTitle)!;
      expect(metric.stations, hasLength(2));
      expect(metric.stations[0].title, 'S1');
      expect(metric.stations[0].distance, '3 m');
      expect(metric.stations[0].putts, 3);
      expect(metric.stations[1].distance, '5 m');
      expect(metric.stations[1].pointsPerHit, 2);
      expect(_item(metric, 'Layout')!.value, '2 stations, 8 putts');

      final imperial = _service
          .build(_event(cfg: cfg), standardDistances: _feet)
          .section(EventAboutService.stationsTitle)!;
      expect(imperial.stations[1].distance, '16 ft');
    });

    test('custom distances use the format unit and label overrides', () {
      final cfg = _stations(
        mode: StationDistanceMode.custom,
        distanceUnit: 'meter',
        stations: const [
          StationDef(
            key: 's1',
            putts: 2,
            customDistance: '7.5',
            labelOverride: 'Uphill',
            tags: ['Elevated'],
          ),
        ],
      );
      final st = _service
          .build(_event(cfg: cfg), standardDistances: _feet)
          .section(EventAboutService.stationsTitle)!;
      expect(st.stations.single.distance, '7.5 m');
      expect(st.stations.single.title, 'S1 · Uphill');
      expect(st.stations.single.details, contains('Elevated'));
      expect(_item(st, 'Distances'), isNotNull);
    });

    test('shows the description on the station that has one', () {
      final cfg = _stations(
        stations: [
          const StationDef(
            key: 's1',
            putts: 3,
          ).withDescription('Putt from behind the tree'),
          const StationDef(key: 's2', putts: 3),
        ],
      );
      final st = _service
          .build(_event(cfg: cfg), standardDistances: _meters)
          .section(EventAboutService.stationsTitle)!;
      expect(st.stations.first.description, 'Putt from behind the tree');
      expect(st.stations.last.description, isNull);
    });

    test('no distance mode shows no distance', () {
      final cfg = _stations(mode: StationDistanceMode.none);
      final st = _service
          .build(_event(cfg: cfg), standardDistances: _meters)
          .section(EventAboutService.stationsTitle)!;
      expect(st.stations.every((s) => s.distance == null), isTrue);
    });

    test('bonuses listed with fixed scoring only', () {
      const bonuses = StationPointsRules(
        firstBonus: StationBonus(enabled: true, points: 2),
        allBonus: StationBonus(enabled: true, points: 10),
      );
      final fixed = _stations(
        stations: const [
          StationDef(key: 's1', putts: 3, distanceIndex: 0, points: bonuses),
        ],
      );
      final details = _service
          .build(_event(cfg: fixed), standardDistances: _meters)
          .section(EventAboutService.stationsTitle)!
          .stations
          .single
          .details;
      expect(details, contains('First putt made: +2'));
      expect(details, contains('Every putt made: +10'));
      expect(details.any((d) => d.startsWith('Last putt')), isFalse);

      final escalating = _stations(
        stations: [
          StationDef(
            key: 's1',
            putts: 3,
            distanceIndex: 0,
            points: bonuses.copyWith(scoring: StationScoring.escalating),
          ),
        ],
      );
      final escDetails = _service
          .build(_event(cfg: escalating), standardDistances: _meters)
          .section(EventAboutService.stationsTitle)!
          .stations
          .single
          .details;
      expect(escDetails.single, startsWith('Escalating'));
    });

    test('win condition and its settings per round end', () {
      EventAboutSection rules(FormatConfig cfg, {String type = 'classic'}) =>
          _service
              .build(
                _event(cfg: cfg, type: type),
                standardDistances: _meters,
              )
              .section(EventAboutService.rulesAndScoring)!;

      final score = rules(_stations());
      expect(_item(score, 'Win condition')!.value, 'Score');
      expect(_item(score, 'Max points')!.value, '${_stations().maxPoints}');

      final target = rules(_stations(roundEnd: RoundEnd.targetScore));
      expect(_item(target, 'Win condition')!.value, 'Target score');
      expect(_item(target, 'Target')!.value, '50 points');
      expect(_item(target, 'Lap limit')!.value, '3 laps');

      final horse = rules(
        _stations(
          roundEnd: RoundEnd.survival,
          livesStyle: SurvivalLivesStyle.word,
          putting: SurvivalPutting.fixedPutts,
        ),
      );
      expect(_item(horse, 'Word')!.value, 'HORSE');
      expect(_item(horse, 'Word')!.note, '5 lives');

      final survival = rules(_stations(roundEnd: RoundEnd.survival));
      expect(_item(survival, 'Lives')!.value, '2');

      final time = rules(_stations(roundEnd: RoundEnd.time));
      expect(_item(time, 'Clock')!.value, 'Per station');
      expect(_item(time, 'Miss penalty')!.value, '+5 s per missed putt');
      expect(time.bullets, isNotEmpty);

      final bracket = rules(
        _stations(
          roundEnd: RoundEnd.survival,
          livesStyle: SurvivalLivesStyle.word,
          putting: SurvivalPutting.fixedPutts,
        ),
        type: 'bracket',
      );
      expect(bracket.bullets.last, contains('hit percentage'));
    });

    test('score settled on time shows the clock', () {
      final s = _service
          .build(
            _event(cfg: _stations(scoreTiesOnTime: true)),
            standardDistances: _meters,
          )
          .section(EventAboutService.rulesAndScoring)!;
      expect(_item(s, 'Clock'), isNotNull);
      expect(_item(s, 'Win condition')!.note, contains('lower time'));
    });

    test('increasing Survival notes the distance step', () {
      final cfg = _stations(
        roundEnd: RoundEnd.survival,
        survivalIncreasing: true,
        stations: const [StationDef(key: 's1', putts: 3, distanceIndex: 1)],
      );
      final st = _service
          .build(_event(cfg: cfg), standardDistances: _meters)
          .section(EventAboutService.stationsTitle)!
          .stations
          .single;
      expect(st.distance, '4 m');
      expect(st.details.single, contains('steps up'));
    });
  });
}
