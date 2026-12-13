import 'package:dgputt/models/league_event_enums.dart';
import 'package:dgputt/models/league_models.dart';
import 'package:dgputt/providers/league/active_league/leaderboard_provider.dart';
import 'package:flutter_test/flutter_test.dart';

LeagueEvent event({
  EventFormat format = EventFormat.cornhole,
  PlayerMode playerMode = PlayerMode.singles,
  bool countsInAllFormats = true,
}) {
  return LeagueEvent(
    title: 'Thursday night',
    format: format,
    playerMode: playerMode,
    countsInAllFormats: countsInAllFormats,
  );
}

void main() {
  group('which events a leaderboard filter takes', () {
    test('no filter is the combined table across every format', () {
      expect(LeaderboardProvider.matchesFormatFilter(event(), null), isTrue);
      expect(
        LeaderboardProvider.matchesFormatFilter(
          event(format: EventFormat.stations),
          null,
        ),
        isTrue,
      );
    });

    test(
      'an event kept out of All formats is left out of the combined table',
      () {
        expect(
          LeaderboardProvider.matchesFormatFilter(
            event(countsInAllFormats: false),
            null,
          ),
          isFalse,
        );
      },
    );

    test('it still counts on its own format, which is the point', () {
      final LeagueEvent e = event(countsInAllFormats: false);

      expect(
        LeaderboardProvider.matchesFormatFilter(
          e,
          LeaderboardFormatFilter.cornhole,
        ),
        isTrue,
      );
      expect(
        LeaderboardProvider.matchesFormatFilter(
          e,
          LeaderboardFormatFilter.stormputt,
        ),
        isFalse,
      );
    });

    test('doubles and singles stay separate buckets', () {
      final LeagueEvent doubles = event(playerMode: PlayerMode.doubles);

      expect(
        LeaderboardProvider.matchesFormatFilter(
          doubles,
          LeaderboardFormatFilter.cornholeDoubles,
        ),
        isTrue,
      );
      expect(
        LeaderboardProvider.matchesFormatFilter(
          doubles,
          LeaderboardFormatFilter.cornhole,
        ),
        isFalse,
      );
    });

    test('an event that predates the setting still counts everywhere', () {
      final LeagueEvent legacy = LeagueEvent.fromJson(<String, dynamic>{
        'title': 'Old one',
        'format': 'cornhole',
        'playerMode': 'singles',
      });

      expect(legacy.countsInAllFormats, isTrue);
      expect(LeaderboardProvider.matchesFormatFilter(legacy, null), isTrue);
    });

    test('the setting survives a write and a read', () {
      final LeagueEvent e = event(countsInAllFormats: false);
      final LeagueEvent reloaded = LeagueEvent.fromJson(e.toJson());

      expect(reloaded.countsInAllFormats, isFalse);
      expect(LeaderboardProvider.matchesFormatFilter(reloaded, null), isFalse);
    });
  });
}
