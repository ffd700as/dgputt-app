import 'package:dgputt/models/format_config.dart';
import 'package:dgputt/services/league/stations/station_guide_service.dart';
import 'package:flutter_test/flutter_test.dart';

const _service = StationGuideService();
const _meters = ['4 m', '5 m', '6 m', '7 m'];

const _plain = StationDef(key: 'S1', putts: 3, distanceIndex: 1, weight: 2);

FormatConfig _cfg(StationDef station) => FormatConfig.starter().copyWith(
  stations: [station],
  distanceMode: StationDistanceMode.standard,
);

Map<String, String> _items(StationGuide g) => {
  for (final i in g.items) i.label: i.value,
};

void main() {
  test('Score: everything about the station', () {
    final g = _service.guide(
      _cfg(
        _plain
            .copyWith(
              labelOverride: 'Uphill',
              tags: ['Elevated', 'Obstacle'],
              points: const StationPointsRules(
                firstBonus: StationBonus(enabled: true, points: 1),
                allBonus: StationBonus(enabled: true, points: 5),
              ),
            )
            .withDescription('Kneel down'),
      ),
      0,
      _meters,
    );
    expect(g.title, 'S1 · Uphill');
    expect(g.whatToDo, 'Take 3 putts from 5 m.');
    expect(g.description, 'Kneel down');
    expect(g.distance, '5 m');
    expect(g.elevatedBasket, isTrue);
    expect(g.obstacle, isTrue);
    expect(g.ground, StationGround.flat);
    expect(_items(g), {
      'Distance': '5 m',
      'Putts': '3',
      'Points per make': '2',
      'First putt made': '+1',
      'Every putt made': '+5',
      'Most points here': '12',
      'Tags': 'Elevated, Obstacle',
    });
  });

  test('a station without a distance leaves it out', () {
    final cfg = _cfg(_plain.copyWith(putts: 1))
        .copyWith(distanceMode: StationDistanceMode.none);
    final g = _service.guide(cfg, 0, _meters);
    expect(g.whatToDo, 'Take 1 putt.');
    expect(g.distance, isNull);
    expect(g.elevatedBasket, isFalse);
    expect(_items(g).containsKey('Distance'), isFalse);
  });

  test('uphill and downhill tags set the ground, both cancel out', () {
    StationGround ground(List<String> tags) =>
        _service.guide(_cfg(_plain.copyWith(tags: tags)), 0, _meters).ground;
    expect(ground(['uphill ']), StationGround.uphill);
    expect(ground(['Downhill']), StationGround.downhill);
    expect(ground(['Uphill', 'Downhill']), StationGround.flat);
    expect(ground([]), StationGround.flat);
  });

  test('admins are always offered the tags that change the drawing', () {
    expect(StationGuideService.withDrawingTags(['Marksman', 'elevated']), [
      'Marksman',
      'elevated',
      'Uphill',
      'Downhill',
      'Obstacle',
    ]);
  });

  test('escalating points', () {
    final g = _service.guide(
      _cfg(
        _plain.copyWith(
          points: const StationPointsRules(scoring: StationScoring.escalating),
        ),
      ),
      0,
      _meters,
    );
    expect(_items(g)['Points per make'], 'Escalating');
    // 2 + 4 + 6.
    expect(_items(g)['Most points here'], '12');
  });

  test('a time limit has no bonuses', () {
    final cfg = _cfg(
      _plain.copyWith(
        points: const StationPointsRules(
          allBonus: StationBonus(enabled: true, points: 5),
        ),
      ),
    ).copyWith(timeLimitSeconds: 60);
    final items = _items(_service.guide(cfg, 0, _meters));
    expect(items.containsKey('Every putt made'), isFalse);
    expect(items['Most points here'], '6');
  });

  test('Survival: what a miss costs, and no points', () {
    final cfg = _cfg(_plain).copyWith(
      roundEnd: RoundEnd.survival,
      survivalLivesStyle: SurvivalLivesStyle.count,
      survivalPutting: SurvivalPutting.makeAll,
    );
    final g = _service.guide(cfg, 0, _meters);
    expect(
      g.whatToDo,
      'Keep putting from 5 m until you have made 3. Every miss costs a life.',
    );
    expect(_items(g).keys, ['Distance', 'Putts']);
  });

  test('Survival that steps up shows the distance on this page', () {
    final cfg = _cfg(_plain).copyWith(
      roundEnd: RoundEnd.survival,
      survivalIncreasing: true,
      survivalPutting: SurvivalPutting.fixedPutts,
    );
    expect(
      _items(_service.guide(cfg, 0, _meters, sequence: 2))['Distance'],
      '7 m',
    );
  });

  test('Gauntlet and Time say what it takes', () {
    final gauntlet = _cfg(_plain)
        .copyWith(roundEnd: RoundEnd.gauntlet, gauntletMakesToAdvance: 2);
    expect(
      _service.guide(gauntlet, 0, _meters).whatToDo,
      'Take 3 putts from 5 m. Make at least 2 to clear the station.',
    );
    final time = _cfg(_plain)
        .copyWith(roundEnd: RoundEnd.time, missPenaltySeconds: 5);
    expect(
      _service.guide(time, 0, _meters).whatToDo,
      'Take 3 putts from 5 m. Be quick, but every miss adds 5 seconds.',
    );
  });

  test('a tie-break has points per make but no bonuses', () {
    final cfg = _cfg(
      _plain.copyWith(
        points: const StationPointsRules(
          allBonus: StationBonus(enabled: true, points: 5),
        ),
      ),
    );
    final g = _service.guide(cfg, 0, _meters, tieBreak: true);
    expect(g.whatToDo, 'Tie-break on the last station. Take 3 putts from 5 m.');
    expect(_items(g), {
      'Distance': '5 m',
      'Putts': '3',
      'Points per make': '2',
    });
  });
}
