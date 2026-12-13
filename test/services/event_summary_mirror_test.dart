import 'package:dgputt/services/league/event_summary_mirror.dart';
import 'package:flutter_test/flutter_test.dart';

/// Every event is stored twice: the full event, and a small summary that lists
/// are drawn from. These two functions decide what gets mirrored and where.
///
/// Both failures are silent. Sending a summary to the wrong path leaves one row
/// permanently stale and invents another. Mirroring the wrong fields either
/// misses a change, so a finished event still reads as upcoming, or writes
/// rosters into a node whose whole purpose is not to carry them.
void main() {
  group('summaryPathFor', () {
    test('a single event summarises beside the single events', () {
      expect(
        EventSummaryMirror.summaryPathFor('_single_events/evt1'),
        '_singleEventsData/evt1',
      );
    });

    test('a league event summarises under its league', () {
      expect(
        EventSummaryMirror.summaryPathFor('_leagues/lg1/events/evt1'),
        '_leagueEventsData/lg1/evt1',
      );
    });

    test('a leading slash makes no difference', () {
      expect(
        EventSummaryMirror.summaryPathFor('/_leagues/lg1/events/evt1'),
        '_leagueEventsData/lg1/evt1',
      );
      expect(
        EventSummaryMirror.summaryPathFor('/_single_events/evt1'),
        '_singleEventsData/evt1',
      );
    });

    test('something inside an event is not an event', () {
      // Mirroring from here would write a roster's summary over the event's.
      expect(
        EventSummaryMirror.summaryPathFor('_leagues/lg1/events/evt1/_players'),
        isNull,
      );
      expect(
        EventSummaryMirror.summaryPathFor('_single_events/evt1/matches'),
        isNull,
      );
    });

    test('a league or the events collection is not an event', () {
      expect(EventSummaryMirror.summaryPathFor('_leagues/lg1'), isNull);
      expect(EventSummaryMirror.summaryPathFor('_leagues/lg1/events'), isNull);
      expect(EventSummaryMirror.summaryPathFor('_single_events'), isNull);
    });

    test('an unrelated path is refused rather than guessed at', () {
      expect(EventSummaryMirror.summaryPathFor('_users/uid1'), isNull);
      expect(EventSummaryMirror.summaryPathFor(''), isNull);
      expect(EventSummaryMirror.summaryPathFor('/'), isNull);
    });
  });

  group('summaryPartOf', () {
    test('keeps the fields a row is drawn from', () {
      final Map<String, Object?> part = EventSummaryMirror.summaryPartOf({
        'title': 'StormPutt #4',
        'date': '2026-10-01T18:00:00.000',
        'limit': 32,
      });
      expect(part, {
        'title': 'StormPutt #4',
        'date': '2026-10-01T18:00:00.000',
        'limit': 32,
      });
    });

    test('keeps the fields that decide which section an event is in', () {
      final Map<String, Object?> part = EventSummaryMirror.summaryPartOf({
        'finished': true,
        'currentRound': 3,
        'seasonId': 'season-2026',
      });
      expect(part.keys, containsAll(['finished', 'currentRound', 'seasonId']));
    });

    test('drops everything a summary does not carry', () {
      final Map<String, Object?> part = EventSummaryMirror.summaryPartOf({
        'title': 'Kept',
        '_players': {'a': {}, 'b': {}},
        'matches': {'0': {}},
        'bracket': {},
        '_messages': {'x': {}},
        'pairingMode': 'swiss',
        'rr': {'epochSize': 4},
      });
      expect(part, {'title': 'Kept'});
    });

    test('a write that touches nothing a summary holds mirrors nothing', () {
      // Most writes are like this: scores, groups, check-ins.
      expect(
        EventSummaryMirror.summaryPartOf({
          'matches': {'0': {}},
          'currentPlayerRound': 2,
        }),
        isEmpty,
      );
      expect(EventSummaryMirror.summaryPartOf({}), isEmpty);
    });

    test('a null is mirrored, because clearing a field is a change', () {
      expect(EventSummaryMirror.summaryPartOf({'locationData': null}), {
        'locationData': null,
      });
    });
  });

  group('what a new event is written as', () {
    test('a new summary carries the three sectioning defaults', () {
      final Map<String, Object?> summary = EventSummaryMirror.newSummaryFor({
        'title': 'Round 1',
        'date': '2026-10-01T18:00:00.000',
        '_players': <String, Object?>{},
      });

      expect(summary['title'], 'Round 1');
      expect(summary['currentRound'], 0);
      expect(summary['finished'], false);
      expect(summary.containsKey('seasonId'), isTrue);
      expect(summary.containsKey('_players'), isFalse);
    });

    test('an explicit sectioning field is not overwritten by its default', () {
      final Map<String, Object?> summary = EventSummaryMirror.newSummaryFor({
        'currentRound': 3,
        'finished': true,
        'seasonId': 'season-2',
      });

      expect(summary['currentRound'], 3);
      expect(summary['finished'], true);
      expect(summary['seasonId'], 'season-2');
    });

    test('event and summary go in one update, keyed root-relative', () {
      // Both halves or neither. A league event whose summary never landed is
      // invisible: the page lists events from summaries alone, so it cannot
      // be opened, edited or deleted from anywhere in the app.
      final Map<String, Object?>? update =
          EventSummaryMirror.creationUpdateForPath(
            '_leagues/lg1/events/evt1',
            <String, Object?>{
              'title': 'Round 1',
              '_players': <String, Object?>{},
            },
          );

      expect(update, isNotNull);
      expect(update!.keys.toSet(), <String>{
        '_leagues/lg1/events/evt1',
        '_leagueEventsData/lg1/evt1',
      });
      // The event keeps everything; only the summary is trimmed.
      expect(
        (update['_leagues/lg1/events/evt1'] as Map).containsKey('_players'),
        isTrue,
      );
      expect((update['_leagueEventsData/lg1/evt1'] as Map)['title'], 'Round 1');
    });

    test('a leading slash does not become an empty root key', () {
      final Map<String, Object?>? update =
          EventSummaryMirror.creationUpdateForPath(
            '/_single_events/evt1',
            <String, Object?>{'title': 'Open night'},
          );

      expect(update!.keys.toSet(), <String>{
        '_single_events/evt1',
        '_singleEventsData/evt1',
      });
    });

    test('a path with no summary gives null, so the caller writes alone', () {
      expect(
        EventSummaryMirror.creationUpdateForPath('_users/uid1', const {}),
        isNull,
      );
    });
  });
}
