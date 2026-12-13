import 'package:dgputt/models/league_event_enums.dart';
import 'package:dgputt/services/league/league_last_rated_event_service.dart';
import 'package:flutter_test/flutter_test.dart';

bool publishes({
  bool fieldRoundsRated = false,
  EventFormat? format = EventFormat.cornhole,
  PlayerMode? playerMode = PlayerMode.singles,
  bool ratingEnabled = true,
  bool hasPlayedMatches = true,
}) {
  return LeagueLastRatedEventService.shouldPublishOnFinish(
    fieldRoundsRated: fieldRoundsRated,
    format: format,
    playerMode: playerMode,
    ratingEnabled: ratingEnabled,
    hasPlayedMatches: hasPlayedMatches,
  );
}

void main() {
  group('a field event', () {
    test('publishes when its rating run rated something', () {
      expect(
        publishes(
          fieldRoundsRated: true,
          format: EventFormat.stormputt,
          ratingEnabled: false,
          hasPlayedMatches: false,
        ),
        isTrue,
      );
    });

    test('publishes nothing when its rating run rated nothing', () {
      expect(
        publishes(format: EventFormat.stormputt, hasPlayedMatches: false),
        isFalse,
      );
      expect(publishes(format: EventFormat.stations), isFalse);
    });
  });

  // Regression: the finish summary came only from the field rating service,
  // which rejects cornhole, so a rated cornhole event never pointed its league
  // at itself and its players never got the result card on app open.
  group('a cornhole event', () {
    test('publishes when it was rated and played', () {
      expect(publishes(), isTrue);
    });

    test('publishes nothing with the rating toggle off', () {
      expect(publishes(ratingEnabled: false), isFalse);
    });

    test('publishes nothing for doubles, which is never rated', () {
      expect(publishes(playerMode: PlayerMode.doubles), isFalse);
    });

    test('publishes nothing before any score is on the board', () {
      expect(publishes(hasPlayedMatches: false), isFalse);
    });

    test('an unknown player mode is not treated as singles', () {
      expect(publishes(playerMode: null), isFalse);
    });
  });

  test('an event with no format publishes nothing', () {
    expect(publishes(format: null), isFalse);
  });

  group('LastRatedEvent.fromJson', () {
    test('reads a stored pointer', () {
      final pointer = LastRatedEvent.fromJson('l1', <dynamic, dynamic>{
        'id': 'e1',
        'title': 'StormPutt #2',
        'finishedAt': 1700000000000,
      });
      expect(pointer!.eventId, 'e1');
      expect(pointer.leagueId, 'l1');
      expect(pointer.title, 'StormPutt #2');
      expect(
        pointer.finishedAt,
        DateTime.fromMillisecondsSinceEpoch(1700000000000),
      );
    });

    test('a pointer with no event id is no pointer', () {
      expect(
        LastRatedEvent.fromJson('l1', <dynamic, dynamic>{'title': 'x'}),
        isNull,
      );
      expect(LastRatedEvent.fromJson('l1', 'not a map'), isNull);
    });
  });
}
