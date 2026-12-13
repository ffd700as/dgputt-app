import 'package:dgputt/models/league_event_enums.dart';
import 'package:dgputt/models/league_models.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic> eventJson({
  required String format,
  required String playerMode,
  String? doublesPairingMode,
}) {
  return <String, dynamic>{
    'id': 'e1',
    'title': 'Thursday night',
    'format': format,
    'type': 'classic',
    'playerMode': playerMode,
    if (doublesPairingMode != null) 'doublesPairingMode': doublesPairingMode,
  };
}

void main() {
  group('what a doubles event says it is', () {
    test('a floating-teams event is doubles, like any other doubles event', () {
      final LeagueEvent event = LeagueEvent.fromJson(
        eventJson(
          format: 'cornhole',
          playerMode: 'doubles',
          doublesPairingMode: 'float',
        ),
      );

      // This is what the league leaderboard's format filter reads, so a float
      // event belongs under Cornhole Doubles and never under Cornhole.
      expect(event.playerMode, PlayerMode.doubles);
      expect(event.isDoubles, isTrue);
      expect(event.doublesPairingMode, DoublesPairingMode.float);
      expect(event.isFloatingTeams, isTrue);
    });

    test('fixed-team doubles is not floating', () {
      for (final String mode in const <String>['manual', 'random']) {
        final LeagueEvent event = LeagueEvent.fromJson(
          eventJson(
            format: 'cornhole',
            playerMode: 'doubles',
            doublesPairingMode: mode,
          ),
        );
        expect(event.isDoubles, isTrue, reason: mode);
        expect(event.isFloatingTeams, isFalse, reason: mode);
      }
    });

    test('singles is neither, whatever pairing mode was left behind', () {
      final LeagueEvent event = LeagueEvent.fromJson(
        eventJson(
          format: 'cornhole',
          playerMode: 'singles',
          doublesPairingMode: 'float',
        ),
      );

      expect(event.isDoubles, isFalse);
      expect(event.isFloatingTeams, isFalse);
    });

    test('float outside cornhole is not treated as floating', () {
      final LeagueEvent event = LeagueEvent.fromJson(
        eventJson(
          format: 'stations',
          playerMode: 'doubles',
          doublesPairingMode: 'float',
        ),
      );

      expect(event.isDoubles, isTrue);
      expect(event.isFloatingTeams, isFalse);
    });

    test('a written event reads back with its pairing mode intact', () {
      final LeagueEvent event = LeagueEvent(
        title: 'Thursday night',
        format: EventFormat.cornhole,
        playerMode: PlayerMode.doubles,
        doublesPairingMode: DoublesPairingMode.float,
      );

      final LeagueEvent reloaded = LeagueEvent.fromJson(event.toJson());

      expect(reloaded.playerMode, PlayerMode.doubles);
      expect(reloaded.isFloatingTeams, isTrue);
    });
  });
}
