import 'package:dgputt/models/league_event_enums.dart';
import 'package:dgputt/models/league_models.dart';
import 'package:dgputt/models/round.dart';
import 'package:dgputt/services/league/score_entry_gate_service.dart';
import 'package:flutter_test/flutter_test.dart';

LeaguePlayer _player(String uid, List<int?> groups) {
  return LeaguePlayer(
    uid: uid,
    rounds: groups.map((g) => Round(group: g)).toList(),
  );
}

void main() {
  const gate = ScoreEntryGateService();

  bool waiting({
    EventType type = EventType.classic,
    EventFormat format = EventFormat.stormputt,
    bool allowsGrouping = true,
    required List<LeaguePlayer> players,
    required LeaguePlayer player,
    int roundIndex = 0,
  }) {
    return gate.isWaitingForGroup(
      eventType: type,
      eventFormat: format,
      allowsGrouping: allowsGrouping,
      players: players,
      player: player,
      roundIndex: roundIndex,
    );
  }

  group('classic event with groups drawn', () {
    final a = _player('a', [1]);
    final b = _player('b', [2]);
    final late = _player('late', [0]);
    final players = [a, b, late];

    test('unassigned late joiner is blocked', () {
      expect(waiting(players: players, player: late), isTrue);
    });

    test('null group counts as unassigned', () {
      final nullGroup = _player('n', [null]);
      expect(waiting(players: [a, nullGroup], player: nullGroup), isTrue);
    });

    test('player without a round for this index is blocked', () {
      final noRounds = LeaguePlayer(uid: 'x');
      expect(waiting(players: [a, noRounds], player: noRounds), isTrue);
    });

    test('assigned player is allowed', () {
      expect(waiting(players: players, player: a), isFalse);
      expect(waiting(players: players, player: b), isFalse);
    });

    test('late joiner is allowed once moved into a group', () {
      final moved = _player('late', [2]);
      expect(waiting(players: [a, b, moved], player: moved), isFalse);
    });

    test('groups are judged per round', () {
      final p1 = _player('p1', [1, 0]);
      final p2 = _player('p2', [1, 0]);
      expect(
        waiting(players: [p1, p2], player: p1, roundIndex: 1),
        isFalse,
        reason: 'no groups drawn for round 2 yet',
      );
    });
  });

  group('events without groups', () {
    test('classic with no groups drawn lets everyone score', () {
      final p1 = _player('p1', [0]);
      final p2 = _player('p2', [0]);
      expect(waiting(players: [p1, p2], player: p1), isFalse);
      expect(
        gate.groupsActiveForRound(
          eventType: EventType.classic,
          eventFormat: EventFormat.stormputt,
          allowsGrouping: true,
          players: [p1, p2],
          roundIndex: 0,
        ),
        isFalse,
      );
    });

    test('grouping turned off lets everyone score', () {
      final a = _player('a', [1]);
      final late = _player('late', [0]);
      expect(
        waiting(allowsGrouping: false, players: [a, late], player: late),
        isFalse,
      );
    });

    test('bracket events are never gated by groups', () {
      final a = _player('a', [1]);
      final late = _player('late', [0]);
      expect(
        waiting(type: EventType.bracket, players: [a, late], player: late),
        isFalse,
      );
    });

    test('cornhole events are never gated by groups', () {
      final a = _player('a', [1]);
      final late = _player('late', [0]);
      expect(
        waiting(format: EventFormat.cornhole, players: [a, late], player: late),
        isFalse,
      );
    });
  });

  group('flex event with grouping', () {
    test('ungrouped player is blocked even before anyone joins a group', () {
      final p1 = _player('p1', [0]);
      expect(waiting(type: EventType.flex, players: [p1], player: p1), isTrue);
    });

    test('grouped player is allowed', () {
      final p1 = _player('p1', [3]);
      expect(waiting(type: EventType.flex, players: [p1], player: p1), isFalse);
    });
  });
}
