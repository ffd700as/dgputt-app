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

List<String> _notes(StationGuide g) => [for (final n in g.notes) n.text];

List<(int, GauntletMove, String)> _rules(FormatConfig cfg, int index) => [
  for (final r in _service.gauntletRules(cfg, index)) (r.made, r.move, r.text),
];

void main() {
  test('Score: putts, points, bonuses and the most points', () {
    final g = _service.guide(
      _cfg(
        _plain
            .copyWith(
              labelOverride: 'Uphill',
              tags: ['Elevated', 'Obstacle', 'Left hand'],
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
    expect(g.description, 'Kneel down');
    expect(g.distance, '5 m');
    expect(g.elevatedBasket, isTrue);
    expect(g.obstacle, isTrue);
    expect(g.ground, StationGround.flat);
    expect(g.putts.values, ['2', '2', '2']);
    expect(g.putts.firstBonus, 1);
    expect(g.putts.lastBonus, isNull);
    expect(g.putts.allBonus, 5);
    expect(g.putts.max, 12);
    expect(g.notes, isEmpty);
    expect(g.gauntletRules, isEmpty);
    // The drawing shows the distance and its own tags.
    expect(_items(g), {'Tags': 'Left hand'});
  });

  test('a station without a distance leaves it out', () {
    final cfg = _cfg(_plain.copyWith(putts: 1))
        .copyWith(distanceMode: StationDistanceMode.none);
    final g = _service.guide(cfg, 0, _meters);
    expect(g.distance, isNull);
    expect(g.elevatedBasket, isFalse);
    expect(g.putts.values, ['2']);
    expect(g.items, isEmpty);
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

  test('the win condition sign', () {
    const second = StationDef(key: 'S2', putts: 3, distanceIndex: 2);
    final base = _cfg(_plain).copyWith(stations: [_plain, second]);
    (WinConditionSymbol, String)? sign(FormatConfig cfg) {
      final s = _service.winConditionSign(cfg);
      return s == null ? null : (s.symbol, s.text);
    }

    expect(sign(base), isNull);
    expect(sign(base.copyWith(stationOrder: StationOrder.byMakes)), isNull);
    expect(sign(base.copyWith(scoreTiesOnTime: true)), (
      WinConditionSymbol.stopwatch,
      'Ties: lowest time',
    ));
    expect(sign(base.copyWith(timeLimitSeconds: 120)), (
      WinConditionSymbol.hourglass,
      '2 min',
    ));

    final time = base.copyWith(roundEnd: RoundEnd.time);
    expect(sign(time.copyWith(missPenaltySeconds: 0)), (
      WinConditionSymbol.stopwatch,
      'Lowest time',
    ));
    expect(sign(time.copyWith(missPenaltySeconds: 5)), (
      WinConditionSymbol.stopwatch,
      'Lowest time, miss +5 s',
    ));

    final target = base.copyWith(
      roundEnd: RoundEnd.targetScore,
      targetScore: 21,
    );
    expect(sign(target.copyWith(targetExact: false)), (
      WinConditionSymbol.bullseye,
      'First to 21',
    ));
    expect(sign(target.copyWith(targetExact: true)), (
      WinConditionSymbol.bullseye,
      'Exactly 21',
    ));

    final survival = base.copyWith(
      roundEnd: RoundEnd.survival,
      survivalLivesStyle: SurvivalLivesStyle.count,
      survivalLives: 3,
    );
    expect(sign(survival), (WinConditionSymbol.heart, '3 lives'));
    expect(sign(survival.copyWith(survivalLives: 1)), (
      WinConditionSymbol.heart,
      '1 life',
    ));
    expect(
      sign(
        survival.copyWith(
          stations: [_plain],
          survivalPutting: SurvivalPutting.losePutts,
        ),
      ),
      (WinConditionSymbol.heart, '3 lives'),
    );
    expect(
      sign(
        survival.copyWith(
          survivalLivesStyle: SurvivalLivesStyle.word,
          horseWord: 'PUTT',
        ),
      ),
      (WinConditionSymbol.word, 'PUTT'),
    );

    final gauntlet = base.copyWith(roundEnd: RoundEnd.gauntlet);
    expect(sign(gauntlet.copyWith(gauntletRoute: GauntletRoute.oneWay)), (
      WinConditionSymbol.steps,
      'Reach S2',
    ));
    expect(sign(gauntlet.copyWith(gauntletRoute: GauntletRoute.thereAndBack)), (
      WinConditionSymbol.steps,
      'Reach S2 and back',
    ));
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
    expect(g.putts.values, ['2', '4', '6']);
    expect(g.putts.max, 12);
  });

  test('a time limit has no bonuses', () {
    final cfg = _cfg(
      _plain.copyWith(
        points: const StationPointsRules(
          allBonus: StationBonus(enabled: true, points: 5),
        ),
      ),
    ).copyWith(timeLimitSeconds: 60);
    final g = _service.guide(cfg, 0, _meters);
    expect(g.putts.allBonus, isNull);
    expect(g.putts.max, 6);
    expect(_notes(g), ['Putts released before time runs out count.']);
  });

  test('Survival: what a miss costs, and no points', () {
    final cfg = _cfg(_plain).copyWith(
      roundEnd: RoundEnd.survival,
      survivalLivesStyle: SurvivalLivesStyle.count,
      survivalPutting: SurvivalPutting.makeAll,
    );
    final g = _service.guide(cfg, 0, _meters);
    expect(g.putts.values, ['', '', '']);
    expect(g.putts.max, isNull);
    expect(g.notes.first.symbol, WinConditionSymbol.heart);
    expect(_notes(g), [
      'A miss costs a life.',
      'Keep putting until you have made them all.',
    ]);
    final losePutts = _service.guide(
      cfg.copyWith(survivalPutting: SurvivalPutting.losePutts),
      0,
      _meters,
    );
    // Putts left differ per player: no putters, the note says it.
    expect(losePutts.putts.values, isEmpty);
    expect(_notes(losePutts), [
      'One putt per life left. A missed putt is gone next time.',
    ]);
    expect(
      _notes(
        _service.guide(
          cfg.copyWith(
            survivalLivesStyle: SurvivalLivesStyle.word,
            survivalPutting: SurvivalPutting.fixedPutts,
          ),
          0,
          _meters,
        ),
      ),
      ['A miss is a letter.'],
    );
  });

  test('Survival that steps up shows the distance on this page', () {
    final cfg = _cfg(_plain).copyWith(
      roundEnd: RoundEnd.survival,
      survivalIncreasing: true,
      survivalPutting: SurvivalPutting.fixedPutts,
    );
    final g = _service.guide(cfg, 0, _meters, sequence: 2);
    expect(g.distance, '7 m');
    expect(_notes(g), contains('Longer every time the station is played.'));
  });

  test('Time: be quick, and no number the sign already has', () {
    final time = _cfg(_plain).copyWith(roundEnd: RoundEnd.time);
    expect(
      _notes(_service.guide(time.copyWith(missPenaltySeconds: 5), 0, _meters)),
      ['Be quick, but every miss costs time.'],
    );
    expect(
      _notes(_service.guide(time.copyWith(missPenaltySeconds: 0), 0, _meters)),
      ['Be quick.'],
    );
  });

  group('Gauntlet: what it takes to move on, and when you go back', () {
    final five = _cfg(_plain).copyWith(
      roundEnd: RoundEnd.gauntlet,
      stations: [
        for (int i = 0; i < 5; i++)
          StationDef(key: 'S${i + 1}', putts: 3, distanceIndex: 1),
      ],
      gauntletMakesToAdvance: 2,
      gauntletRoute: GauntletRoute.oneWay,
    );

    test('back one on a full miss', () {
      expect(
        _rules(five.copyWith(gauntletAfterMiss: GauntletMiss.backOne), 2),
        [
          (2, GauntletMove.onward, '2 or more: on to S4'),
          (1, GauntletMove.stay, 'Make 1: try S3 again'),
          (0, GauntletMove.back, 'Miss all: back to S2'),
        ],
      );
    });

    test('try again, needing all of them', () {
      final cfg = five.copyWith(
        gauntletAfterMiss: GauntletMiss.tryAgain,
        gauntletMakesToAdvance: 0,
      );
      expect(_rules(cfg, 2), [
        (3, GauntletMove.onward, 'Make all 3: on to S4'),
        (2, GauntletMove.stay, 'Otherwise: try S3 again'),
      ]);
    });

    test('back to start', () {
      expect(
        _rules(five.copyWith(gauntletAfterMiss: GauntletMiss.backToStart), 2),
        [
          (2, GauntletMove.onward, '2 or more: on to S4'),
          (1, GauntletMove.back, 'Make 1: back to S2'),
          (0, GauntletMove.toStart, 'Miss all: back to S1'),
        ],
      );
    });

    test('S1 has nowhere to go back to, the last one finishes', () {
      final cfg = five.copyWith(gauntletAfterMiss: GauntletMiss.backOne);
      expect(_rules(cfg, 0), [
        (2, GauntletMove.onward, '2 or more: on to S2'),
        (1, GauntletMove.stay, 'Otherwise: try S1 again'),
      ]);
      expect(_rules(cfg, 4).first, (2, GauntletMove.finish, '2 or more: done'));
    });

    test('there and back names no station it cannot know', () {
      final cfg = five.copyWith(
        gauntletAfterMiss: GauntletMiss.backOne,
        gauntletRoute: GauntletRoute.thereAndBack,
      );
      expect(_rules(cfg, 2).first.$3, '2 or more: on to the next station');
      expect(_rules(cfg, 2).last.$3, 'Miss all: back one station');
      expect(_rules(cfg, 4).first.$3, '2 or more: turn back to S4');
    });

    test('the guide has the rules and no points', () {
      final g = _service.guide(five, 2, _meters);
      expect(g.gauntletRules, isNotEmpty);
      expect(g.putts.max, isNull);
    });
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
    expect(g.putts.values, ['2', '2', '2']);
    expect(g.putts.allBonus, isNull);
    expect(g.putts.max, 6);
    expect(_notes(g), ['Tie-break on the last station.']);
  });
}
