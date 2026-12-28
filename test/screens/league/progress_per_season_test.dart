import 'package:dgputt/screens/league/views/league/views/your_rounds/components/stormputt_progress_chart.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  /// Day numbers on each line, from one season per day.
  List<List<int>> lines(List<String?> seasons) => [
    for (final line in progressPerSeason([
      for (final (int i, String? s) in seasons.indexed)
        ProgressPoint(date: DateTime(2026, 1, i + 1), pct: 50, seasonId: s),
    ]))
      [for (final p in line) p.date.day],
  ];

  test('one line per season', () {
    expect(lines(['a', 'a', 'b', 'b', 'b', 'c']), [
      [1, 2],
      [3, 4, 5],
      [6],
    ]);
  });

  test('events without a season never bridge two seasons', () {
    expect(lines([null, 'a', null, 'a', 'b', '', null]), [
      [1],
      [2, 4],
      [3],
      [5],
      [6, 7],
    ]);
  });

  test('no seasons at all is one line', () {
    expect(lines([null, null, null]), [
      [1, 2, 3],
    ]);
  });
}
