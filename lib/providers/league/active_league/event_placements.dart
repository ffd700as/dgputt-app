import 'package:dgputt/models/league_event_enums.dart';
import 'package:dgputt/models/league_models.dart';
import 'package:dgputt/models/round.dart';
import 'package:dgputt/providers/league_event_provider.dart';
import 'package:dgputt/services/league/player_copy_service.dart';

/// Where a player finished in an event, ranked the way its results are.
class EventPlacements {
  const EventPlacements._();

  /// 1 is the winner; null when [uid] has no place. In doubles it is the
  /// team's. [matches] is the event's raw `matches` node.
  static int? placeOf(
    String uid, {
    required LeagueEvent event,
    required Object? matches,
  }) {
    final Map<String, dynamic> players = event.players ?? const {};
    if (event.format != EventFormat.cornhole &&
        event.eventType != EventType.bracket) {
      return _fromRounds(uid, event);
    }
    final Map<String, int> places = PlayerCopyService.placementsFor(
      eventData: <String, dynamic>{
        'type': event.type,
        'format': event.format?.name,
        'playerMode': event.playerMode.name,
        'doublesPairingMode': event.doublesPairingMode.name,
        'matches': matches,
      },
      playersRaw: players,
    );
    // A doubles bracket lists the teams, not their members.
    final Object? team = switch (players[uid]) {
      {'pairId': final Object id} => id,
      _ => null,
    };
    return places[uid] ?? places['$team'];
  }

  /// StormPutt and Stations. The event provider knows how each kind of round
  /// ranks (points, time, target ...), so it does the ranking here too.
  static int? _fromRounds(String uid, LeagueEvent event) {
    final List<LeaguePlayer> players = [
      for (final MapEntry<String, dynamic> e in event.players!.entries)
        if (e.value is Map)
          LeaguePlayer.fromJson({
            ...Map<String, dynamic>.from(e.value as Map),
            'uid': e.key,
          }),
    ];
    final LeagueEventProvider ranking = LeagueEventProvider()
      ..eventFormat = event.format ?? EventFormat.stormputt
      ..eventType = event.eventType
      ..playerMode = event.playerMode
      ..activeEvent = event
      ..players = players;
    try {
      final Map<String, int> score = <String, int>{};
      final Map<String, int> size = <String, int>{};
      String? mine;
      for (final LeaguePlayer p in players) {
        final String pair = p.pairId ?? '';
        final String entrant = pair.isEmpty ? 'solo:${p.uid}' : pair;
        if (p.uid == uid) mine = entrant;
        size[entrant] = (size[entrant] ?? 0) + 1;
        score[entrant] =
            (score[entrant] ?? 0) +
            (p.rounds ?? const <Round>[]).fold<int>(
              0,
              (sum, r) => sum + ranking.roundRankValue(r),
            );
      }
      if (mine == null) return null;
      // A one-player team counts double, as in the results.
      int total(String entrant) =>
          score[entrant]! * (event.isDoubles && size[entrant] == 1 ? 2 : 1);
      final int own = total(mine);
      return 1 + score.keys.where((e) => total(e) > own).length;
    } finally {
      ranking.dispose();
    }
  }
}
