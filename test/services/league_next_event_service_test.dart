import 'package:dgputt/services/league/league_next_event_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final DateTime now = DateTime(2026, 9, 6, 12);

  Map<String, dynamic> storedEvent(String id, DateTime date) => {
    'id': id,
    'date': date.toIso8601String(),
  };

  bool shouldReplace({
    Map<String, dynamic>? stored,
    String candidateId = 'new',
    required DateTime candidateDate,
  }) => LeagueNextEventService.shouldReplaceNextEvent(
    stored: stored,
    candidateId: candidateId,
    candidateDate: candidateDate,
    now: now,
  );

  group('isUpcoming', () {
    test('counts an event earlier the same day as upcoming', () {
      expect(
        LeagueNextEventService.isUpcoming(DateTime(2026, 9, 6, 9), now),
        isTrue,
      );
    });

    test('drops an event from an earlier day', () {
      expect(
        LeagueNextEventService.isUpcoming(DateTime(2026, 9, 5, 23, 59), now),
        isFalse,
      );
    });

    test('keeps an event on a later day', () {
      expect(
        LeagueNextEventService.isUpcoming(DateTime(2026, 9, 7), now),
        isTrue,
      );
    });
  });

  group('needsRecompute', () {
    // The cache is only written forward, as events are created and edited.
    // Nothing runs when a day rolls over, so a league whose event was
    // yesterday kept pointing at yesterday: Upcoming filtered it out and the
    // round next week never appeared. This is what notices on the next load.
    bool needs({DateTime? cachedDate, DateTime? checkedAt}) =>
        LeagueNextEventService.needsRecompute(
          cachedDate: cachedDate,
          checkedAt: checkedAt,
          now: now,
        );

    test('a cached event whose day has passed is recomputed', () {
      expect(needs(cachedDate: now.subtract(const Duration(days: 1))), isTrue);
    });

    test('an event still to come is left alone', () {
      expect(needs(cachedDate: now.add(const Duration(days: 3))), isFalse);
    });

    test('an event earlier today is left alone, matching isUpcoming', () {
      expect(needs(cachedDate: DateTime(2026, 9, 6, 9)), isFalse);
    });

    test('a league with no cached event has nothing to recompute', () {
      expect(needs(cachedDate: null), isFalse);
    });

    test('once a day is enough, however often the app is opened', () {
      // A league with nothing else scheduled recomputes to the same past
      // event every time. Without the day stamp that is a read on every app
      // start, forever.
      final DateTime past = now.subtract(const Duration(days: 30));
      expect(
        needs(cachedDate: past, checkedAt: DateTime(2026, 9, 6, 7)),
        isFalse,
      );
      expect(
        needs(
          cachedDate: past,
          checkedAt: now.subtract(const Duration(days: 1)),
        ),
        isTrue,
      );
    });
  });

  group('isCachePast', () {
    test('is true for a cached event from an earlier day', () {
      expect(
        LeagueNextEventService.isCachePast(
          stored: storedEvent('old', DateTime(2026, 9, 5, 23)),
          now: now,
        ),
        isTrue,
      );
    });

    test('is false for a cached event later today or ahead', () {
      expect(
        LeagueNextEventService.isCachePast(
          stored: storedEvent('today', DateTime(2026, 9, 6, 9)),
          now: now,
        ),
        isFalse,
      );
      expect(
        LeagueNextEventService.isCachePast(
          stored: storedEvent('ahead', DateTime(2026, 9, 13)),
          now: now,
        ),
        isFalse,
      );
    });

    test('is false when nothing is cached', () {
      expect(
        LeagueNextEventService.isCachePast(stored: null, now: now),
        isFalse,
      );
    });
  });

  group('shouldReplaceNextEvent', () {
    test('stores the first upcoming event', () {
      expect(
        shouldReplace(
          stored: null,
          candidateDate: now.add(const Duration(days: 3)),
        ),
        isTrue,
      );
    });

    test('stores a past event when nothing is cached', () {
      // The cache doubles as the league's last sign of life, so a league
      // whose events are all behind it still points at the latest one.
      expect(
        shouldReplace(
          stored: null,
          candidateDate: now.subtract(const Duration(days: 1)),
        ),
        isTrue,
      );
    });

    test('a past event never displaces an upcoming one', () {
      expect(
        shouldReplace(
          stored: storedEvent('upcoming', now.add(const Duration(days: 3))),
          candidateDate: now.subtract(const Duration(days: 1)),
        ),
        isFalse,
      );
    });

    test('a later past event replaces an earlier one', () {
      expect(
        shouldReplace(
          stored: storedEvent(
            'lastYear',
            now.subtract(const Duration(days: 300)),
          ),
          candidateDate: now.subtract(const Duration(days: 10)),
        ),
        isTrue,
      );
    });

    test('an earlier past event does not replace a later one', () {
      expect(
        shouldReplace(
          stored: storedEvent(
            'lastMonth',
            now.subtract(const Duration(days: 10)),
          ),
          candidateDate: now.subtract(const Duration(days: 300)),
        ),
        isFalse,
      );
    });

    test('stores an event held earlier the same day', () {
      expect(
        shouldReplace(stored: null, candidateDate: DateTime(2026, 9, 6, 9)),
        isTrue,
      );
    });

    test('replaces when the new event is sooner', () {
      expect(
        shouldReplace(
          stored: storedEvent('old', now.add(const Duration(days: 10))),
          candidateDate: now.add(const Duration(days: 3)),
        ),
        isTrue,
      );
    });

    test('keeps the stored event when it is sooner', () {
      expect(
        shouldReplace(
          stored: storedEvent('old', now.add(const Duration(days: 3))),
          candidateDate: now.add(const Duration(days: 10)),
        ),
        isFalse,
      );
    });

    test('replaces a stored event whose day has passed', () {
      expect(
        shouldReplace(
          stored: storedEvent('old', now.subtract(const Duration(days: 1))),
          candidateDate: now.add(const Duration(days: 10)),
        ),
        isTrue,
      );
    });

    test('keeps a stored event held earlier the same day', () {
      expect(
        shouldReplace(
          stored: storedEvent('old', DateTime(2026, 9, 6, 9)),
          candidateDate: now.add(const Duration(days: 10)),
        ),
        isFalse,
      );
    });

    test('replaces a stored event with an unusable date', () {
      expect(
        shouldReplace(
          stored: {'id': 'old', 'date': 'not-a-date'},
          candidateDate: now.add(const Duration(days: 10)),
        ),
        isTrue,
      );
    });

    test('refreshes the same event even when it is later', () {
      expect(
        shouldReplace(
          stored: storedEvent('same', now.add(const Duration(days: 3))),
          candidateId: 'same',
          candidateDate: now.add(const Duration(days: 10)),
        ),
        isTrue,
      );
    });
  });

  group('pickNextEventId', () {
    // Which event is next used to be decided by downloading every event in the
    // league, rosters and scores included, to compare their dates: 740KB to
    // pick one. It is decided from the event summaries now, so this is the
    // part worth pinning.
    final DateTime now = DateTime(2026, 5, 10, 14, 0);

    Map<String, dynamic> summary(String date) => <String, dynamic>{
      'title': 'Event',
      'date': date,
    };

    test('picks the soonest event that has not passed', () {
      final String? id = LeagueNextEventService.pickNextEventId(
        <String, dynamic>{
          'later': summary('2026-06-01T18:00:00.000'),
          'soonest': summary('2026-05-12T18:00:00.000'),
          'middle': summary('2026-05-20T18:00:00.000'),
        },
        now,
      );
      expect(id, 'soonest');
    });

    test('ignores events that are already past', () {
      final String? id = LeagueNextEventService.pickNextEventId(
        <String, dynamic>{
          'lastWeek': summary('2026-05-01T18:00:00.000'),
          'next': summary('2026-05-20T18:00:00.000'),
        },
        now,
      );
      expect(id, 'next');
    });

    test('an event earlier today still counts, matching isUpcoming', () {
      // The leagues page shows it as Finished for the rest of the day rather
      // than jumping to the following event.
      final String? id = LeagueNextEventService.pickNextEventId(
        <String, dynamic>{
          'thisMorning': summary('2026-05-10T09:00:00.000'),
          'next': summary('2026-05-20T18:00:00.000'),
        },
        now,
      );
      expect(id, 'thisMorning');
    });

    test('nothing upcoming gives null; the fallback is pickCachedEventId', () {
      final String? id = LeagueNextEventService.pickNextEventId(
        <String, dynamic>{'old': summary('2026-01-01T18:00:00.000')},
        now,
      );
      expect(id, isNull);
    });

    test('an unusable or missing date is skipped, not crashed on', () {
      final String? id = LeagueNextEventService.pickNextEventId(
        <String, dynamic>{
          'broken': <String, dynamic>{'title': 'No date'},
          'rubbish': summary('not a date'),
          'good': summary('2026-05-20T18:00:00.000'),
        },
        now,
      );
      expect(id, 'good');
    });

    test('an empty league gives null', () {
      expect(
        LeagueNextEventService.pickNextEventId(<String, dynamic>{}, now),
        isNull,
      );
    });

    test('a finished event dated later today still counts', () {
      // Matches isUpcoming: finished today should still report Finished for
      // the rest of the day rather than jumping ahead.
      final String? id = LeagueNextEventService.pickNextEventId(
        <String, dynamic>{
          'finishedToday': <String, dynamic>{
            'date': '2026-05-10T18:00:00.000',
            'finished': true,
          },
          'next': summary('2026-05-20T18:00:00.000'),
        },
        now,
      );
      expect(id, 'finishedToday');
    });

    test(
      'a finished event dated in the future is a data error and skipped',
      () {
        // An event should never be finished before its date arrives, but if one
        // is (closed out early, or edited after the fact), it must not get
        // stuck as the league's next event forever.
        final String? id = LeagueNextEventService.pickNextEventId(
          <String, dynamic>{
            'wronglyFinished': <String, dynamic>{
              'date': '2026-05-12T18:00:00.000',
              'finished': true,
            },
            'next': summary('2026-05-20T18:00:00.000'),
          },
          now,
        );
        expect(id, 'next');
      },
    );

    test('a summary is enough; no roster is needed to decide', () {
      // The whole point: these carry no _players and never will.
      final String? id = LeagueNextEventService.pickNextEventId(
        <String, dynamic>{
          'a': <String, dynamic>{
            'title': 'Round 4',
            'date': '2026-05-15T18:00:00.000',
            'playerCount': 12,
            'finished': false,
          },
        },
        now,
      );
      expect(id, 'a');
    });
  });

  group('pickCachedEventId', () {
    // What the cache points at: the soonest upcoming event, or the last one
    // the league held. The search page reads the league's activity off that
    // one date, so a dormant league has to keep pointing somewhere.
    final DateTime now = DateTime(2026, 5, 10, 14, 0);

    Map<String, dynamic> summary(String date) => <String, dynamic>{
      'title': 'Event',
      'date': date,
    };

    test('prefers an upcoming event over any past one', () {
      final String? id = LeagueNextEventService.pickCachedEventId(
        <String, dynamic>{
          'lastWeek': summary('2026-05-01T18:00:00.000'),
          'next': summary('2026-05-20T18:00:00.000'),
        },
        now,
      );
      expect(id, 'next');
    });

    test('falls back to the most recent past event', () {
      final String? id = LeagueNextEventService.pickCachedEventId(
        <String, dynamic>{
          'firstEver': summary('2024-03-01T18:00:00.000'),
          'lastOne': summary('2026-04-28T18:00:00.000'),
          'middle': summary('2025-09-09T18:00:00.000'),
        },
        now,
      );
      expect(id, 'lastOne');
    });

    test('dropping an orphaned candidate yields the next one', () {
      // What refreshNextEvent's retry rests on. A summary whose event is gone
      // is removed from the candidates and the pick repeated, so one stale
      // record cannot clear a league that still has real events.
      final Map<String, dynamic> candidates = <String, dynamic>{
        'orphan': summary('2026-05-12T18:00:00.000'),
        'real': summary('2026-05-20T18:00:00.000'),
      };

      expect(
        LeagueNextEventService.pickCachedEventId(candidates, now),
        'orphan',
      );
      candidates.remove('orphan');
      expect(LeagueNextEventService.pickCachedEventId(candidates, now), 'real');
    });

    test('a league with no usable dates gives null, and is cleared', () {
      expect(
        LeagueNextEventService.pickCachedEventId(<String, dynamic>{}, now),
        isNull,
      );
      expect(
        LeagueNextEventService.pickCachedEventId(<String, dynamic>{
          'broken': <String, dynamic>{'title': 'No date'},
          'rubbish': summary('not a date'),
        }, now),
        isNull,
      );
    });
  });

  group('playerCountFromEventNode', () {
    test('counts the players, not the event fields', () {
      // The event node as stored: many own fields, one registered player.
      final Map<String, dynamic> eventNode = <String, dynamic>{
        'title': 'StormPutt #1',
        'date': '2026-10-14T21:00:00.000',
        'checkIn': true,
        'limit': 9999999,
        'locationData': <String, dynamic>{'lat': 60.37, 'lng': 5.34},
        '_players': <String, dynamic>{
          'uid1': <String, dynamic>{'uid': 'uid1'},
        },
      };

      expect(LeagueNextEventService.playerCountFromEventNode(eventNode), 1);
    });

    test('is zero when nobody has registered', () {
      expect(
        LeagueNextEventService.playerCountFromEventNode(<String, dynamic>{
          'title': 'Empty',
        }),
        0,
      );
    });

    test('is zero for a missing or unusable node', () {
      expect(LeagueNextEventService.playerCountFromEventNode(null), 0);
      expect(LeagueNextEventService.playerCountFromEventNode('nope'), 0);
    });
  });

  group('playerRecordFromSnapshot', () {
    final Map<String, dynamic> record = <String, dynamic>{
      'uid': 'uid1',
      'checkedIn': true,
    };

    test('reads the player record', () {
      expect(
        LeagueNextEventService.playerRecordFromSnapshot(record, 'uid1'),
        record,
      );
    });

    test('digs the player out of an event node', () {
      final Map<String, dynamic> eventNode = <String, dynamic>{
        'title': 'League night',
        '_players': <String, dynamic>{'uid1': record},
      };

      expect(
        LeagueNextEventService.playerRecordFromSnapshot(eventNode, 'uid1'),
        record,
      );
    });

    test('is null when the player is not on the roster', () {
      expect(
        LeagueNextEventService.playerRecordFromSnapshot(<String, dynamic>{
          'title': 'League night',
          '_players': <String, dynamic>{'someoneElse': record},
        }, 'uid1'),
        isNull,
      );
      expect(
        LeagueNextEventService.playerRecordFromSnapshot(null, 'uid1'),
        isNull,
      );
    });
  });

  group('buildNextEventData', () {
    test('counts registered players from the event node', () {
      final Map<String, dynamic> data =
          LeagueNextEventService.buildNextEventData(
            eventId: 'event3',
            eventPayload: <String, dynamic>{
              'title': 'League night',
              'date': '2026-09-20T18:00:00.000',
              '_players': <String, dynamic>{
                'uid1': <String, dynamic>{},
                'uid2': <String, dynamic>{},
              },
            },
          );

      expect(data['playerCount'], 2);
    });

    test('mirrors the _singleEventsData fields and adds the event id', () {
      final Map<String, dynamic> data =
          LeagueNextEventService.buildNextEventData(
            eventId: 'event1',
            eventPayload: <String, dynamic>{
              'title': 'Tuesday Doubles',
              'date': '2026-09-15T18:00:00.000',
              'description': 'Weekly league night',
              'location': 'Ekeberg',
              'type': 'classic',
              'format': 'stormputt',
              'stormPuttPutts': 36,
              'limit': 40,
              'dstIndex': 3,
              'divisionsEnabled': true,
              'divisions': <String>['MPO', 'FPO'],
              'playerMode': 'singles',
              'started': false,
              'finished': false,
            },
          );

      expect(data['id'], 'event1');
      expect(data['title'], 'Tuesday Doubles');
      expect(data['date'], '2026-09-15T18:00:00.000');
      expect(data['location'], 'Ekeberg');
      expect(data['type'], 'classic');
      expect(data['format'], 'stormputt');
      expect(data['limit'], 40);
      expect(data['dstIndex'], 3);
      expect(data['divisionsEnabled'], isTrue);
      expect(data['divisions'], <String>['MPO', 'FPO']);
      expect(data['playerMode'], 'singles');
      expect(data['started'], isFalse);
      expect(data['finished'], isFalse);
      expect(data['archived'], isFalse);
      expect(data['isFeatured'], isFalse);
      expect(data['playerCount'], 0);
    });

    test('stores stormputt18 as its own format value', () {
      final Map<String, dynamic> data =
          LeagueNextEventService.buildNextEventData(
            eventId: 'event2',
            eventPayload: <String, dynamic>{
              'title': 'Short night',
              'date': '2026-09-20T18:00:00.000',
              'format': 'stormputt18',
            },
          );

      expect(data['format'], 'stormputt18');
    });
  });
}
