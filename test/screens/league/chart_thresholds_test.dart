import 'package:dgputt/screens/league/views/league/views/your_rounds/components/chart_thresholds.dart';
import 'package:dgputt/screens/league/views/league/views/your_rounds/components/stormputt_progress_chart.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('sets count up to the first with too few putts', () {
    expect(ChartThresholds.setsWithEnough([64, 64, 32, 14, 4, 2]), 4);
    expect(ChartThresholds.setsWithEnough([10, 10]), 2);
    expect(ChartThresholds.setsWithEnough([9, 64]), 0);
    expect(ChartThresholds.setsWithEnough([]), 0);
  });

  test('progress has a point per event, not per round', () {
    Map<String, dynamic> round(String id, String date, int hits, int putts) => {
      'id': id,
      'date': date,
      'round': {'hits': hits, 'putts': putts},
    };
    final points = progressPoints([
      round('b', '2026-11-02', 30, 40),
      round('a', '2026-10-02', 10, 40),
      round('a', '2026-10-02', 20, 40),
      round('c', '2026-12-02', 0, 0),
    ]);
    expect([for (final p in points) p.pct], [37.5, 75]);
    expect(points.length, lessThan(ChartThresholds.progressEvents));
  });
}
