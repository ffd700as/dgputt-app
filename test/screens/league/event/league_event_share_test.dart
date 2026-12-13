import 'package:dgputt/components/games/share/share_card_data.dart';
import 'package:dgputt/models/league_event_enums.dart';
import 'package:dgputt/screens/league/views/event/components/share/league_event_share.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

LeagueEventCardData card({
  EventFormat format = EventFormat.stormputt,
  int place = 3,
  int fieldSize = 24,
  int hits = 28,
  int putts = 36,
  int? ratingOld = 1500,
  int? ratingNew = 1509,
  int? ratingDelta = 9,
  String? distanceLabel = '7.5m',
  String? flag,
  String? leagueName = 'Oslo Putting League',
  String eventTitle = 'Tuesday Night',
  bool isSingleEvent = false,
}) {
  return LeagueEventCardData(
    eventId: 'e1',
    eventTitle: eventTitle,
    format: format,
    leagueName: leagueName,
    isSingleEvent: isSingleEvent,
    place: place,
    fieldSize: fieldSize,
    hits: hits,
    putts: putts,
    ratingOld: ratingOld,
    ratingNew: ratingNew,
    ratingDelta: ratingDelta,
    distanceLabel: distanceLabel,
    flag: flag,
    date: DateTime.utc(2026, 9, 7),
  );
}

void main() {
  group('placeNumber and placeOrdinalSuffix', () {
    test('split the figure from its letters', () {
      expect(placeNumber(3), '3');
      expect(placeOrdinalSuffix(3), 'rd');
      expect(placeNumber(21), '21');
      expect(placeOrdinalSuffix(21), 'st');
      expect(placeNumber(12), '12');
      expect(placeOrdinalSuffix(12), 'th');
    });

    test('an unknown place has a figure but no letters', () {
      expect(placeNumber(0), '-');
      expect(placeOrdinalSuffix(0), '');
      expect(placeNumber(-4), '-');
      expect(placeOrdinalSuffix(-4), '');
    });

    test('recombine to the label they came from', () {
      for (final int p in <int>[1, 2, 3, 4, 11, 12, 13, 21, 22, 23, 101, 111]) {
        expect(placeLabel(p), '${placeNumber(p)}${placeOrdinalSuffix(p)}');
      }
    });
  });

  group('placeLabel', () {
    test('uses the right ordinal suffix', () {
      expect(placeLabel(1), '1st');
      expect(placeLabel(2), '2nd');
      expect(placeLabel(3), '3rd');
      expect(placeLabel(4), '4th');
      expect(placeLabel(21), '21st');
      expect(placeLabel(22), '22nd');
      expect(placeLabel(23), '23rd');
      expect(placeLabel(101), '101st');
    });

    test('handles the eleven to thirteen exceptions', () {
      expect(placeLabel(11), '11th');
      expect(placeLabel(12), '12th');
      expect(placeLabel(13), '13th');
      expect(placeLabel(111), '111th');
      expect(placeLabel(112), '112th');
    });

    test('an unknown place does not print a number', () {
      expect(placeLabel(0), '-');
      expect(placeLabel(-1), '-');
    });
  });

  group('hit percentage', () {
    test('rounds to a whole number', () {
      expect(card(hits: 28, putts: 36).hitPercent, 78);
      expect(card(hits: 36, putts: 36).hitPercent, 100);
      expect(card(hits: 0, putts: 36).hitPercent, 0);
    });

    test('a round with no putts does not divide by zero', () {
      expect(card(hits: 0, putts: 0).hitPercent, 0);
    });
  });

  group('buildLeagueEventShareData', () {
    test(
      'puts the placement on the hero line with the percentage beside it',
      () {
        final data = buildLeagueEventShareData(card());
        // The figure and its ordinal are separate so the number keeps the full
        // hero size while the letters sit well under it.
        expect(data.score, '3');
        expect(data.scoreOrdinal, 'rd');
        expect(data.scoreUnit, '78%');
        expect(data.scoreUnitStyle, ShareScoreUnitStyle.subordinate);
        expect(data.scoreCaption, 'Place');
        expect(data.scoreUnitCaption, 'HITS');
        expect(data.scoreLayout, ShareScoreLayout.single);
        expect(data.scoreSubtitle, 'TUESDAY NIGHT');
      },
    );

    test('a two figure placement keeps both digits at hero size', () {
      final data = buildLeagueEventShareData(card(place: 12));
      expect(data.score, '12');
      expect(data.scoreOrdinal, 'th');
    });

    test('brands the league rather than inventing an achievement', () {
      expect(buildLeagueEventShareData(card()).highlight, 'PUTTING LEAGUE');
    });

    test('names the event under the league that ran it', () {
      final data = buildLeagueEventShareData(
        card(eventTitle: 'Week 4 Shootout'),
      );
      expect(data.title, 'Oslo Putting League');
      expect(data.scoreSubtitle, 'WEEK 4 SHOOTOUT');
    });

    test('an untitled event falls back to the game', () {
      expect(
        buildLeagueEventShareData(
          card(format: EventFormat.cornhole, eventTitle: '  '),
        ).scoreSubtitle,
        'CORNHOLE',
      );
      expect(
        buildLeagueEventShareData(
          card(format: EventFormat.stations, eventTitle: ''),
        ).scoreSubtitle,
        'STATIONS',
      );
    });

    test('carries the trophy, not the game glyph', () {
      final data = buildLeagueEventShareData(card());
      expect(data.iconData, Icons.emoji_events);
      expect(data.iconAsset, isNull);
    });

    test('reports the new rating with its swing', () {
      final gain = buildLeagueEventShareData(card());
      expect(gain.stat!.label, 'NEW RATING');
      expect(gain.stat!.value, '1509');
      expect(gain.stat!.valueSuffix, '(+9)');

      final loss = buildLeagueEventShareData(
        card(ratingNew: 1491, ratingDelta: -9),
      );
      expect(loss.stat!.valueSuffix, '(-9)');

      final flat = buildLeagueEventShareData(
        card(ratingNew: 1500, ratingDelta: 0),
      );
      expect(flat.stat!.valueSuffix, '(0)');
    });

    test('an unrated event shows no rating stat', () {
      final data = buildLeagueEventShareData(
        card(ratingOld: null, ratingNew: null, ratingDelta: null),
      );
      expect(data.stat, isNull);
      expect(data.secondaryStat!.label, 'RANGE');
    });

    test('no distance means no range stat', () {
      expect(
        buildLeagueEventShareData(card(distanceLabel: null)).secondaryStat,
        isNull,
      );
      expect(
        buildLeagueEventShareData(card(distanceLabel: '')).secondaryStat,
        isNull,
      );
    });

    test('titles the card with the league it was played in', () {
      expect(buildLeagueEventShareData(card()).title, 'Oslo Putting League');
      expect(
        buildLeagueEventShareData(
          card(format: EventFormat.stations, leagueName: 'Bergen Tour'),
        ).title,
        'Bergen Tour',
      );
    });

    test('an unknown league falls back to the format', () {
      expect(
        buildLeagueEventShareData(card(leagueName: null)).title,
        'StormPutt League',
      );
      expect(
        buildLeagueEventShareData(
          card(format: EventFormat.stations, leagueName: '  '),
        ).title,
        'Stations League',
      );
    });

    test('a single event leads with its own name, over the game', () {
      final data = buildLeagueEventShareData(
        card(
          isSingleEvent: true,
          eventTitle: 'Friday Shootout',
          format: EventFormat.cornhole,
          // A single event has no league, but a stale name must not surface.
          leagueName: 'Single events',
        ),
      );
      expect(data.title, 'Friday Shootout');
      expect(data.scoreSubtitle, 'CORNHOLE');
      expect(data.highlight, 'DGPUTT EVENT');
    });

    test('an untitled single event falls back to the game', () {
      expect(
        buildLeagueEventShareData(
          card(isSingleEvent: true, eventTitle: '  '),
        ).title,
        'StormPutt Event',
      );
    });

    test('accents follow the format', () {
      expect(
        buildLeagueEventShareData(card(format: EventFormat.cornhole)).gameKey,
        'cornhole',
      );
    });
  });
}
