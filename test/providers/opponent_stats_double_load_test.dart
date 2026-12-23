import 'package:dgputt/models/league_event_enums.dart';
import 'package:dgputt/models/league_models.dart';
import 'package:dgputt/providers/league/active_league/active_league_provider.dart';
import 'package:dgputt/providers/league/active_league/opponent_stats_provider.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/fake_event_database.dart';

class _League extends ChangeNotifier implements ActiveLeagueProvider {
  @override
  final LeagueInstance activeLeague = LeagueInstance(
    id: 'l',
    events: [
      for (final String id in ['e1', 'e2'])
        LeagueEvent(
          id: id,
          format: EventFormat.cornhole,
          finished: true,
          players: {
            for (final String uid in ['me', 'you'])
              uid: {'isDummy': true, 'displayName': uid},
          },
        ),
    ],
  );

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      invocation.memberName == #ensureFullEventsLoaded
      ? Future<void>.value()
      : null;
}

void main() {
  late OpponentStatsProvider stats;

  setUp(() {
    final FakeEventDatabase db = FakeEventDatabase();
    for (final String id in ['e1', 'e2']) {
      db.write('_leagues/l/events/$id/matches/0/m', {
        'player1': {
          'uid': 'me',
          'score': 21,
          'sequences': [2, 1, 2],
        },
        'player2': {
          'uid': 'you',
          'score': 9,
          'sequences': [1, 0, 1],
        },
      });
    }
    stats = OpponentStatsProvider(
      activeLeagueProvider: _League(),
      database: db.ref,
    )..addListener(() {});
  });

  Future<void> load() => stats.loadCornholeOpponentStatsAllEvents(meUid: 'me');

  void expectCountedOnce() {
    expect(stats.cornholePuttsPerDst.reduce((a, b) => a + b), 12);
    expect(stats.cornholeHitsPerDst.reduce((a, b) => a + b), 10);
    expect(stats.cornholePuttsPerSeq, [4, 4, 4]);
    expect(stats.cornholeHitsPerSeq, [4, 2, 4]);
    expect(stats.rows.single.games, 2);
    expect(stats.players['you']!.puttsPerSeq, [4, 4, 4]);
    expect(stats.isLoading, isFalse);
  }

  test('one load', () async {
    await load();
    expectCountedOnce();
  });

  test('loads on top of each other count every putt once', () async {
    await Future.wait([load(), load(), load()]);
    expectCountedOnce();
  });

  // Another load can start at any point in the first one, so try them all.
  for (int steps = 0; steps < 30; steps++) {
    test('a second load after $steps steps counts once', () async {
      final Future<void> first = load();
      for (int i = 0; i < steps; i++) {
        await Future<void>.microtask(() {});
      }
      await Future.wait([first, load()]);
      expectCountedOnce();
    });

    test('leaving and coming back after $steps steps counts once', () async {
      final Future<void> first = load();
      for (int i = 0; i < steps; i++) {
        await Future<void>.microtask(() {});
      }
      stats
        ..suspend()
        ..resume(meUid: 'me');
      await first;
      await pumpEventQueue();
      expectCountedOnce();
    });
  }
}
