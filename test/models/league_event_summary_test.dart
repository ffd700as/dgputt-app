import 'package:dgputt/models/league_event_enums.dart';
import 'package:dgputt/models/league_models.dart';
import 'package:flutter_test/flutter_test.dart';

/// The league's Events tab is built from each event's short summary rather
/// than the event itself, which is the difference between a league page
/// costing 740KB and costing 9KB.
///
/// A summary carries no roster, so anything that used to count one has to work
/// from the stored number instead. It also has to sort into the right section:
/// getting `finished` or `currentRound` wrong files a finished event under
/// Upcoming, which reads as data loss even though nothing was lost.
void main() {
  /// A summary exactly as the database returns one. Null fields are absent,
  /// because the database does not store nulls.
  Map<String, dynamic> storedSummary() => <String, dynamic>{
    'id': 'evt1',
    'title': 'StormPutt #1',
    'date': '2025-10-14T20:00:00.000',
    'description': 'Runde 1',
    'location': 'Årstad vgs',
    'started': true,
    'finished': true,
    'archived': false,
    'isFeatured': false,
    'divisionsEnabled': false,
    'limit': 24,
    'currentRound': 3,
    'playerCount': 15,
  };

  group('an event loaded from its summary', () {
    test('keeps the fields a card renders', () {
      final LeagueEvent event = LeagueEvent.fromJson(storedSummary());
      expect(event.id, 'evt1');
      expect(event.title, 'StormPutt #1');
      expect(event.date, '2025-10-14T20:00:00.000');
      expect(event.location, 'Årstad vgs');
      expect(event.limit, 24);
    });

    test('reports its headcount without a roster', () {
      final LeagueEvent event = LeagueEvent.fromJson(storedSummary());
      expect(event.players, isNull, reason: 'a summary carries no roster');
      expect(event.registeredPlayerCount, 15);
    });

    test('sorts into the right section', () {
      final LeagueEvent event = LeagueEvent.fromJson(storedSummary());
      expect(event.finished, isTrue);
      expect(event.currentRound, 3);
    });

    test('an event that has not started yet reads as upcoming', () {
      final LeagueEvent event = LeagueEvent.fromJson(<String, dynamic>{
        'id': 'evt2',
        'title': 'Next week',
        'date': '2026-10-01T18:00:00.000',
        'currentRound': 0,
        'playerCount': 0,
      });
      expect(event.finished, isNot(true));
      expect(event.currentRound, 0);
      expect(event.registeredPlayerCount, 0);
    });

    test('a missing format reads the same as it always has', () {
      // Older events store no format. The card must not break on them.
      final LeagueEvent event = LeagueEvent.fromJson(<String, dynamic>{
        'id': 'evt3',
        'date': '2023-01-10T20:00:00.000',
      });
      expect(event.format, EventFormat.stormputt);
      expect(event.playerMode, PlayerMode.singles);
      expect(event.eventType, EventType.classic);
    });
  });

  group('an event loaded in full', () {
    test('still counts its roster, so both shapes answer the same way', () {
      final LeagueEvent event = LeagueEvent.fromJson(<String, dynamic>{
        'id': 'evt4',
        'date': '2026-01-01T18:00:00.000',
        '_players': <String, dynamic>{
          'a': <String, dynamic>{'uid': 'a'},
          'b': <String, dynamic>{'uid': 'b'},
        },
      });
      expect(event.registeredPlayerCount, 2);
    });

    test('the roster wins over a stored number when both are present', () {
      // A full event's roster is the truth; a stored count can lag it.
      final LeagueEvent event = LeagueEvent.fromJson(<String, dynamic>{
        'id': 'evt5',
        'date': '2026-01-01T18:00:00.000',
        'playerCount': 99,
        '_players': <String, dynamic>{
          'a': <String, dynamic>{'uid': 'a'},
        },
      });
      expect(event.registeredPlayerCount, 1);
    });

    test('neither known reads as no count, not as zero', () {
      final LeagueEvent event = LeagueEvent.fromJson(<String, dynamic>{
        'id': 'evt6',
        'date': '2026-01-01T18:00:00.000',
      });
      expect(event.registeredPlayerCount, isNull);
    });
  });
}
