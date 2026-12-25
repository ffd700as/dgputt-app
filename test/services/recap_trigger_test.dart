import 'package:dgputt/models/recap.dart';
import 'package:dgputt/services/data/recap_trigger.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('finished periods', () {
    test('last year leads through all of January', () {
      for (final day in [1, 31]) {
        expect(RecapTrigger.finishedPeriods(DateTime(2027, 1, day)), [
          RecapPeriod.year,
          RecapPeriod.month,
        ]);
      }
    });

    test('only last month the rest of the year', () {
      for (final date in [DateTime(2027, 2), DateTime(2027, 12, 31)]) {
        expect(RecapTrigger.finishedPeriods(date), [RecapPeriod.month]);
      }
    });
  });

  test('the month keeps the key older app versions stored', () {
    expect(
      RecapTrigger.prefsKeyForUser(RecapPeriod.month, 'uid'),
      'monthlyRecapShownFor:uid',
    );
    expect(RecapPeriod.month.keyFor(DateTime(2026, 7)), '2026-7');
  });
}
