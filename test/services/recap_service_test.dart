import 'package:dgputt/models/recap.dart';
import 'package:dgputt/services/data/recap_service.dart';
import 'package:dgputt/utils/recap_format.dart';
import 'package:flutter_test/flutter_test.dart';

/// The meter distance list the app uses: index 0 is 4m, index 6 is 10m (the
/// circle 1 edge), 11m-15m follow.
const List<String> dst = [
  '4m',
  '5m',
  '6m',
  '7m',
  '8m',
  '9m',
  '10m',
  '11m',
  '12m',
  '13m',
  '14m',
  '15m',
];

const service = RecapService();

/// A month node: totals, per-distance arrays, and one day per entry in [days].
Map<String, dynamic> month({
  required int putts,
  required int rounds,
  int days = 10,
  List<int> puttsPerDst = const [],
  List<int> hitsPerDst = const [],
}) {
  return {
    'putts': putts,
    'rounds': rounds,
    'puttsPerDst': puttsPerDst,
    'hitsPerDst': hitsPerDst,
    for (var day = 1; day <= days; day++) '$day': {'putts': 10, 'rounds': 1},
  };
}

/// A per-distance array with the same [value] at every distance.
List<int> flat(int value, {int length = 12}) => List.filled(length, value);

void main() {
  group('volume gate', () {
    test('no recap below 100 putts', () {
      final recap = service.buildFor(
        totalUserData: {
          '2026': {'7': month(putts: 99, rounds: 5)},
        },
        dst: dst,
        date: DateTime(2026, 7),
      );
      expect(recap, isNull);
    });

    test('no recap below 2 rounds', () {
      final recap = service.buildFor(
        totalUserData: {
          '2026': {'7': month(putts: 500, rounds: 1)},
        },
        dst: dst,
        date: DateTime(2026, 7),
      );
      expect(recap, isNull);
    });

    test('recap at the threshold', () {
      final recap = service.buildFor(
        totalUserData: {
          '2026': {'7': month(putts: 100, rounds: 2, days: 6)},
        },
        dst: dst,
        date: DateTime(2026, 7),
      );
      expect(recap, isNotNull);
      expect(recap!.putts, 100);
      expect(recap.activity, 6);
    });

    test('no recap without data', () {
      expect(
        service.buildFor(totalUserData: {}, dst: dst, date: DateTime(2026, 7)),
        isNull,
      );
      expect(
        service.buildFor(
          totalUserData: null,
          dst: dst,
          date: DateTime(2026, 7),
        ),
        isNull,
      );
    });
  });

  group('distance rows', () {
    test('only distances with 20+ putts', () {
      final recap = service.buildFor(
        totalUserData: {
          '2026': {
            '7': month(
              putts: 500,
              rounds: 5,
              puttsPerDst: [19, 20, 0, 40, 0, 0, 0, 0, 0, 0, 0, 0],
              hitsPerDst: [10, 10, 0, 20, 0, 0, 0, 0, 0, 0, 0, 0],
            ),
          },
        },
        dst: dst,
        date: DateTime(2026, 7),
      );
      expect(recap!.rows.map((r) => r.distance), ['5m', '7m']);
    });

    test('leaves out 4m when the 5-10m range fills the table', () {
      final recap = service.buildFor(
        totalUserData: {
          '2026': {
            '7': month(
              putts: 700,
              rounds: 10,
              puttsPerDst: [100, 100, 100, 100, 100, 100, 100, 0, 0, 0, 0, 0],
              hitsPerDst: flat(50),
            ),
          },
        },
        dst: dst,
        date: DateTime(2026, 7),
      );
      expect(recap!.rows.map((r) => r.distance), [
        '5m',
        '6m',
        '7m',
        '8m',
        '9m',
        '10m',
      ]);
    });

    test('still leaves out 4m when the whole range qualifies', () {
      final recap = service.buildFor(
        totalUserData: {
          '2026': {
            '7': month(
              putts: 1200,
              rounds: 20,
              puttsPerDst: flat(100),
              hitsPerDst: flat(50),
            ),
          },
        },
        dst: dst,
        date: DateTime(2026, 7),
      );
      expect(recap!.rows.map((r) => r.distance), [
        '5m',
        '6m',
        '7m',
        '8m',
        '9m',
        '10m',
      ]);
    });

    test('backfills with 4m before reaching into circle 2', () {
      // 7m is missing from the core range, and both 4m and 11m are available.
      final recap = service.buildFor(
        totalUserData: {
          '2026': {
            '7': month(
              putts: 700,
              rounds: 10,
              puttsPerDst: [100, 100, 100, 0, 100, 100, 100, 100, 0, 0, 0, 0],
              hitsPerDst: flat(50),
            ),
          },
        },
        dst: dst,
        date: DateTime(2026, 7),
      );
      expect(recap!.rows.map((r) => r.distance), [
        '4m',
        '5m',
        '6m',
        '8m',
        '9m',
        '10m',
      ]);
    });

    test('reaches into circle 2 once 4m is used up', () {
      // Two gaps in the core range: 4m fills one, 11m the other.
      final recap = service.buildFor(
        totalUserData: {
          '2026': {
            '7': month(
              putts: 700,
              rounds: 10,
              puttsPerDst: [100, 100, 0, 0, 100, 100, 100, 100, 100, 0, 0, 0],
              hitsPerDst: flat(50),
            ),
          },
        },
        dst: dst,
        date: DateTime(2026, 7),
      );
      expect(recap!.rows.map((r) => r.distance), [
        '4m',
        '5m',
        '8m',
        '9m',
        '10m',
        '11m',
      ]);
    });

    test('takes circle 2 in ascending order', () {
      // Only 10m in the core; 4m first, then 11m and 12m before 13m.
      final recap = service.buildFor(
        totalUserData: {
          '2026': {
            '7': month(
              putts: 700,
              rounds: 10,
              puttsPerDst: [100, 0, 0, 0, 0, 0, 100, 100, 100, 100, 100, 100],
              hitsPerDst: flat(50),
            ),
          },
        },
        dst: dst,
        date: DateTime(2026, 7),
      );
      expect(recap!.rows.map((r) => r.distance), [
        '4m',
        '10m',
        '11m',
        '12m',
        '13m',
        '14m',
      ]);
    });

    test('falls through to circle 2 when circle 1 has no data', () {
      final recap = service.buildFor(
        totalUserData: {
          '2026': {
            '7': month(
              putts: 300,
              rounds: 5,
              puttsPerDst: [0, 0, 0, 0, 0, 0, 0, 100, 100, 100, 0, 0],
              hitsPerDst: [0, 0, 0, 0, 0, 0, 0, 40, 30, 20, 0, 0],
            ),
          },
        },
        dst: dst,
        date: DateTime(2026, 7),
      );
      expect(recap!.rows.map((r) => r.distance), ['11m', '12m', '13m']);
      expect(recap.rows.first.hitPct, 40);
    });

    test('rows follow the unit setting', () {
      final recap = service.buildFor(
        totalUserData: {
          '2026': {
            '7': month(
              putts: 300,
              rounds: 5,
              puttsPerDst: [0, 100, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0],
              hitsPerDst: [0, 60, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0],
            ),
          },
        },
        dst: const [
          '13ft',
          '16ft',
          '20ft',
          '23ft',
          '26ft',
          '30ft',
          '33ft',
          '36ft',
          '40ft',
          '43ft',
          '46ft',
          '50ft',
        ],
        date: DateTime(2026, 7),
      );
      expect(recap!.rows.single.distance, '16ft');
    });
  });

  group('headline comparison', () {
    Map<String, dynamic> data({
      required int julyPutts,
      required int julyDays,
      int? junePutts,
      int? juneDays,
    }) {
      return {
        '2026': {
          '7': month(putts: julyPutts, rounds: 5, days: julyDays),
          if (junePutts != null)
            '6': month(putts: junePutts, rounds: 5, days: juneDays ?? 1),
        },
      };
    }

    test('reports gains on the previous month', () {
      final recap = service.buildFor(
        totalUserData: data(
          julyPutts: 500,
          julyDays: 12,
          junePutts: 400,
          juneDays: 9,
        ),
        dst: dst,
        date: DateTime(2026, 7),
      );
      expect(recap!.puttsDelta, 100);
      expect(recap.activityDelta, 3);
    });

    test('stays silent when the month is down', () {
      final recap = service.buildFor(
        totalUserData: data(
          julyPutts: 300,
          julyDays: 8,
          junePutts: 400,
          juneDays: 9,
        ),
        dst: dst,
        date: DateTime(2026, 7),
      );
      expect(recap!.puttsDelta, isNull);
      expect(recap.activityDelta, isNull);
    });

    test('stays silent against a month with no putting', () {
      final recap = service.buildFor(
        totalUserData: data(julyPutts: 500, julyDays: 12),
        dst: dst,
        date: DateTime(2026, 7),
      );
      expect(recap!.puttsDelta, isNull);
      expect(recap.activityDelta, isNull);
    });

    test('rolls the year boundary for January', () {
      final recap = service.buildFor(
        totalUserData: {
          '2026': {'1': month(putts: 500, rounds: 5, days: 12)},
          '2025': {'12': month(putts: 400, rounds: 5, days: 9)},
        },
        dst: dst,
        date: DateTime(2026, 1),
      );
      expect(recap!.puttsDelta, 100);
      expect(recap.activityDelta, 3);
    });
  });

  group('rolling three-month comparison', () {
    /// July plus the three months before it, each with the given per-distance
    /// putts and hits at index 3 (7m).
    Map<String, dynamic> data({
      required int julyPutts,
      required int julyHits,
      required int baselinePutts,
      required int baselineHits,
      int baselineMonths = 3,
    }) {
      List<int> at(int value) => [0, 0, 0, value, 0, 0, 0, 0, 0, 0, 0, 0];
      return {
        '2026': {
          '7': month(
            putts: 500,
            rounds: 5,
            puttsPerDst: at(julyPutts),
            hitsPerDst: at(julyHits),
          ),
          for (var back = 1; back <= baselineMonths; back++)
            '${7 - back}': month(
              putts: 500,
              rounds: 5,
              puttsPerDst: at(baselinePutts),
              hitsPerDst: at(baselineHits),
            ),
        },
      };
    }

    test('reports a hit-rate gain over 4 percentage points', () {
      // Baseline 50%, month 55% - five points up.
      final recap = service.buildFor(
        totalUserData: data(
          julyPutts: 100,
          julyHits: 55,
          baselinePutts: 100,
          baselineHits: 50,
        ),
        dst: dst,
        date: DateTime(2026, 7),
      );
      expect(recap!.rows.single.hitPctDelta, closeTo(5, 0.001));
    });

    test('stays silent at the threshold', () {
      // Baseline 50%, month 54% - four points is not more than four.
      final recap = service.buildFor(
        totalUserData: data(
          julyPutts: 100,
          julyHits: 54,
          baselinePutts: 100,
          baselineHits: 50,
        ),
        dst: dst,
        date: DateTime(2026, 7),
      );
      expect(recap!.rows.single.hitPctDelta, isNull);
    });

    test('reports a drop', () {
      final recap = service.buildFor(
        totalUserData: data(
          julyPutts: 100,
          julyHits: 30,
          baselinePutts: 100,
          baselineHits: 50,
        ),
        dst: dst,
        date: DateTime(2026, 7),
      );
      expect(recap!.rows.single.hitPctDelta, closeTo(-20, 0.001));
      expect(recap.comparisonLabel, 'VS 3 MO.');
    });

    test('holds a long distance to the same points bar as a short one', () {
      // 30% -> 35% is only a 17% relative gain, but it is five points and
      // counts the same as five points off a high base would.
      final recap = service.buildFor(
        totalUserData: data(
          julyPutts: 100,
          julyHits: 35,
          baselinePutts: 100,
          baselineHits: 30,
        ),
        dst: dst,
        date: DateTime(2026, 7),
      );
      expect(recap!.rows.single.hitPctDelta, closeTo(5, 0.001));
    });

    test('averages the window as a whole, not month by month', () {
      // 50% across three months of differing volume is still the baseline.
      final recap = service.buildFor(
        totalUserData: data(
          julyPutts: 100,
          julyHits: 56,
          baselinePutts: 100,
          baselineHits: 50,
        ),
        dst: dst,
        date: DateTime(2026, 7),
      );
      expect(recap!.rows.single.hitPctDelta, closeTo(6, 0.001));
    });

    test('never reports a putt-count comparison', () {
      final recap = service.buildFor(
        totalUserData: data(
          julyPutts: 400,
          julyHits: 220,
          baselinePutts: 100,
          baselineHits: 50,
        ),
        dst: dst,
        date: DateTime(2026, 7),
      );
      expect(recap!.rows.single.putts, 400);
      expect(recap.rows.single.hitPctDelta, closeTo(5, 0.001));
    });

    test('stays silent without a baseline', () {
      final recap = service.buildFor(
        totalUserData: data(
          julyPutts: 100,
          julyHits: 90,
          baselinePutts: 0,
          baselineHits: 0,
          baselineMonths: 0,
        ),
        dst: dst,
        date: DateTime(2026, 7),
      );
      expect(recap!.rows.single.hitPctDelta, isNull);
    });

    test('stays silent when the baseline is too thin to trust', () {
      // 19 baseline putts is under the per-distance minimum.
      final recap = service.buildFor(
        totalUserData: data(
          julyPutts: 100,
          julyHits: 90,
          baselinePutts: 19,
          baselineHits: 5,
          baselineMonths: 1,
        ),
        dst: dst,
        date: DateTime(2026, 7),
      );
      expect(recap!.rows.single.hitPctDelta, isNull);
    });
  });

  test('putting days count only days with putts', () {
    final recap = service.buildFor(
      totalUserData: {
        '2026': {
          '7': {
            'putts': 300,
            'rounds': 5,
            'puttsPerDst': flat(0),
            'hitsPerDst': flat(0),
            '1': {'putts': 100},
            '2': {'putts': 0},
            '3': {'putts': 200},
          },
        },
      },
      dst: dst,
      date: DateTime(2026, 7),
    );
    expect(recap!.activity, 2);
  });

  test('end of month is the last day', () {
    final recap = service.buildFor(
      totalUserData: {
        '2026': {'7': month(putts: 300, rounds: 5)},
      },
      dst: dst,
      date: DateTime(2026, 7, 15),
    );
    expect(recap!.endDate, DateTime(2026, 7, 31));
    expect(recap.key, '2026-7');
  });

  group('year', () {
    /// A year node with [putts] in total and one month per entry in [months],
    /// each with that many putting days.
    Map<String, dynamic> year({
      required int putts,
      Map<int, int> months = const {1: 10},
      List<int> puttsPerDst = const [],
      List<int> hitsPerDst = const [],
    }) => {
      'putts': putts,
      'rounds': 20,
      'puttsPerDst': puttsPerDst,
      'hitsPerDst': hitsPerDst,
      for (final MapEntry(:key, :value) in months.entries)
        '$key': month(putts: 10 * value, rounds: value, days: value),
    };

    Recap? build(Map<String, dynamic> data) => service.buildFor(
      totalUserData: data,
      dst: dst,
      date: DateTime(2026, 5, 4),
      period: RecapPeriod.year,
    );

    test('needs more than 500 putts', () {
      expect(build({'2026': year(putts: 500)}), isNull);
      expect(build({'2026': year(putts: 501)})?.putts, 501);
    });

    test('counts putting days across its months', () {
      final recap = build({
        '2025': year(putts: 600, months: {3: 12}),
        '2026': year(putts: 900, months: {1: 10, 7: 5, 12: 3}),
      })!;
      expect(recap.activity, 18);
      expect(recap.activityDelta, 6);
      expect(recap.puttsDelta, 300);
    });

    test('measures hit rates against the year before', () {
      List<int> at7m(int value) => [0, 0, 0, value];
      final recap = build({
        '2025': year(putts: 600, puttsPerDst: at7m(200), hitsPerDst: at7m(100)),
        '2026': year(putts: 900, puttsPerDst: at7m(100), hitsPerDst: at7m(60)),
      })!;
      expect(recap.rows.single.hitPctDelta, closeTo(10, 0.001));
      expect(recap.comparisonLabel, 'VS 2025');
    });

    test('spans the calendar year', () {
      final recap = build({'2026': year(putts: 900)})!;
      expect(recap.start, DateTime(2026));
      expect(recap.endDate, DateTime(2026, 12, 31));
      expect(recap.previousStart, DateTime(2025));
      expect(recap.key, '2026');
    });
  });

  group('day', () {
    final day = DateTime(2026, 12, 23);

    List<int> at7m(int value) => [0, 0, 0, value];

    Map<String, dynamic> round({
      required int putts,
      String dateTime = '2026-12-23T18:30:00.000',
      int hits = 0,
      bool isDeleted = false,
    }) => {
      'putts': putts,
      'dateTime': dateTime,
      'puttsPerDst': at7m(putts),
      'hitsPerDst': at7m(hits),
      if (isDeleted) 'isDeleted': true,
    };

    Recap? build(
      List<Map<String, dynamic>> rounds, {
      Map<String, dynamic>? totalUserData,
    }) => service.buildForDay(
      rounds: {for (final (i, r) in rounds.indexed) 'round$i': r},
      totalUserData: totalUserData,
      dst: dst,
      date: day.add(const Duration(hours: 20)),
    );

    test('needs more than 200 putts', () {
      expect(build([round(putts: 100), round(putts: 100)]), isNull);
      final recap = build([round(putts: 100), round(putts: 101)])!;
      expect(recap.putts, 201);
      expect(recap.activity, 2);
      expect(recap.start, day);
      expect(recap.endDate, day);
      expect(recap.key, '2026-12-23');
    });

    test('counts only that day, and no deleted rounds', () {
      final recap = build([
        round(putts: 250),
        round(putts: 50, dateTime: '2026-12-22T23:59:59.999'),
        round(putts: 50, isDeleted: true),
      ])!;
      expect(recap.putts, 250);
      expect(recap.activity, 1);
    });

    test('no rounds, no recap', () {
      expect(
        service.buildForDay(
          rounds: null,
          totalUserData: null,
          dst: dst,
          date: day,
        ),
        isNull,
      );
    });

    test('sums hits per distance, also from sparse stored arrays', () {
      final recap = build([
        round(putts: 150, hits: 90),
        {
          'putts': 100,
          'dateTime': '2026-12-23T19:00:00.000',
          'puttsPerDst': {'3': 100},
          'hitsPerDst': {'3': 60},
        },
      ])!;
      expect(recap.rows.single.distance, '7m');
      expect(recap.rows.single.putts, 250);
      expect(recap.rows.single.hitPct, 60);
    });

    test('measures hit rates against the three months before', () {
      final recap = build(
        [round(putts: 250, hits: 150)],
        totalUserData: {
          '2026': {
            // Too far back, and the month still going: neither counts.
            '8': {'puttsPerDst': at7m(900), 'hitsPerDst': at7m(900)},
            '9': {'puttsPerDst': at7m(100), 'hitsPerDst': at7m(40)},
            '11': {'puttsPerDst': at7m(100), 'hitsPerDst': at7m(60)},
            '12': {'puttsPerDst': at7m(900), 'hitsPerDst': at7m(900)},
          },
        },
      )!;
      expect(recap.rows.single.hitPctDelta, closeTo(10, 0.001));
      expect(recap.comparison, RecapComparison.previousMonths);
      expect(recap.comparisonLabel, 'VS 3 MO.');
    });

    test('falls back to earlier this month', () {
      final recap = build(
        [round(putts: 250, hits: 125)],
        totalUserData: {
          '2026': {
            '12': {
              '9': {'puttsPerDst': at7m(100), 'hitsPerDst': at7m(60)},
              '23': {'puttsPerDst': at7m(250), 'hitsPerDst': at7m(125)},
            },
          },
        },
      )!;
      expect(recap.rows.single.hitPctDelta, closeTo(-10, 0.001));
      expect(recap.comparison, RecapComparison.thisMonth);
      expect(recap.comparisonLabel, 'VS DEC');
    });

    test('names no comparison without earlier putts', () {
      expect(build([round(putts: 250)])!.comparisonLabel, isNull);
    });

    test('reports a drop, but not one at the threshold', () {
      double? delta(int hits) => build(
        [round(putts: 250, hits: hits)],
        totalUserData: {
          '2026': {
            '11': {'puttsPerDst': at7m(100), 'hitsPerDst': at7m(60)},
          },
        },
      )!.rows.single.hitPctDelta;
      expect(delta(125), closeTo(-10, 0.001));
      expect(delta(140), isNull);
    });

    test('makes no comparison with the day before', () {
      final recap = build(
        [round(putts: 250), round(putts: 10)],
        totalUserData: {
          '2026': {
            '12': {
              '22': {'putts': 210, 'rounds': 1},
            },
          },
        },
      )!;
      expect(recap.puttsDelta, isNull);
      expect(recap.activityDelta, isNull);
    });

    test('lists a thin distance without calling it improved', () {
      final recap = build(
        [
          {
            'putts': 210,
            'dateTime': '2026-12-23T19:00:00.000',
            'puttsPerDst': [9, 10, 0, 191],
            'hitsPerDst': [9, 10, 0, 100],
          },
        ],
        totalUserData: {
          '2026': {
            '11': month(
              putts: 500,
              rounds: 5,
              puttsPerDst: flat(100),
              hitsPerDst: flat(10),
            ),
          },
        },
      )!;
      expect(recap.rows.map((r) => r.distance), ['5m', '7m']);
      expect(recap.rows.first.hitPctDelta, isNull);
      expect(recap.rows.last.hitPctDelta, isNotNull);
    });
  });
}
