import 'dart:async';

import 'package:dgputt/models/league_models.dart';
import 'package:dgputt/providers/league/active_league/active_league_provider.dart';
import 'package:dgputt/providers/league/active_league/stats_comparison.dart';
import 'package:dgputt/providers/league/active_league/your_rounds_provider.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _League extends ChangeNotifier implements ActiveLeagueProvider {
  /// Holds a load back until completed.
  Completer<void>? gate;

  @override
  final LeagueInstance activeLeague = LeagueInstance()
    ..events = [
      LeagueEvent.fromJson({
        'id': 'e1',
        'format': 'stormputt',
        // Placings of finished events need Firebase.
        'finished': false,
        'date': '2026-12-01',
        '_players': {
          for (final String uid in ['me', 'kari'])
            uid: {
              // Its name is on the event, so nothing is looked up.
              'isDummy': true,
              'displayName': uid,
              'rounds': [
                for (int i = 0; i < 4; i++)
                  {
                    'hits': 6,
                    'putts': 12,
                    'hitsPerDst': [0, 1, 1, 1, 1, 1, 1],
                    'puttsPerDst': [0, 2, 2, 2, 2, 2, 2],
                  },
              ],
            },
        },
      }),
    ];

  @override
  Map<String, Object?> get eventMatches => const {};

  @override
  Future<void> ensureFullEventsLoaded() => gate?.future ?? Future.value();

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('a load cut short by another page runs again on return', () async {
    final league = _League();
    final stats = YourRoundsProvider(activeLeagueProvider: league, user: 'me')
      ..addListener(() {});
    addTearDown(stats.dispose);
    await pumpEventQueue();
    expect(stats.compareCandidates.map((c) => c.name), ['kari']);
    stats.setCompareChoice(const CompareChoice.player('kari'));

    final gate = league.gate = Completer<void>();
    stats.setFormatFilter(StatsFormatFilter.stormputt);
    stats.suspend();
    // Covered pages are rebuilt too, and each build suspends.
    stats.suspend();
    gate.complete();
    await pumpEventQueue();
    expect(stats.playedEvents, isNotEmpty, reason: 'still the old numbers');

    stats.resume();
    await pumpEventQueue();
    expect(stats.playedEvents, isEmpty, reason: 'only filled in Overall');
    expect(stats.comparison?.label, 'kari');
  });

  test('loaded waits for the load under way', () async {
    final league = _League();
    final stats = YourRoundsProvider(activeLeagueProvider: league, user: 'me')
      ..addListener(() {});
    addTearDown(stats.dispose);
    await stats.loaded();
    expect(stats.compareCandidates, isNotEmpty);

    final gate = league.gate = Completer<void>();
    stats.setFormatFilter(StatsFormatFilter.stormputt);
    bool done = false;
    final wait = stats.loaded().then((_) => done = true);
    await pumpEventQueue();
    expect(done, isFalse);
    gate.complete();
    await wait;
    expect(stats.playedEvents, isEmpty);
    expect(stats.compareCandidates, isNotEmpty);
  });
}
