import 'package:dgputt/models/round.dart';
import 'package:dgputt/models/league_event_enums.dart';
import 'package:dgputt/services/league/league_event_card_service.dart';
import 'package:dgputt/services/league/league_event_card_trigger.dart';
import 'package:dgputt/services/league/league_last_rated_event_service.dart';
import 'package:flutter_test/flutter_test.dart';

LastRatedEvent pointer(String leagueId, String eventId, {int? at}) {
  return LastRatedEvent(
    leagueId: leagueId,
    eventId: eventId,
    title: 'Event $eventId',
    finishedAt: at == null ? null : DateTime.fromMillisecondsSinceEpoch(at),
  );
}

Map<String, Object?> round({required int hits, bool finished = true}) {
  return <String, Object?>{'hits': hits, 'putts': 36, 'finished': finished};
}

void main() {
  group('pickCandidate', () {
    test('takes the most recently rated unseen event', () {
      final chosen = LeagueEventCardTrigger.pickCandidate(<LastRatedEvent>[
        pointer('l1', 'older', at: 1000),
        pointer('l2', 'newest', at: 3000),
        pointer('l3', 'middle', at: 2000),
      ], const <String>[]);
      expect(chosen!.eventId, 'newest');
      expect(chosen.leagueId, 'l2');
    });

    test('skips events already seen', () {
      final chosen = LeagueEventCardTrigger.pickCandidate(
        <LastRatedEvent>[
          pointer('l1', 'older', at: 1000),
          pointer('l2', 'newest', at: 3000),
        ],
        const <String>['newest'],
      );
      expect(chosen!.eventId, 'older');
    });

    test('nothing unseen means nothing to show', () {
      expect(
        LeagueEventCardTrigger.pickCandidate(
          <LastRatedEvent>[pointer('l1', 'a', at: 1)],
          const <String>['a'],
        ),
        isNull,
      );
      expect(
        LeagueEventCardTrigger.pickCandidate(
          const <LastRatedEvent>[],
          const <String>[],
        ),
        isNull,
      );
    });

    test('a pointer with no timestamp sorts last but is still offered', () {
      final chosen = LeagueEventCardTrigger.pickCandidate(<LastRatedEvent>[
        pointer('l1', 'undated'),
        pointer('l2', 'dated', at: 5),
      ], const <String>[]);
      expect(chosen!.eventId, 'dated');

      final only = LeagueEventCardTrigger.pickCandidate(<LastRatedEvent>[
        pointer('l1', 'undated'),
      ], const <String>[]);
      expect(only!.eventId, 'undated');
    });
  });

  group('rememberShown', () {
    test('appends without duplicating', () {
      expect(
        LeagueEventCardTrigger.rememberShown(<String>['a', 'b'], 'c'),
        <String>['a', 'b', 'c'],
      );
      expect(
        LeagueEventCardTrigger.rememberShown(<String>['a', 'b'], 'a'),
        <String>['b', 'a'],
      );
    });

    test('keeps the list bounded, dropping the oldest', () {
      final List<String> full = <String>[for (int i = 0; i < 50; i++) 'e$i'];
      final next = LeagueEventCardTrigger.rememberShown(full, 'new');
      expect(next.length, 50);
      expect(next.contains('e0'), isFalse);
      expect(next.last, 'new');
      expect(next.contains('e49'), isTrue);
    });
  });

  group('LastRatedEvent.fromJson', () {
    test('reads a written pointer', () {
      final event = LastRatedEvent.fromJson('l1', <dynamic, dynamic>{
        'id': 'e1',
        'title': 'Tuesday Night',
        'finishedAt': 1757260800000,
      });
      expect(event!.eventId, 'e1');
      expect(event.leagueId, 'l1');
      expect(event.title, 'Tuesday Night');
      expect(event.finishedAt!.millisecondsSinceEpoch, 1757260800000);
    });

    test('rejects anything without an event id', () {
      expect(LastRatedEvent.fromJson('l1', null), isNull);
      expect(LastRatedEvent.fromJson('l1', 'nope'), isNull);
      expect(
        LastRatedEvent.fromJson('l1', <dynamic, dynamic>{'title': 'x'}),
        isNull,
      );
    });
  });

  group('ranking a field read straight from the database', () {
    final Map<dynamic, dynamic> playersRaw = <dynamic, dynamic>{
      'a': <dynamic, dynamic>{
        'uid': 'a',
        'rounds': <Object?>[round(hits: 30), round(hits: 28)],
      },
      'b': <dynamic, dynamic>{
        'uid': 'b',
        'rounds': <Object?>[round(hits: 25), round(hits: 25)],
      },
      'c': <dynamic, dynamic>{
        'uid': 'c',
        'rounds': <Object?>[round(hits: 25), round(hits: 25)],
      },
      'd': <dynamic, dynamic>{
        'uid': 'd',
        'rounds': <Object?>[round(hits: 10), round(hits: 12)],
      },
    };

    test('totals hits across rounds per player', () {
      expect(LeagueEventCardService.totalHitsByUid(playersRaw), <String, int>{
        'a': 58,
        'b': 50,
        'c': 50,
        'd': 22,
      });
    });

    test('ties share a place, the way the results screen ranks', () {
      final places = LeagueEventCardService.placesFromTotals(
        LeagueEventCardService.totalHitsByUid(playersRaw),
      );
      expect(places['a'], 1);
      expect(places['b'], 2);
      expect(places['c'], 2);
      expect(places['d'], 4);
    });

    test('rounds stored as a map keep their order', () {
      final rounds = LeagueEventCardService.roundsFrom(<dynamic, dynamic>{
        '1': round(hits: 20),
        '0': round(hits: 30),
      });
      expect(rounds.length, 2);
      expect(rounds.first.hits, 30);
      expect(rounds.last.hits, 20);
    });

    test('a missing or malformed rounds node yields nothing', () {
      expect(LeagueEventCardService.roundsFrom(null), isEmpty);
      expect(LeagueEventCardService.roundsFrom('nope'), isEmpty);
    });
  });

  // Regression: a card that could not be loaded used to be indistinguishable
  // from a player who did not take part, and both marked the event seen. One
  // moment without network permanently suppressed the card on that device.
  group('what a candidate lookup settles', () {
    test('a ready card is settled, and carries the card', () {
      final card = LeagueEventCardService.buildForPlayer(
        eventId: 'e1',
        eventTitle: 'StormPutt #2',
        format: EventFormat.stormputt,
        rounds: <Round>[Round.fromJson(round(hits: 20))],
        place: 1,
        fieldSize: 8,
        date: DateTime(2026, 5, 1),
        distanceLabel: '5-10 m',
        flag: '🇳🇴',
      );
      final lookup = LeagueEventCardLookup.ready(card!);
      expect(lookup.status, LeagueEventCardStatus.ready);
      expect(lookup.isFinal, isTrue);
      expect(lookup.card, same(card));
    });

    test('a player who did not take part is settled, with no card', () {
      const lookup = LeagueEventCardLookup.ineligible();
      expect(lookup.status, LeagueEventCardStatus.ineligible);
      expect(lookup.isFinal, isTrue);
      expect(lookup.card, isNull);
    });

    test('a failed read settles nothing, so the next open retries it', () {
      const lookup = LeagueEventCardLookup.failed();
      expect(lookup.status, LeagueEventCardStatus.failed);
      expect(lookup.isFinal, isFalse);
      expect(lookup.card, isNull);
    });
  });
}
