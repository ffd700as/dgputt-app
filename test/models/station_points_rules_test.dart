import 'package:dgputt/models/format_config.dart';
import 'package:flutter_test/flutter_test.dart';

/// First/last putt bonus at the default +1.
const _plus1 = StationBonus(enabled: true);

/// Made-every-putt bonus at the default +5.
const _all5 = StationBonus(enabled: true, points: 5);

int _pts(
  StationPointsRules r, {
  required int hits,
  int putts = 5,
  int weight = 1,
  int? mask,
}) => r.stationPoints(hits: hits, putts: putts, weight: weight, madeMask: mask);

void main() {
  group('fixed', () {
    const r = StationPointsRules();

    test('each make is worth the station points', () {
      expect(_pts(r, hits: 3, weight: 2), 6);
    });

    test('no makes, no points', () {
      expect(_pts(r, hits: 0, weight: 2), 0);
    });
  });

  group('escalating', () {
    const r = StationPointsRules(scoring: StationScoring.escalating);

    test('1, 2, 3 made = 1, 3, 6 with 1 point per hit', () {
      expect(_pts(r, hits: 1), 1);
      expect(_pts(r, hits: 2), 3);
      expect(_pts(r, hits: 3), 6);
      expect(_pts(r, hits: 5), 15);
    });

    test('scales with the station points', () {
      expect(_pts(r, hits: 3, weight: 2), 12);
    });
  });

  group('default bonuses, 1 point per hit, 5 putts', () {
    const r = StationPointsRules(
      firstBonus: _plus1,
      lastBonus: _plus1,
      allBonus: _all5,
    );

    test('making all 5: 5 + first 1 + last 1 + all 5 = 12', () {
      expect(_pts(r, hits: 5, mask: 0x1F), 12);
    });

    test('first only made: 1 + first 1 = 2', () {
      expect(_pts(r, hits: 1, mask: 0x01), 2);
    });

    test('last only made: 1 + last 1 = 2', () {
      expect(_pts(r, hits: 1, mask: 0x10), 2);
    });

    test('a middle putt earns no bonus', () {
      expect(_pts(r, hits: 1, mask: 0x04), 1);
    });

    test('without a made-putt record only the all bonus can apply', () {
      expect(_pts(r, hits: 5), 10);
      expect(_pts(r, hits: 4), 4);
    });
  });

  test('bonuses are fixed points, whatever the station is worth', () {
    const r = StationPointsRules(
      firstBonus: StationBonus(enabled: true, points: 7),
      lastBonus: StationBonus(enabled: true, points: 3),
      allBonus: StationBonus(enabled: true, points: 25),
    );
    // 4 putts at 3 points, all made: 12 + 7 + 3 + 25 = 47.
    expect(_pts(r, hits: 4, putts: 4, weight: 3, mask: 0xF), 47);
  });

  test('bonuses switched off add nothing', () {
    const r = StationPointsRules(
      firstBonus: StationBonus(points: 9),
      allBonus: StationBonus(points: 50),
    );
    expect(_pts(r, hits: 5, mask: 0x1F), 5);
  });

  test('the choices are 1-10 for first/last and 5-50 in fives for all', () {
    expect(StationPointsRules.puttBonusChoices, [
      for (int i = 1; i <= 10; i++) i,
    ]);
    expect(StationPointsRules.allBonusChoices, [
      for (int i = 5; i <= 50; i += 5) i,
    ]);
    const r = StationPointsRules();
    expect(r.firstBonus.points, 1);
    expect(r.lastBonus.points, 1);
    expect(r.allBonus.points, 5);
  });

  test('saved points snap to the nearest choice', () {
    final r = StationPointsRules.fromJson({
      'firstBonus': {'enabled': true, 'points': 14},
      'allBonus': {'enabled': true, 'points': 12},
    });
    expect(r.firstBonus.points, 10);
    expect(r.allBonus.points, 10);
  });

  test('escalating stations ignore bonuses, even stored ones', () {
    const r = StationPointsRules(
      scoring: StationScoring.escalating,
      firstBonus: _plus1,
      lastBonus: _plus1,
      allBonus: _all5,
    );
    expect(r.bonusesAllowed, isFalse);
    expect(r.needsPuttOrder, isFalse);
    // Just the escalating base: 1 + 2 + 3 + 4 + 5.
    expect(_pts(r, hits: 5, mask: 0x1F), 15);
    expect(_pts(r, hits: 2, mask: 0x12), 3);
  });

  test('station rules survive a format JSON round trip', () {
    const cfg = FormatConfig(
      id: 'custom',
      name: 'T',
      version: 1,
      stations: [
        StationDef(
          key: 'S1',
          putts: 5,
          points: StationPointsRules(
            lastBonus: StationBonus(enabled: true, points: 3),
          ),
        ),
        StationDef(key: 'S2', putts: 5),
      ],
    );
    final back = FormatConfig.fromJson(cfg.toJson());
    final p1 = back.stations[0].points;
    expect(p1.scoring, StationScoring.fixed);
    expect(p1.lastBonus.enabled, isTrue);
    expect(p1.lastBonus.points, 3);
    expect(p1.firstBonus.enabled, isFalse);
    expect(p1.needsPuttOrder, isTrue);
    expect(back.stations[1].points.isPlain, isTrue);
  });

  test('formats saved before points rules exist score as fixed', () {
    final cfg = FormatConfig.fromJson({
      'stations': [
        {'key': 'S1', 'putts': 3, 'weight': 2},
      ],
    });
    expect(cfg.stations.single.points.isPlain, isTrue);
    expect(cfg.roundPoints([3]), 6);
  });

  test('format-level rules from before per-station rules apply to every '
      'station without its own', () {
    final cfg = FormatConfig.fromJson({
      'points': {'scoring': 'escalating'},
      'stations': [
        {'key': 'S1', 'putts': 3},
        {
          'key': 'S2',
          'putts': 3,
          'points': {'scoring': 'fixed'},
        },
      ],
    });
    expect(cfg.stations[0].points.scoring, StationScoring.escalating);
    expect(cfg.stations[1].points.scoring, StationScoring.fixed);
  });

  test('each station scores by its own rules', () {
    const cfg = FormatConfig(
      id: 'custom',
      name: 'T',
      version: 1,
      stations: [
        StationDef(
          key: 'S1',
          putts: 2,
          points: StationPointsRules(firstBonus: _plus1),
        ),
        StationDef(
          key: 'S2',
          putts: 2,
          weight: 3,
          points: StationPointsRules(scoring: StationScoring.escalating),
        ),
      ],
    );
    // S1: 1 hit, first made: 1 + first 1 = 2.
    // S2: 2 hits escalating at 3 pts: 3 + 6 = 9, no bonus.
    expect(cfg.roundPoints([1, 2], madeMasks: [0x1, 0x3]), 11);
    // S1 all made: 2 + first 1 = 3. S2 all made: 9.
    expect(cfg.maxPoints, 12);
  });

  test('madeCount counts set bits', () {
    expect(madeCount(0), 0);
    expect(madeCount(0x1F), 5);
    expect(madeCount(0x12), 2);
  });
}
