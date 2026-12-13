import 'package:dgputt/models/cornhole_models.dart';
import 'package:dgputt/models/league_event_enums.dart';
import 'package:dgputt/models/round_timer.dart';
import 'package:dgputt/services/league/league_event_td_summary_service.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic> _side(String uid, {List<int>? putts}) => {
  'uid': uid,
  'displayName': uid,
  if (putts != null) 'puttsPerSequence': putts,
  'members': [
    {
      'uid': uid,
      'displayName': uid,
      if (putts != null) 'puttsPerSequence': putts,
    },
  ],
};

CornholeMatch _match(Map<String, dynamic> a, Map<String, dynamic> b) =>
    CornholeMatch(player1: a, player2: b, finished: true, started: true);

void main() {
  group('classic event', () {
    test('counts players and putts per round and in total', () {
      final summary = LeagueEventTdSummaryService.build(
        format: EventFormat.stations,
        type: EventType.classic,
        rated: true,
        roundCount: 2,
        players: {
          'a': {
            'uid': 'a',
            'rounds': [
              {'putts': 7, 'finished': true},
              {'putts': 9, 'finished': true},
            ],
          },
          'b': {
            'uid': 'b',
            'rounds': [
              {'putts': 6, 'finished': true},
            ],
          },
        },
        roundTimers: {
          0: const RoundTimer(elapsedMs: 60000, ended: true),
          1: const RoundTimer(elapsedMs: 90000, ended: true),
        },
      );

      expect(summary.rounds.length, 2);
      expect(summary.rounds[0].players, 2);
      expect(summary.rounds[0].putts, 13);
      expect(summary.rounds[0].playTime, const Duration(seconds: 60));
      expect(summary.rounds[1].players, 1);
      expect(summary.rounds[1].putts, 9);
      expect(summary.totalPlayers, 2);
      expect(summary.totalPutts, 22);
      expect(summary.totalPlayTime, const Duration(seconds: 150));
      expect(summary.playTimeIsPartial, isFalse);
      expect(summary.rated, isTrue);
    });

    test('keeps round indexes when RTDB returns gaps or a map', () {
      final summary = LeagueEventTdSummaryService.build(
        format: EventFormat.stormputt,
        type: EventType.classic,
        roundCount: 2,
        players: {
          'late': {
            'uid': 'late',
            'rounds': [
              null,
              {'putts': 18, 'finished': true},
            ],
          },
          'mapped': {
            'uid': 'mapped',
            'rounds': {
              '1': {'putts': 36, 'finished': true},
            },
          },
        },
      );

      expect(summary.rounds[0].players, 0);
      expect(summary.rounds[1].players, 2);
      expect(summary.rounds[1].putts, 54);
    });

    test('skips DNS and unplayed rounds, sums sequences without putts', () {
      final summary = LeagueEventTdSummaryService.build(
        format: EventFormat.stations,
        type: EventType.classic,
        roundCount: 1,
        players: {
          'dns': {
            'rounds': [
              {'putts': 5, 'dns': true},
            ],
          },
          'empty': {
            'rounds': [
              {'putts': 0, 'finished': false},
            ],
          },
          'seq': {
            'rounds': [
              {
                'finished': true,
                'puttsPerSequence': [3, 4],
                'tieBreakPuttsPerSequence': [1],
              },
            ],
          },
        },
      );

      expect(summary.rounds.single.players, 1);
      expect(summary.rounds.single.putts, 8);
      expect(summary.totalPlayers, 1);
    });
  });

  group('play time', () {
    test('is null for rounds with no stopped timer, and total is partial', () {
      final summary = LeagueEventTdSummaryService.build(
        format: EventFormat.stations,
        type: EventType.classic,
        roundCount: 3,
        roundTimers: {
          0: const RoundTimer(elapsedMs: 30000, ended: true),
          1: const RoundTimer(elapsedMs: 5000, runningSince: 123),
          // Round 2 has no timer at all.
        },
      );

      expect(summary.rounds[0].playTime, const Duration(seconds: 30));
      expect(summary.rounds[1].playTime, isNull);
      expect(summary.rounds[2].playTime, isNull);
      expect(summary.totalPlayTime, const Duration(seconds: 30));
      expect(summary.timedRounds, 1);
      expect(summary.playTimeIsPartial, isTrue);
    });

    test('total is null when no round has a time', () {
      final summary = LeagueEventTdSummaryService.build(
        format: EventFormat.stations,
        type: EventType.classic,
        roundCount: 2,
        roundTimers: {0: const RoundTimer()},
      );

      expect(summary.totalPlayTime, isNull);
      expect(summary.playTimeIsPartial, isFalse);
    });
  });

  group('bracket event', () {
    test('reads rounds and putts from matches, ignoring byes', () {
      final summary = LeagueEventTdSummaryService.build(
        format: EventFormat.stations,
        type: EventType.bracket,
        // Brackets store rounds: 1 regardless of how many rounds ran.
        roundCount: 1,
        matchesPerRound: {
          0: [
            _match(_side('a'), _side('BYE')),
            _match(_side('b', putts: [3, 4]), _side('c', putts: [3, 4])),
          ],
          1: [
            _match(_side('a', putts: [2, 2]), _side('b', putts: [2, 2])),
          ],
        },
        roundTimers: {1: const RoundTimer(elapsedMs: 20000, ended: true)},
      );

      expect(summary.rounds.length, 2);
      expect(summary.rounds[0].players, 2);
      expect(summary.rounds[0].putts, 14);
      expect(summary.rounds[0].playTime, isNull);
      expect(summary.rounds[1].players, 2);
      expect(summary.rounds[1].putts, 8);
      expect(summary.rounds[1].playTime, const Duration(seconds: 20));
      expect(summary.totalPlayers, 3);
      expect(summary.totalPutts, 22);
      expect(summary.playTimeIsPartial, isTrue);
    });

    test('doubles sides sum each member and count each player', () {
      final summary = LeagueEventTdSummaryService.build(
        format: EventFormat.stormputt,
        type: EventType.bracket,
        playerMode: PlayerMode.doubles,
        roundCount: 1,
        matchesPerRound: {
          0: [
            _match(
              {
                'uid': 'pairA',
                'puttsPerSequence': [99],
                'members': [
                  {
                    'uid': 'a1',
                    'puttsPerSequence': [2, 2],
                  },
                  {
                    'uid': 'a2',
                    'puttsPerSequence': [2],
                  },
                ],
              },
              {
                'uid': 'pairB',
                'members': [
                  {
                    'uid': 'b1',
                    'puttsPerSequence': [1],
                  },
                  {
                    'uid': 'b2',
                    'puttsPerSequence': [1],
                  },
                ],
              },
            ),
          ],
        },
      );

      expect(summary.rounds.single.players, 4);
      expect(summary.rounds.single.putts, 8);
    });
  });

  test('cornhole has no putts to report', () {
    final summary = LeagueEventTdSummaryService.build(
      format: EventFormat.cornhole,
      type: EventType.classic,
      roundCount: 2,
      matchesPerRound: {
        0: [_match(_side('a'), _side('b'))],
      },
    );

    expect(summary.rounds.length, 2);
    expect(summary.rounds[0].players, 2);
    expect(summary.rounds[0].putts, isNull);
    expect(summary.rounds[1].players, 0);
    expect(summary.totalPutts, isNull);
  });
}
