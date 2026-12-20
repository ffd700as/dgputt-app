import 'package:dgputt/models/format_config.dart';
import 'package:dgputt/models/league_event_enums.dart';
import 'package:dgputt/models/league_models.dart';
import 'package:dgputt/services/compete/rating/field_rating_service.dart';
import 'package:dgputt/services/compete/rating/player_rating_config.dart';
import 'package:dgputt/services/league/field_results_rating_service.dart';
import 'package:flutter_test/flutter_test.dart';

LeagueEvent stormputtEvent({
  bool ratingEnabled = true,
  PlayerMode playerMode = PlayerMode.singles,
  String type = 'classic',
  int putts = 36,
}) {
  return LeagueEvent(
    id: 'e1',
    type: type,
    format: EventFormat.stormputt,
    stormPuttPutts: putts,
    ratingEnabled: ratingEnabled,
    playerMode: playerMode,
  );
}

LeagueEvent stationsEvent({
  required List<StationDef> stations,
  bool ratingEnabled = true,
}) {
  return LeagueEvent(
    id: 'e2',
    type: 'classic',
    format: EventFormat.stations,
    ratingEnabled: ratingEnabled,
    formatConfig: FormatConfig(
      id: 'custom:test',
      name: 'Test',
      version: 1,
      stations: stations,
      distanceUnit: 'meters',
    ),
  );
}

Map<dynamic, dynamic> playerNode({
  required String uid,
  required List<Map<String, Object?>> rounds,
  bool isDummy = false,
}) {
  return <dynamic, dynamic>{'uid': uid, 'isDummy': isDummy, 'rounds': rounds};
}

Map<String, Object?> round({
  required int hits,
  bool finished = true,
  bool dns = false,
  bool dnf = false,
}) {
  return <String, Object?>{
    'hits': hits,
    'finished': finished,
    'dns': dns,
    'dnf': dnf,
  };
}

Map<String, int> scoresByUid(List<FieldRatingEntry> entries) {
  return <String, int>{for (final e in entries) e.uid: e.score};
}

void main() {
  group('entrant rules', () {
    test('DNS is excluded and DNF is included on recorded hits', () {
      final entrants = FieldResultsRatingService.buildEntrantsPerRound(
        playersRaw: <dynamic, dynamic>{
          'a': playerNode(uid: 'a', rounds: [round(hits: 30)]),
          'b': playerNode(uid: 'b', rounds: [round(hits: 22)]),
          'c': playerNode(uid: 'c', rounds: [round(hits: 7, dnf: true)]),
          'd': playerNode(uid: 'd', rounds: [round(hits: 0, dns: true)]),
        },
        event: stormputtEvent(),
      );

      expect(entrants.keys, <int>[0]);
      expect(scoresByUid(entrants[0]!), <String, int>{
        'a': 30,
        'b': 22,
        'c': 7,
      });
    });

    test('dummies, BYEs and unfinished rounds are excluded', () {
      final entrants = FieldResultsRatingService.buildEntrantsPerRound(
        playersRaw: <dynamic, dynamic>{
          'a': playerNode(uid: 'a', rounds: [round(hits: 30)]),
          'b': playerNode(uid: 'b', rounds: [round(hits: 22)]),
          'dummy_1': playerNode(
            uid: 'dummy_1',
            rounds: [round(hits: 15)],
            isDummy: true,
          ),
          'ghost': playerNode(
            uid: 'ghost',
            rounds: [round(hits: 12)],
            isDummy: true,
          ),
          'BYE': playerNode(uid: 'BYE', rounds: [round(hits: 0)]),
          'e': playerNode(uid: 'e', rounds: [round(hits: 9, finished: false)]),
        },
        event: stormputtEvent(),
      );

      expect(scoresByUid(entrants[0]!).keys.toSet(), <String>{'a', 'b'});
    });

    test('players missing the round are excluded per round', () {
      final entrants = FieldResultsRatingService.buildEntrantsPerRound(
        playersRaw: <dynamic, dynamic>{
          'a': playerNode(uid: 'a', rounds: [round(hits: 30), round(hits: 28)]),
          'b': playerNode(uid: 'b', rounds: [round(hits: 22), round(hits: 25)]),
          // Skipped round 1 entirely.
          'c': playerNode(uid: 'c', rounds: [round(hits: 19)]),
          // Sat out round 0.
          'd': playerNode(
            uid: 'd',
            rounds: [round(hits: 0, dns: true), round(hits: 26)],
          ),
        },
        event: stormputtEvent(),
      );

      expect(scoresByUid(entrants[0]!).keys.toSet(), <String>{'a', 'b', 'c'});
      expect(scoresByUid(entrants[1]!).keys.toSet(), <String>{'a', 'b', 'd'});
    });

    test('rounds stored as a map keep their index', () {
      final entrants = FieldResultsRatingService.buildEntrantsPerRound(
        playersRaw: <dynamic, dynamic>{
          'a': <dynamic, dynamic>{
            'uid': 'a',
            'rounds': <dynamic, dynamic>{'1': round(hits: 30)},
          },
          'b': <dynamic, dynamic>{
            'uid': 'b',
            'rounds': <dynamic, dynamic>{'1': round(hits: 20)},
          },
        },
        event: stormputtEvent(),
      );

      expect(entrants.keys, <int>[1]);
      expect(scoresByUid(entrants[1]!), <String, int>{'a': 30, 'b': 20});
    });

    test('a round with a single entrant is dropped', () {
      final entrants = FieldResultsRatingService.buildEntrantsPerRound(
        playersRaw: <dynamic, dynamic>{
          'a': playerNode(uid: 'a', rounds: [round(hits: 30)]),
          'b': playerNode(uid: 'b', rounds: [round(hits: 0, dns: true)]),
        },
        event: stormputtEvent(),
      );

      expect(entrants, isEmpty);
    });
  });

  group('event guards', () {
    Map<dynamic, dynamic> twoPlayers() => <dynamic, dynamic>{
      'a': playerNode(uid: 'a', rounds: [round(hits: 30)]),
      'b': playerNode(uid: 'b', rounds: [round(hits: 22)]),
    };

    test('doubles events produce no entrant sets', () {
      expect(
        FieldResultsRatingService.buildEntrantsPerRound(
          playersRaw: twoPlayers(),
          event: stormputtEvent(playerMode: PlayerMode.doubles),
        ),
        isEmpty,
      );
    });

    test('bracket events produce no entrant sets', () {
      expect(
        FieldResultsRatingService.buildEntrantsPerRound(
          playersRaw: twoPlayers(),
          event: stormputtEvent(type: 'bracket'),
        ),
        isEmpty,
      );
    });

    test('the rating toggle gates the event, not the entrant set', () {
      // buildEntrantsPerRound answers "who played this round", a structural
      // question. applyForEvent owns the toggle, which it reads from the
      // database because the in-memory event can lag a just-saved edit.
      final disabled = stormputtEvent(ratingEnabled: false);
      expect(FieldResultsRatingService.isRatableStructure(disabled), isTrue);
      expect(FieldResultsRatingService.isRatableEvent(disabled), isFalse);
      expect(
        FieldResultsRatingService.buildEntrantsPerRound(
          playersRaw: twoPlayers(),
          event: disabled,
        ),
        isNotEmpty,
      );

      final enabled = stormputtEvent();
      expect(FieldResultsRatingService.isRatableEvent(enabled), isTrue);
    });

    test('structural guards reject doubles, brackets and cornhole', () {
      expect(
        FieldResultsRatingService.isRatableStructure(
          stormputtEvent(playerMode: PlayerMode.doubles),
        ),
        isFalse,
      );
      expect(
        FieldResultsRatingService.isRatableStructure(
          stormputtEvent(type: 'bracket'),
        ),
        isFalse,
      );
      expect(FieldResultsRatingService.isRatableStructure(null), isFalse);
      expect(
        FieldResultsRatingService.isRatableEvent(
          stormputtEvent(playerMode: PlayerMode.doubles),
        ),
        isFalse,
      );
    });

    test('cornhole is not a field format', () {
      expect(
        FieldResultsRatingService.isRatableFormat(EventFormat.cornhole),
        isFalse,
      );
      expect(
        FieldResultsRatingService.isRatableFormat(EventFormat.stormputt),
        isTrue,
      );
      expect(
        FieldResultsRatingService.isRatableFormat(EventFormat.stations),
        isTrue,
      );
    });
  });

  group('average distance', () {
    const double stormputtDistance =
        PlayerRatingConfig.ratingDistanceMetersStormputt;

    test('Stormputt always uses the configured mean', () {
      expect(
        FieldResultsRatingService.averageDistanceMeters(stormputtEvent()),
        stormputtDistance,
      );
      expect(
        FieldResultsRatingService.averageDistanceMeters(
          stormputtEvent(putts: 18),
        ),
        stormputtDistance,
      );
    });

    test('index maps to metres as index + 4, clamped to 4..15', () {
      expect(FieldResultsRatingService.distanceForIndex(0), 4.0);
      expect(FieldResultsRatingService.distanceForIndex(4), 8.0);
      expect(FieldResultsRatingService.distanceForIndex(11), 15.0);
      expect(FieldResultsRatingService.distanceForIndex(30), 15.0);
      expect(FieldResultsRatingService.distanceForIndex(-3), 4.0);
    });

    test('Stations weights each station distance by its putts', () {
      // 6 putts at 6 m (index 2) and 2 putts at 14 m (index 10).
      final event = stationsEvent(
        stations: const <StationDef>[
          StationDef(key: 's1', distanceIndex: 2, putts: 6),
          StationDef(key: 's2', distanceIndex: 10, putts: 2),
        ],
      );
      expect(
        FieldResultsRatingService.averageDistanceMeters(event),
        closeTo((6 * 6.0 + 2 * 14.0) / 8, 1e-12),
      );
    });

    test('a custom-distance station falls back to the Stormputt mean', () {
      final event = stationsEvent(
        stations: const <StationDef>[
          StationDef(key: 's1', distanceIndex: 4, putts: 4),
          StationDef(key: 's2', customDistance: 'behind the tree', putts: 4),
        ],
      );
      expect(
        FieldResultsRatingService.averageDistanceMeters(event),
        closeTo((4 * 8.0 + 4 * stormputtDistance) / 8, 1e-12),
      );
    });

    test('an undefined distance falls back to the Stormputt mean', () {
      final event = stationsEvent(
        stations: const <StationDef>[
          StationDef(key: 's1', distanceIndex: -1, putts: 3),
          StationDef(key: 's2', putts: 3),
        ],
      );
      expect(
        FieldResultsRatingService.averageDistanceMeters(event),
        closeTo(stormputtDistance, 1e-12),
      );
    });

    test('a round with its own format uses its own stations', () {
      final event = stationsEvent(
        stations: const <StationDef>[
          StationDef(key: 's1', distanceIndex: 6, putts: 5),
        ],
      );
      event.roundFormats = {
        0: event.formatConfig!.copyWith(
          stations: const <StationDef>[
            StationDef(key: 's1', distanceIndex: 1, putts: 3),
          ],
        ),
      };
      double at(int round) => FieldResultsRatingService.averageDistanceMeters(
        event,
        roundIndex: round,
      );
      expect(at(0), 5.0);
      expect(at(1), 10.0);
      expect(event.totalPuttsRequiredForRound(0), 3);
      expect(event.totalPuttsRequiredForRound(1), 5);
    });

    test('Stations with no configured stations falls back', () {
      expect(
        FieldResultsRatingService.averageDistanceMeters(
          stationsEvent(stations: const <StationDef>[]),
        ),
        stormputtDistance,
      );
    });
  });

  group('rating id', () {
    test('is namespaced per event and round', () {
      expect(
        FieldResultsRatingService.ratingIdFor(eventId: 'abc', roundIndex: 0),
        'event_abc_r0_field',
      );
      expect(
        FieldResultsRatingService.ratingIdFor(eventId: 'abc', roundIndex: 2),
        'event_abc_r2_field',
      );
    });

    test('sanitises characters Firebase keys cannot hold', () {
      expect(
        FieldResultsRatingService.ratingIdFor(
          eventId: '_leagues/l1/events/a.b',
          roundIndex: 1,
        ),
        'event__leagues_l1_events_a_b_r1_field',
      );
    });
  });

  group('results hash', () {
    FieldRatingEntry e(String uid, int score) =>
        FieldRatingEntry(uid: uid, score: score);

    String hash(
      List<FieldRatingEntry> entrants, {
      int putts = 36,
      double avgDistanceMeters = 7.5,
      String format = 'stormputt',
    }) {
      return FieldRatingService.resultsHash(
        entrants: entrants,
        putts: putts,
        avgDistanceMeters: avgDistanceMeters,
        format: format,
      );
    }

    test('is order independent', () {
      expect(
        hash(<FieldRatingEntry>[e('a', 30), e('b', 20)]),
        hash(<FieldRatingEntry>[e('b', 20), e('a', 30)]),
      );
    });

    test('changes when a score changes', () {
      expect(
        hash(<FieldRatingEntry>[e('a', 30), e('b', 20)]),
        isNot(hash(<FieldRatingEntry>[e('a', 29), e('b', 20)])),
      );
    });

    test('changes when the field changes', () {
      expect(
        hash(<FieldRatingEntry>[e('a', 30), e('b', 20)]),
        isNot(hash(<FieldRatingEntry>[e('a', 30), e('b', 20), e('c', 10)])),
      );
    });

    // Regression: the rating depends on the putt count and the average
    // distance too. Hashing scores alone let a TD reopen an event, edit the
    // Stormputt putts or the Stations setup, finish again, and keep ratings
    // computed from the configuration they had just replaced.
    test('changes when the putt count changes', () {
      expect(
        hash(<FieldRatingEntry>[e('a', 30), e('b', 20)], putts: 36),
        isNot(hash(<FieldRatingEntry>[e('a', 30), e('b', 20)], putts: 24)),
      );
    });

    test('changes when the average distance changes', () {
      expect(
        hash(<FieldRatingEntry>[
          e('a', 30),
          e('b', 20),
        ], avgDistanceMeters: 7.5),
        isNot(
          hash(<FieldRatingEntry>[
            e('a', 30),
            e('b', 20),
          ], avgDistanceMeters: 6.25),
        ),
      );
    });

    test('changes when the format changes', () {
      expect(
        hash(<FieldRatingEntry>[e('a', 30), e('b', 20)], format: 'stormputt'),
        isNot(
          hash(<FieldRatingEntry>[e('a', 30), e('b', 20)], format: 'stations'),
        ),
      );
    });

    test('identical inputs still hash the same, so a re-finish is a no-op', () {
      final List<FieldRatingEntry> entrants = <FieldRatingEntry>[
        e('a', 30),
        e('b', 20),
      ];
      final String first = hash(entrants, putts: 30, avgDistanceMeters: 8.125);
      final String again = hash(
        <FieldRatingEntry>[e('b', 20), e('a', 30)],
        putts: 30,
        avgDistanceMeters: 8.125,
      );
      expect(again, first);
      expect(
        FieldRatingClaimState.fromClaim(<dynamic, dynamic>{
          'status': 'applied',
          'resultsHash': first,
        }).isNoOpFor(again),
        isTrue,
      );
    });

    test('a configuration change reads as a correction, not a no-op', () {
      final List<FieldRatingEntry> entrants = <FieldRatingEntry>[
        e('a', 30),
        e('b', 20),
      ];
      final String stored = hash(entrants, putts: 36);
      final String edited = hash(entrants, putts: 24);
      final FieldRatingClaimState claim = FieldRatingClaimState.fromClaim(
        <dynamic, dynamic>{'status': 'applied', 'resultsHash': stored},
      );
      expect(claim.isNoOpFor(edited), isFalse);
      expect(claim.isCorrectionFor(edited), isTrue);
    });
  });

  group('reading the event node', () {
    // Regression: these used to be two reads of eventRef's children. While the
    // event listener is attached, a child read can come back holding the whole
    // event node, so the toggle arrived as a Map and every finish reported
    // "rating is off" for events that had it on.
    Map<dynamic, dynamic> eventNode({
      Object? ratingEnabled = true,
      Object? players,
    }) {
      return <dynamic, dynamic>{
        'id': 'e1',
        'title': 'Tuesday Night',
        'format': 'stormputt',
        'ratingEnabled': ?ratingEnabled,
        '_players': ?players,
      };
    }

    test('an enabled toggle reads as enabled', () {
      expect(
        FieldResultsRatingService.ratingEnabledFrom(
          eventNode(),
          fallback: false,
        ),
        isTrue,
      );
    });

    test('a disabled toggle reads as disabled', () {
      expect(
        FieldResultsRatingService.ratingEnabledFrom(
          eventNode(ratingEnabled: false),
          fallback: true,
        ),
        isFalse,
      );
    });

    test('a stringified flag still reads', () {
      expect(
        FieldResultsRatingService.ratingEnabledFrom(
          eventNode(ratingEnabled: 'true'),
          fallback: false,
        ),
        isTrue,
      );
    });

    test('an absent key is a genuine not-enabled, not the fallback', () {
      expect(
        FieldResultsRatingService.ratingEnabledFrom(
          eventNode(ratingEnabled: null),
          fallback: true,
        ),
        isFalse,
      );
    });

    test('only a failed read falls back to the in-memory value', () {
      expect(
        FieldResultsRatingService.ratingEnabledFrom(
          <dynamic, dynamic>{},
          fallback: true,
        ),
        isTrue,
      );
      expect(
        FieldResultsRatingService.ratingEnabledFrom(
          <dynamic, dynamic>{},
          fallback: false,
        ),
        isFalse,
      );
    });

    test('players come out of the same node', () {
      final players = FieldResultsRatingService.playersFrom(
        eventNode(
          players: <dynamic, dynamic>{
            'a': <dynamic, dynamic>{'uid': 'a'},
          },
        ),
      );
      expect(players, isNotNull);
      expect(players!.keys, <String>['a']);
    });

    test('a node with no players, or none left, yields null', () {
      expect(FieldResultsRatingService.playersFrom(eventNode()), isNull);
      expect(
        FieldResultsRatingService.playersFrom(
          eventNode(players: <dynamic, dynamic>{}),
        ),
        isNull,
      );
      expect(
        FieldResultsRatingService.playersFrom(eventNode(players: 'not a map')),
        isNull,
      );
    });
  });
}
