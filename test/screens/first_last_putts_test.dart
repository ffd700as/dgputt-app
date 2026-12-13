import 'package:dgputt/models/format_config.dart';
import 'package:dgputt/screens/league/views/event/views/register_score/components/first_last_putts.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('turning first/last ticks into a made-putt mask', () {
    test('first and last ticked, 3 of 5 made', () {
      final mask = const FirstLastPutts(
        first: true,
        last: true,
      ).toMask(hits: 3, putts: 5);
      expect(mask & 1, 1);
      expect(mask & (1 << 4), 1 << 4);
      expect(madeCount(mask), 3);
    });

    test('neither ticked keeps the first and last putts missed', () {
      final mask = const FirstLastPutts(
        first: false,
        last: false,
      ).toMask(hits: 2, putts: 5);
      expect(mask & 1, 0);
      expect(mask & (1 << 4), 0);
      expect(madeCount(mask), 2);
    });

    test('every putt made fills the mask', () {
      final mask = const FirstLastPutts(
        first: false,
        last: false,
      ).toMask(hits: 5, putts: 5);
      expect(mask, 0x1F);
    });

    test('scores the bonuses the ticks earned', () {
      const rules = StationPointsRules(
        firstBonus: StationBonus(enabled: true),
        lastBonus: StationBonus(enabled: true),
      );
      final mask = const FirstLastPutts(
        first: true,
        last: false,
      ).toMask(hits: 2, putts: 5);
      // 2 makes + first bonus 1 = 3; last putt missed, no last bonus.
      expect(
        rules.stationPoints(hits: 2, putts: 5, weight: 1, madeMask: mask),
        3,
      );
    });
  });

  group('which first/last ticks fit the count', () {
    bool fits(bool first, bool last, int hits, {int putts = 5}) =>
        FirstLastPutts(
          first: first,
          last: last,
        ).fits(askFirst: true, askLast: true, hits: hits, putts: putts);

    test('4 of 5 made: first and last cannot both be missed', () {
      expect(fits(false, false, 4), isFalse);
      expect(fits(true, false, 4), isTrue);
      expect(fits(false, true, 4), isTrue);
      expect(fits(true, true, 4), isTrue);
    });

    test('3 of 5 made: any combination fits', () {
      expect(fits(false, false, 3), isTrue);
      expect(fits(true, true, 3), isTrue);
    });

    test('1 of 5 made: cannot be both first and last', () {
      expect(fits(true, true, 1), isFalse);
      expect(fits(true, false, 1), isTrue);
      expect(fits(false, false, 1), isTrue);
    });

    test('only the first asked: an untick always fits a miss', () {
      final ok = const FirstLastPutts(
        first: false,
        last: false,
      ).fits(askFirst: true, askLast: false, hits: 4, putts: 5);
      expect(ok, isTrue);
    });
  });

  group('warnings for the made first/last toggles', () {
    String? problem(bool first, bool last, int hits, {int putts = 5}) =>
        FirstLastPutts(
          first: first,
          last: last,
        ).problem(askFirst: true, askLast: true, hits: hits, putts: putts);

    test('0 made with a bonus putt marked is refused', () {
      expect(problem(true, false, 0), isNotNull);
      expect(problem(false, false, 0), isNull);
    });

    test('every putt made fits whatever is marked', () {
      expect(problem(false, false, 5), isNull);
      expect(problem(true, false, 5), isNull);
    });

    test('1 made marked as both first and last is refused', () {
      expect(problem(true, true, 1), contains('both'));
    });

    test('4 of 5 with nothing marked is refused', () {
      expect(problem(false, false, 4), contains('only 1 putt was missed'));
    });
  });
}
