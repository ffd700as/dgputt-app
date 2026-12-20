import 'package:dgputt/models/league_event_enums.dart';
import 'package:dgputt/services/league/bracket_progression_planner.dart';
import 'package:dgputt/utils/map_utils.dart';
import 'package:firebase_database/firebase_database.dart';

class BracketSyncService {
  const BracketSyncService();

  static const BracketProgressionPlanner _planner = BracketProgressionPlanner();

  /// Puts winners in their next match, and players in their match's group.
  ///
  /// Every phone following the event runs this on every change, so it only
  /// writes the slots that are wrong, each checked against the match as
  /// stored at that moment. It must never write the tree it read: scores
  /// entered since would be wiped.
  Future<void> syncProgressionFromMatches({
    required DatabaseReference eventRef,
    required EventFormat eventFormat,
    required String Function(Map<String, dynamic> playersMap, String? uid)
    displayNameForUid,
  }) async {
    final DataSnapshot matchesSnap = await eventRef.child('matches').get();
    final Map<int, Map<String, Map<String, dynamic>>> rounds =
        BracketProgressionPlanner.parse(matchesSnap.value);
    if (rounds.isEmpty) return;

    final Object? rawPlayers = (await eventRef.child('_players').get()).value;
    final Map<String, dynamic> playersMap = rawPlayers is Map
        ? convertKeysToStrings(rawPlayers)
        : <String, dynamic>{};

    // Also brings [rounds] up to date with the changes.
    final List<BracketSlotChange> changes = _planner.plan(
      rounds,
      displayNameForUid: (String uid) => displayNameForUid(playersMap, uid),
    );
    for (final BracketSlotChange change in changes) {
      await eventRef
          .child('matches/${change.roundIndex}/${change.matchKey}')
          .runTransaction((Object? stored) {
            // Null can just mean "not loaded here yet". Handing it back makes
            // the database answer with the real match and run this again.
            if (stored == null) return Transaction.success(null);
            if (stored is! Map) return Transaction.abort();
            final Map<String, dynamic>? updated = change.applyTo(
              convertKeysToStrings(stored),
            );
            return updated == null
                ? Transaction.abort()
                : Transaction.success(updated);
          }, applyLocally: false);
    }

    if (eventFormat == EventFormat.cornhole) return;
    final Map<String, Object?> groups = groupUpdates(rounds, playersMap);
    if (groups.isNotEmpty) await eventRef.update(groups);
  }

  /// Each player's group is their match's number in the round, 0 for players
  /// without a match. Holds only the groups that differ from the stored ones.
  static Map<String, Object?> groupUpdates(
    Map<int, Map<String, Map<String, dynamic>>> rounds,
    Map<String, dynamic> playersMap,
  ) {
    final Map<String, Object?> updates = <String, Object?>{};
    for (final int r in rounds.keys) {
      final Map<String, int> groupOf = <String, int>{
        for (final String uid in playersMap.keys) uid: 0,
      };
      int number = 0;
      for (final Map<String, dynamic> match in rounds[r]!.values) {
        number++;
        for (final Object? side in [match['player1'], match['player2']]) {
          for (final String uid in _uidsOf(side)) {
            // A doubles side's own uid is the pair's, not a player's.
            if (groupOf.containsKey(uid)) groupOf[uid] = number;
          }
        }
      }
      for (final MapEntry<String, int> e in groupOf.entries) {
        if (_storedGroup(playersMap[e.key], r) == e.value) continue;
        updates['_players/${e.key}/rounds/$r/group'] = e.value;
      }
    }
    return updates;
  }

  static Set<String> _uidsOf(Object? side) {
    if (side is! Map) return const <String>{};
    final Object? members = side['members'];
    return <String>{
      side['uid']?.toString() ?? '',
      if (members is List)
        for (final Map<dynamic, dynamic> m in members.whereType<Map>())
          m['uid']?.toString() ?? '',
    }..removeAll(const <String>{'', 'BYE'});
  }

  static int _storedGroup(Object? player, int roundIndex) {
    final Object? rounds = player is Map ? player['rounds'] : null;
    final Object? round = switch (rounds) {
      final List<dynamic> l => roundIndex < l.length ? l[roundIndex] : null,
      final Map<dynamic, dynamic> m => m['$roundIndex'] ?? m[roundIndex],
      _ => null,
    };
    return round is Map ? (round['group'] as num?)?.toInt() ?? 0 : 0;
  }
}
