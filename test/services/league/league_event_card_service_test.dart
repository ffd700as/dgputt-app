import 'package:dgputt/models/league_event_enums.dart';
import 'package:dgputt/models/round.dart';
import 'package:dgputt/services/league/league_event_card_service.dart';
import 'package:flutter_test/flutter_test.dart';

Round round({
  int hits = 20,
  int putts = 36,
  bool finished = true,
  bool dns = false,
  bool dnf = false,
  RoundRatingSummary? rating,
}) {
  return Round(
    hits: hits,
    putts: putts,
    finished: finished,
    dns: dns,
    dnf: dnf,
    ratingSummary: rating,
  );
}

RoundRatingSummary summary({
  required int oldRating,
  required int newRating,
  int place = 1,
  int fieldSize = 10,
}) {
  return RoundRatingSummary(
    oldRating: oldRating,
    newRating: newRating,
    delta: newRating - oldRating,
    place: place,
    fieldSize: fieldSize,
  );
}

const List<String> metres = <String>[
  '4m',
  '5m',
  '6m',
  '7m',
  '8m',
  '9m',
  '10m',
  '11m',
  '12m',
  '13m',
  '14m',
  '15m',
];

void main() {
  group('buildForPlayer', () {
    test('totals hits and putts across played rounds', () {
      final data = LeagueEventCardService.buildForPlayer(
        eventId: 'e1',
        eventTitle: 'Tuesday',
        format: EventFormat.stormputt,
        rounds: <Round>[round(hits: 28, putts: 36), round(hits: 30, putts: 36)],
        place: 2,
        fieldSize: 12,
        date: DateTime.utc(2026, 9, 7),
      );

      expect(data!.hits, 58);
      expect(data.putts, 72);
      expect(data.hitPercent, 81);
      expect(data.place, 2);
    });

    test('a DNS round is excluded, a DNF round counts on what it recorded', () {
      final data = LeagueEventCardService.buildForPlayer(
        eventId: 'e1',
        eventTitle: 'Tuesday',
        format: EventFormat.stormputt,
        rounds: <Round>[
          round(hits: 28, putts: 36),
          round(hits: 0, putts: 0, dns: true),
          round(hits: 5, putts: 12, dnf: true),
        ],
        place: 4,
        fieldSize: 12,
        date: DateTime.utc(2026, 9, 7),
      );

      expect(data!.hits, 33);
      expect(data.putts, 48);
    });

    test('an unfinished round is excluded', () {
      final data = LeagueEventCardService.buildForPlayer(
        eventId: 'e1',
        eventTitle: 'Tuesday',
        format: EventFormat.stormputt,
        rounds: <Round>[
          round(hits: 28, putts: 36),
          round(hits: 9, putts: 12, finished: false),
        ],
        place: 1,
        fieldSize: 5,
        date: DateTime.utc(2026, 9, 7),
      );

      expect(data!.hits, 28);
      expect(data.putts, 36);
    });

    test('rating spans the whole event, not one round', () {
      final data = LeagueEventCardService.buildForPlayer(
        eventId: 'e1',
        eventTitle: 'Tuesday',
        format: EventFormat.stormputt,
        rounds: <Round>[
          round(rating: summary(oldRating: 1500, newRating: 1509)),
          round(rating: summary(oldRating: 1509, newRating: 1505)),
          round(rating: summary(oldRating: 1505, newRating: 1512)),
        ],
        place: 1,
        fieldSize: 8,
        date: DateTime.utc(2026, 9, 7),
      );

      expect(data!.isRated, isTrue);
      expect(data.ratingOld, 1500);
      expect(data.ratingNew, 1512);
      expect(data.ratingDelta, 12);
    });

    test('an unrated event carries no rating', () {
      final data = LeagueEventCardService.buildForPlayer(
        eventId: 'e1',
        eventTitle: 'Tuesday',
        format: EventFormat.stormputt,
        rounds: <Round>[round(), round()],
        place: 3,
        fieldSize: 8,
        date: DateTime.utc(2026, 9, 7),
      );

      expect(data!.isRated, isFalse);
      expect(data.ratingNew, isNull);
      expect(data.ratingDelta, isNull);
    });

    test('a player who never played gets no card', () {
      expect(
        LeagueEventCardService.buildForPlayer(
          eventId: 'e1',
          eventTitle: 'Tuesday',
          format: EventFormat.stormputt,
          rounds: <Round>[round(dns: true), round(finished: false)],
          place: 9,
          fieldSize: 9,
          date: DateTime.utc(2026, 9, 7),
        ),
        isNull,
      );
      expect(
        LeagueEventCardService.buildForPlayer(
          eventId: 'e1',
          eventTitle: 'Tuesday',
          format: EventFormat.stormputt,
          rounds: const <Round>[],
          place: 0,
          fieldSize: 0,
          date: DateTime.utc(2026, 9, 7),
        ),
        isNull,
      );
    });
  });

  group('rangeLabel', () {
    test('StormPutt names its fixed 5 to 10 m span', () {
      expect(
        LeagueEventCardService.rangeLabel(
          format: EventFormat.stormputt,
          distanceLabels: metres,
        ),
        '5m-10m',
      );
    });

    test('Cornhole names the single distance it was played from', () {
      expect(
        LeagueEventCardService.rangeLabel(
          format: EventFormat.cornhole,
          distanceLabels: metres,
          dstIndex: 4,
        ),
        '8m',
      );
      expect(
        LeagueEventCardService.rangeLabel(
          format: EventFormat.cornhole,
          distanceLabels: metres,
        ),
        isNull,
      );
    });

    test('Stations has no single honest answer, so prints nothing', () {
      expect(
        LeagueEventCardService.rangeLabel(
          format: EventFormat.stations,
          distanceLabels: metres,
        ),
        isNull,
      );
    });

    test('an out of range index prints nothing rather than crashing', () {
      expect(
        LeagueEventCardService.rangeLabel(
          format: EventFormat.cornhole,
          distanceLabels: metres,
          dstIndex: 99,
        ),
        isNull,
      );
      expect(
        LeagueEventCardService.rangeLabel(
          format: EventFormat.stormputt,
          distanceLabels: const <String>[],
        ),
        isNull,
      );
    });
  });

  group('isFollowableUid', () {
    test('a real account can follow the league it registers into', () {
      expect(LeagueEventCardService.isFollowableUid('abc123'), isTrue);
    });

    test('dummies, BYEs and blanks cannot', () {
      expect(LeagueEventCardService.isFollowableUid('dummy_1'), isFalse);
      expect(LeagueEventCardService.isFollowableUid('BYE'), isFalse);
      expect(LeagueEventCardService.isFollowableUid(''), isFalse);
      expect(LeagueEventCardService.isFollowableUid('   '), isFalse);
    });
  });
}
