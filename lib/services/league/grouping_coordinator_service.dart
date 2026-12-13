import 'package:dgputt/models/league_event_enums.dart';
import 'package:dgputt/models/league_models.dart';
import 'package:dgputt/models/round.dart';
import 'package:dgputt/services/league/grouping_service.dart';
import 'package:firebase_database/firebase_database.dart';

class GroupingCoordinatorService {
  bool groupsReady({
    required List<LeaguePlayer> checkedInPlayers,
    required int roundIndex,
  }) {
    if (checkedInPlayers.isEmpty) {
      return false;
    }
    return checkedInPlayers.every(
      (player) =>
          player.rounds != null &&
          player.rounds!.length > roundIndex &&
          player.rounds![roundIndex].group != null &&
          player.rounds![roundIndex].group! > 0,
    );
  }

  bool hasUngroupedPlayers({
    required bool allowsGrouping,
    required List<LeaguePlayer> checkedInPlayers,
    required int roundIndex,
  }) {
    if (!allowsGrouping) return false;
    for (final LeaguePlayer player in checkedInPlayers) {
      final List<Round>? roundsList = player.rounds;
      if (roundsList == null || roundsList.length <= roundIndex) continue;
      final int group = roundsList[roundIndex].group ?? 0;
      if (group <= 0) return true;
    }
    return false;
  }

  Future<bool> autoFillGroups({
    required DatabaseReference eventRef,
    required List<LeaguePlayer> checkedInPlayers,
    required int roundIndex,
    required int rounds,
    required bool allowsGrouping,
    required EventType eventType,
    required bool isDoubles,
    required int maxGroupSize,
  }) async {
    final Map<int, int> groupSizes = <int, int>{};
    final Map<String, Object?> updates = <String, Object?>{};

    void queueGroupUpdates(LeaguePlayer player, int groupNo) {
      final String? uidLocal = player.uid;
      if (uidLocal == null) return;
      updates['_players/$uidLocal/rounds/$roundIndex/group'] = groupNo;
      if (!(allowsGrouping && eventType == EventType.flex)) return;
      final List<Round>? rs = player.rounds;
      for (int r = 0; r < rounds; r++) {
        if (r == roundIndex) continue;
        final int? existing = (rs != null && r < rs.length)
            ? rs[r].group
            : null;
        if (existing == groupNo) continue;
        updates['_players/$uidLocal/rounds/$r/group'] = groupNo;
      }
    }

    if (isDoubles && eventType == EventType.flex) {
      final Map<String, List<LeaguePlayer>> teams =
          <String, List<LeaguePlayer>>{};
      for (final LeaguePlayer player in checkedInPlayers) {
        if (player.uid == null) continue;
        final String key = (player.pairId != null && player.pairId!.isNotEmpty)
            ? player.pairId!
            : player.uid!;
        teams.putIfAbsent(key, () => <LeaguePlayer>[]).add(player);
      }

      final List<List<LeaguePlayer>> unassignedTeams = <List<LeaguePlayer>>[];
      for (final List<LeaguePlayer> team in teams.values) {
        final Map<int, int> assignedCounts = <int, int>{};
        final Map<String, int> memberGroupByUid = <String, int>{};
        for (final LeaguePlayer member in team) {
          final String? uid = member.uid;
          if (uid == null || uid.isEmpty) continue;
          final List<Round>? roundsList = member.rounds;
          if (roundsList == null || roundsList.length <= roundIndex) continue;
          final int group = roundsList[roundIndex].group ?? 0;
          memberGroupByUid[uid] = group;
          if (group > 0) {
            assignedCounts[group] = (assignedCounts[group] ?? 0) + 1;
            groupSizes[group] = (groupSizes[group] ?? 0) + 1;
          }
        }

        if (assignedCounts.isEmpty) {
          unassignedTeams.add(team);
          continue;
        }

        final List<MapEntry<int, int>> rankedAssigned =
            assignedCounts.entries.toList()..sort((a, b) {
              if (a.value != b.value) return b.value.compareTo(a.value);
              return a.key.compareTo(b.key);
            });
        final int targetGroup = rankedAssigned.first.key;

        for (final LeaguePlayer member in team) {
          final String? uid = member.uid;
          if (uid == null || uid.isEmpty) continue;
          final int currentGroup = memberGroupByUid[uid] ?? 0;
          if (currentGroup == targetGroup) continue;
          queueGroupUpdates(member, targetGroup);

          if (currentGroup > 0) {
            groupSizes[currentGroup] = (groupSizes[currentGroup] ?? 0) - 1;
            if ((groupSizes[currentGroup] ?? 0) <= 0) {
              groupSizes.remove(currentGroup);
            }
          }
          groupSizes[targetGroup] = (groupSizes[targetGroup] ?? 0) + 1;
        }
      }
      if (unassignedTeams.isEmpty) return false;

      int nextGroupNo = groupSizes.isEmpty
          ? 1
          : groupSizes.keys.reduce((a, b) => a > b ? a : b) + 1;

      for (final List<LeaguePlayer> team in unassignedTeams) {
        final int teamSize = team.length;
        int? targetGroup;
        final List<MapEntry<int, int>> candidates =
            groupSizes.entries
                .where((entry) => (entry.value + teamSize) <= maxGroupSize)
                .toList()
              ..sort((a, b) => a.value.compareTo(b.value));
        if (candidates.isNotEmpty) {
          targetGroup = candidates.first.key;
        } else {
          targetGroup = nextGroupNo++;
          groupSizes[targetGroup] = 0;
        }

        for (final LeaguePlayer member in team) {
          queueGroupUpdates(member, targetGroup);
        }
        groupSizes[targetGroup] = (groupSizes[targetGroup] ?? 0) + teamSize;
      }
    } else {
      final List<LeaguePlayer> unassigned = <LeaguePlayer>[];
      for (final LeaguePlayer player in checkedInPlayers) {
        if (player.uid == null) continue;
        final List<Round>? roundsList = player.rounds;
        if (roundsList == null || roundsList.length <= roundIndex) continue;
        final int group = roundsList[roundIndex].group ?? 0;
        if (group <= 0) {
          unassigned.add(player);
        } else {
          groupSizes[group] = (groupSizes[group] ?? 0) + 1;
        }
      }
      if (unassigned.isEmpty) return false;

      int nextGroupNo = groupSizes.isEmpty
          ? 1
          : groupSizes.keys.reduce((a, b) => a > b ? a : b) + 1;

      for (final LeaguePlayer player in unassigned) {
        int? targetGroup;
        final List<MapEntry<int, int>> candidates =
            groupSizes.entries
                .where((entry) => entry.value < maxGroupSize)
                .toList()
              ..sort((a, b) => a.value.compareTo(b.value));
        if (candidates.isNotEmpty) {
          targetGroup = candidates.first.key;
        } else {
          targetGroup = nextGroupNo++;
          groupSizes[targetGroup] = 0;
        }

        queueGroupUpdates(player, targetGroup);
        groupSizes[targetGroup] = (groupSizes[targetGroup] ?? 0) + 1;
      }
    }

    if (updates.isEmpty) return false;
    await eventRef.update(updates);
    return true;
  }

  Future<List<int>> generateGroups({
    required DatabaseReference eventRef,
    required List<LeaguePlayer> checkedInPlayers,
    required List<LeaguePlayer> players,
    required bool isDoubles,
    required int totalPlayers,
    required int fullGroups,
    required int remainingPlayers,
    required int totalGroups,
    required int playersPerGroup,
    required int round,
    required String generatingType,
    List<LeaguePlayer>? groupPlayers,
  }) async {
    final GroupingService service = GroupingService(eventRef: eventRef);
    List<int>? preservedGroupNumbers;
    if (generatingType == 'Same' && round > 0) {
      preservedGroupNumbers = service.initializeGroupNumbers(
        checkedInPlayers,
        round - 1,
      );
    }

    final List<LeaguePlayer> roster = groupPlayers ?? checkedInPlayers;
    final Map<String, List<String>>? pairMembers = isDoubles
        ? _pairMembersMap(checkedInPlayers)
        : null;

    await service.generateGroups(
      checkedInPlayers: roster,
      totalPlayers: totalPlayers,
      fullGroups: fullGroups,
      remainingPlayers: remainingPlayers,
      totalGroups: totalGroups,
      playersPerGroup: playersPerGroup,
      round: round,
      generatingType: generatingType,
      pairMembers: pairMembers,
    );

    if (isDoubles) {
      await enforcePairGroups(
        eventRef: eventRef,
        players: players,
        roundIndex: round,
      );
    }

    if (preservedGroupNumbers != null && preservedGroupNumbers.isNotEmpty) {
      return preservedGroupNumbers;
    }
    return List<int>.generate(totalGroups, (i) => i + 1);
  }

  Future<void> enforcePairGroups({
    required DatabaseReference eventRef,
    required List<LeaguePlayer> players,
    required int roundIndex,
  }) async {
    final DataSnapshot snap = await eventRef.child('_players').get();
    if (!snap.exists || snap.value is! Map) return;
    final Map<dynamic, dynamic> raw = Map<dynamic, dynamic>.from(
      snap.value as Map,
    );
    final Map<String, int> uidGroup = <String, int>{};
    raw.forEach((uid, val) {
      if (val is Map) {
        final dynamic rounds = val['rounds'];
        if (rounds is List && roundIndex < rounds.length) {
          final dynamic rd = rounds[roundIndex];
          if (rd is Map) {
            final dynamic g = rd['group'];
            final int? gi = (g is num)
                ? g.toInt()
                : int.tryParse(g?.toString() ?? '');
            if (gi != null) {
              uidGroup[uid.toString()] = gi;
            }
          }
        }
      }
    });

    final Map<String, Object?> updates = <String, Object?>{};
    for (final LeaguePlayer p in players) {
      final String? pid = p.pairId;
      final String? uidLocal = p.uid;
      if (pid == null || pid.isEmpty || uidLocal == null) continue;
      final int? groupForUid = uidGroup[uidLocal];
      if (groupForUid == null) continue;
      for (final LeaguePlayer mate in players.where(
        (m) => m.pairId == pid && m.uid != null && m.uid != uidLocal,
      )) {
        final String mateUid = mate.uid!;
        final int? mateGroup = uidGroup[mateUid];
        if (mateGroup != groupForUid) {
          updates['_players/$mateUid/rounds/$roundIndex/group'] = groupForUid;
        }
      }
    }
    if (updates.isNotEmpty) {
      await eventRef.update(updates);
    }
  }

  Map<String, List<String>> _pairMembersMap(
    List<LeaguePlayer> checkedInPlayers,
  ) {
    final Map<String, List<String>> map = <String, List<String>>{};
    for (final LeaguePlayer p in checkedInPlayers) {
      final String? pid = p.pairId;
      final String? uid = p.uid;
      if (pid == null || pid.isEmpty || uid == null) continue;
      map.putIfAbsent(pid, () => <String>[]).add(uid);
    }
    return map;
  }
}
