import 'package:dgputt/models/league_event_enums.dart';
import 'package:dgputt/models/league_models.dart';

/// Decides whether a player may enter scores while an event uses groups.
///
/// Group `0` (or no group) is where every player starts, so it is never a
/// group of its own: it means "not assigned yet". A player who joins after
/// the TD has drawn groups lands there, and must wait to be placed in a real
/// group before scoring, or their score would be entered outside any card.
class ScoreEntryGateService {
  const ScoreEntryGateService();

  /// True when groups decide who scores together in [roundIndex].
  ///
  /// Flex events with grouping have players join a group themselves, so
  /// groups are on from the start. Classic and team events have the TD draw
  /// groups, so they only count as on once a player holds a real group that
  /// round; until then everyone scores without one, as before. Bracket and
  /// Cornhole events pair players through matches, never through groups.
  bool groupsActiveForRound({
    required EventType eventType,
    required EventFormat eventFormat,
    required bool allowsGrouping,
    required List<LeaguePlayer> players,
    required int roundIndex,
  }) {
    if (!allowsGrouping) return false;
    if (eventType == EventType.bracket) return false;
    if (eventFormat == EventFormat.cornhole) return false;
    if (eventType == EventType.flex) return true;
    return players.any((p) => isAssignedToGroup(p, roundIndex));
  }

  /// True when [player] holds a real (non-zero) group in [roundIndex].
  bool isAssignedToGroup(LeaguePlayer player, int roundIndex) {
    final rounds = player.rounds;
    if (rounds == null || roundIndex < 0 || roundIndex >= rounds.length) {
      return false;
    }
    final int? group = rounds[roundIndex].group;
    return group != null && group > 0;
  }

  /// True when [player] must wait for a group before entering scores.
  bool isWaitingForGroup({
    required EventType eventType,
    required EventFormat eventFormat,
    required bool allowsGrouping,
    required List<LeaguePlayer> players,
    required LeaguePlayer player,
    required int roundIndex,
  }) {
    final bool active = groupsActiveForRound(
      eventType: eventType,
      eventFormat: eventFormat,
      allowsGrouping: allowsGrouping,
      players: players,
      roundIndex: roundIndex,
    );
    return active && !isAssignedToGroup(player, roundIndex);
  }
}
