import 'package:dgputt/models/format_config.dart';
import 'package:dgputt/utils/next_station.dart';
import 'package:flutter_test/flutter_test.dart';

StationDef _at(int distance, {int putts = 5, int weight = 1}) =>
    StationDef(key: 'S', distanceIndex: distance, putts: putts, weight: weight);

int? _distance(List<int> distances) =>
    nextStation([for (final d in distances) _at(d)]).distanceIndex;

void main() {
  test('the second station is a copy of the first', () {
    const first = StationDef(
      key: 'S1',
      distanceIndex: 2,
      maxDistanceIndex: 6,
      putts: 3,
      weight: 4,
      tags: ['Elevated'],
      points: StationPointsRules(scoring: StationScoring.escalating),
    );
    expect(nextStation([first]).toJson(), first.toJson());
  });

  test('distances follow simple patterns', () {
    const patterns = {
      // Even steps, also down, by two and standing still.
      [1, 2]: 3,
      [8, 7, 6]: 5,
      [1, 3, 5]: 7,
      [4, 4, 4]: 4,
      // Repeats.
      [1, 6, 1]: 6,
      [1, 2, 3, 1]: 2,
      // Two at a time.
      [1, 1, 2]: 2,
      [1, 1, 2, 2]: 3,
      // Two steps out, one back.
      [1, 4, 2, 5]: 3,
      // Out and back, and out again.
      [1, 2, 3, 2]: 1,
      [1, 2, 3, 2, 1]: 2,
      // A new run after something else.
      [9, 1, 2, 3]: 4,
      // No clear pattern: the last one again.
      [1, 6, 7]: 7,
      [3, 9, 1, 6]: 6,
    };
    patterns.forEach((stations, next) {
      expect(_distance(stations), next, reason: '$stations');
    });
  });

  test('stays inside what can be chosen', () {
    expect(_distance([9, 10, 11]), 11);
    expect(_distance([2, 1, 0]), 0);
    expect(nextStation([_at(1, putts: 9), _at(1, putts: 10)]).putts, 10);
    expect(nextStation([_at(1, putts: 5), _at(1, putts: 1)]).putts, 1);
  });

  test('every setting has its own pattern', () {
    final next = nextStation([
      _at(1, putts: 5),
      _at(2, putts: 3, weight: 2),
      _at(3, putts: 5, weight: 3),
    ]);
    expect((next.distanceIndex, next.putts, next.weight), (4, 3, 4));
  });

  test('random and chosen distances take part', () {
    StationDef random(int min, int max) =>
        _at(min).copyWith(maxDistanceIndex: max);
    final chosen = _at(0).copyWith(choosesDistance: true);

    final range = nextStation([random(1, 3), random(2, 4)]);
    expect((range.distanceIndex, range.maxDistanceIndex), (3, 5));

    expect(nextStation([chosen, chosen]).choosesDistance, isTrue);

    // Every other station random, the ones between a step further out.
    final fixed = nextStation([_at(1), random(4, 8), _at(2), random(4, 8)]);
    expect((fixed.distanceIndex, fixed.isRandom), (3, false));
    final again = nextStation([_at(1), random(4, 8), _at(2)]);
    expect((again.distanceIndex, again.maxDistanceIndex), (4, 8));
  });

  test('points and bonuses alternate too', () {
    const escalating = StationPointsRules(scoring: StationScoring.escalating);
    final next = nextStation([
      _at(1),
      _at(2).copyWith(points: escalating),
      _at(3),
    ]);
    expect(next.points.scoring, StationScoring.escalating);
    expect(next.distanceIndex, 4);
  });
}
