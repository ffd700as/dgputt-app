import 'package:dgputt/models/date_model.dart';
import 'package:dgputt/services/data/totals_chart_helper.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('a day is compared with the three months before its own', () {
    Map<String, dynamic> node(int putts, int hits) => {
      'puttsPerDst': [putts],
      'hitsPerDst': [hits],
    };
    final data = <String, dynamic>{
      '2026': {
        '9': node(900, 900), // Four months back.
        '10': node(100, 40),
        '12': node(100, 60),
      },
      '2027': {
        '1': {...node(900, 900), '5': node(50, 40)},
      },
    };
    final day = DateModel(year: 2027, month: 1, day: 5);

    final own = generateHitPuttChartData(data, 'day', day, ['4m']).single;
    expect(own.putts, 50);
    expect(own.hitPercentage, 80);

    final compare = generateHitPuttChartData(data, 'day', day, [
      '4m',
    ], previous: true).single;
    expect(compare.putts, 200);
    expect(compare.hitPercentage, 50);
  });

  test('a day without preceding months is compared with earlier days', () {
    Map<String, dynamic> node(int putts, int hits) => {
      'puttsPerDst': [putts],
      'hitsPerDst': [hits],
    };
    final data = <String, dynamic>{
      '2026': {
        // Beyond the three months, and a month without putts: neither counts.
        '8': node(900, 900),
        '11': node(0, 0),
        '12': {
          ...node(900, 900),
          '3': node(60, 20),
          '9': node(40, 30),
          '23': node(500, 500),
          '24': node(300, 300),
        },
      },
    };
    final compare = generateHitPuttChartData(
      data,
      'day',
      DateModel(year: 2026, month: 12, day: 23),
      ['4m'],
      previous: true,
    ).single;
    expect(compare.putts, 100);
    expect(compare.hitPercentage, 50);
    expect(dayBaseline(data, DateTime(2026, 12, 23)).isThisMonth, isTrue);
    // Nothing before the first day putted.
    expect(dayBaseline(data, DateTime(2026, 12, 3)).isThisMonth, isFalse);
    // With putts in the three months, those are used.
    expect(dayBaseline(data, DateTime(2026, 9, 5)).isThisMonth, isFalse);
  });

  test('a day with no earlier putts has nothing to compare with', () {
    final compare = generateHitPuttChartData(
      {
        '2026': {
          '12': {
            'puttsPerDst': [100],
            'hitsPerDst': [50],
          },
        },
      },
      'day',
      DateModel(year: 2026, month: 12, day: 23),
      ['4m'],
      previous: true,
    );
    expect(compare, isEmpty);
  });
}
