import 'package:dgputt/components/flex_end_date_field.dart';
import 'package:dgputt/models/league_models.dart';
import 'package:dgputt/models/single_event_models.dart';
import 'package:dgputt/utils/flex_window_format.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final DateTime start = DateTime(2026, 12, 1, 18);
  final DateTime end = DateTime(2026, 12, 8, 23, 59);

  LeagueEvent flex({String? endDate, String type = 'flex'}) =>
      LeagueEvent(type: type, date: start.toIso8601String(), endDate: endDate);

  group('LeagueEvent end time', () {
    test('a Flex event with no end never ends', () {
      expect(flex().hasEndedAt(DateTime(2100)), isFalse);
    });

    test('ends at its end time, not before', () {
      final LeagueEvent e = flex(endDate: end.toIso8601String());
      expect(e.hasEndedAt(end.subtract(const Duration(minutes: 1))), isFalse);
      expect(e.hasEndedAt(end), isTrue);
    });

    test('only Flex events use an end time', () {
      final LeagueEvent e = flex(
        endDate: end.toIso8601String(),
        type: 'classic',
      );
      expect(e.endDateTime, isNull);
      expect(e.hasEndedAt(DateTime(2100)), isFalse);
    });

    test('survives the round trip through JSON and the single-event card', () {
      final LeagueEvent e = LeagueEvent.fromJson(
        flex(endDate: end.toIso8601String()).toJson(),
      );
      expect(e.endDateTime, end);
      final SingleEventInstance card = e.toSingleEventInstance();
      expect(card.parsedEndDate, end);
      expect(card.toLeagueEvent().endDateTime, end);
    });
  });

  group('listDate', () {
    final DateTime before = start.subtract(const Duration(days: 1));
    final DateTime during = start.add(const Duration(days: 2));
    final DateTime after = end.add(const Duration(days: 30));

    test('a Flex event is listed by its start until it starts', () {
      final LeagueEvent e = flex(endDate: end.toIso8601String());
      expect(e.listDate(before), start);
      expect(e.listsByEnd(before), isFalse);
    });

    test('and by its end from the start on, finished or not', () {
      final LeagueEvent e = flex(endDate: end.toIso8601String());
      expect(e.listDate(during), end);
      expect(e.listDate(after), end);
      e.finished = true;
      expect(e.listDate(after), end);
      expect(e.listsByEnd(after), isTrue);
    });

    test('a finished event is listed by its end even before its start', () {
      final LeagueEvent e = flex(endDate: end.toIso8601String())
        ..finished = true;
      expect(e.listDate(before), end);
    });

    test('events without an end, and non-Flex events, use the start', () {
      expect(flex().listDate(after), start);
      expect(
        flex(endDate: end.toIso8601String(), type: 'classic').listDate(after),
        start,
      );
    });

    test('the single-event card agrees with the league event', () {
      final LeagueEvent e = flex(endDate: end.toIso8601String());
      final SingleEventInstance card = e.toSingleEventInstance();
      for (final DateTime now in <DateTime>[before, during, after]) {
        expect(card.listDate(now), e.listDate(now));
      }
    });

    test('a Flex event that ended today sorts above one started earlier', () {
      final LeagueEvent longFlex = LeagueEvent(
        type: 'flex',
        date: DateTime(2025, 12, 1).toIso8601String(),
        endDate: DateTime(2026, 12, 7, 12).toIso8601String(),
        finished: true,
      );
      final LeagueEvent lastWeek = LeagueEvent(
        type: 'classic',
        date: DateTime(2026, 11, 30).toIso8601String(),
        finished: true,
      );
      final DateTime now = DateTime(2026, 12, 7, 18);
      final List<LeagueEvent> newestFirst = <LeagueEvent>[lastWeek, longFlex]
        ..sort((a, b) => b.listDate(now)!.compareTo(a.listDate(now)!));
      expect(newestFirst.first, same(longFlex));
    });
  });

  group('FlexEndDateField.errorFor', () {
    test('accepts no end and an end after the start', () {
      expect(FlexEndDateField.errorFor(start, null), isNull);
      expect(FlexEndDateField.errorFor(start, end), isNull);
    });

    test('rejects an end at or before the start', () {
      expect(FlexEndDateField.errorFor(start, start), isNotNull);
      expect(
        FlexEndDateField.errorFor(
          start,
          start.subtract(const Duration(hours: 1)),
        ),
        isNotNull,
      );
    });
  });

  group('FlexWindowFormat.endsIn', () {
    test('counts down in days, hours and minutes', () {
      expect(
        FlexWindowFormat.endsIn(
          end,
          end.subtract(const Duration(days: 2, hours: 4)),
        ),
        'Ends in 2d 4h',
      );
      expect(
        FlexWindowFormat.endsIn(
          end,
          end.subtract(const Duration(hours: 3, minutes: 5)),
        ),
        'Ends in 3h 5m',
      );
      expect(
        FlexWindowFormat.endsIn(end, end.subtract(const Duration(seconds: 20))),
        'Ends in 1m',
      );
      expect(FlexWindowFormat.endsIn(end, end), 'Ended');
    });
  });
}
