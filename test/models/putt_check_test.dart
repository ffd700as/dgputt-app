import 'package:dgputt/models/putt_check.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/fake_putt_check.dart';

void main() {
  final session = PuttCheckSession(
    distanceIndex: 3,
    date: DateTime.fromMillisecondsSinceEpoch(1700000000000),
    putts: [
      PuttCheckPutt(made: true, data: putt(1, speed: 18, spin: -300)),
      PuttCheckPutt(made: true, data: putt(2, speed: 20, spin: 340)),
      PuttCheckPutt(made: false, data: putt(3, speed: 9, spin: null)),
      const PuttCheckPutt(made: false),
    ],
  );

  test('averages makes and misses over the putts that were measured', () {
    final makes = session.averageOf(
      PuttMetric.speed,
      made: true,
      metricUnits: false,
    );
    expect((makes.average, makes.count), (19, 2));

    final misses = session.averageOf(
      PuttMetric.speed,
      made: false,
      metricUnits: true,
    );
    expect(misses.average, closeTo(14.48, 0.01));
    expect(misses.count, 1);
  });

  test('spin ignores which way the disc turns, and can be missing', () {
    final makes = session.averageOf(
      PuttMetric.spin,
      made: true,
      metricUnits: false,
    );
    expect(makes.average, 320);

    final misses = session.averageOf(
      PuttMetric.spin,
      made: false,
      metricUnits: false,
    );
    expect(misses.average, isNull);
    expect(PuttMetric.spin.format(misses.average, metric: true), '–');
  });

  test('survives being saved and read back', () {
    final read = PuttCheckSession.fromJson(session.toJson());
    expect(read.toJson(), session.toJson());
  });
}
