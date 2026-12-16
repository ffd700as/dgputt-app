// lib/services/league/grouping_service.dart
import 'dart:math';

import 'package:firebase_database/firebase_database.dart';
import 'package:dgputt/models/league_models.dart';
import 'package:dgputt/services/league/mix_up_grouping.dart';

class GroupingService {
  final DatabaseReference eventRef;
  GroupingService({required this.eventRef});

  /// Calculate unique group numbers present in [players] for a round.
  List<int> initializeGroupNumbers(List<LeaguePlayer> players, int roundIndex) {
    final Set<int> uniqueGroups = {};
    for (final p in players) {
      if (p.rounds != null && p.rounds!.length > roundIndex) {
        uniqueGroups.add(p.rounds![roundIndex].group ?? 0);
      }
    }
    final list = uniqueGroups.toList()..sort();
    return list;
  }

  /// Generate groups and write them to RTDB for the given [round].
  Future<void> generateGroups({
    required List<LeaguePlayer> checkedInPlayers,
    required int totalPlayers,
    required int fullGroups,
    required int remainingPlayers,
    required int totalGroups,
    required int playersPerGroup,
    required int round,
    required String generatingType,
    Map<String, List<String>>? pairMembers,
  }) async {
    final rng = Random();
    // final playersRef = eventRef.child('_players');

    // Order the list based on generatingType
    final list = List<LeaguePlayer>.from(checkedInPlayers);
    final bool replicateGroups = generatingType == 'Same' && round > 0;
    List<int>? mixedGroups;

    if (generatingType == 'Random') {
      list.shuffle(rng);
    } else if (generatingType == 'Rearranged') {
      // Order does not matter: mixUpGroups below picks every group.
      mixedGroups = mixUpGroups(
        [
          for (final p in list)
            [
              for (int q = 0; q < round; q++)
                (p.rounds != null && q < p.rounds!.length)
                    ? p.rounds![q].group
                    : null,
            ],
        ],
        totalGroups,
        random: rng,
      );
    } else if (generatingType == 'Ranked') {
      list.sort((a, b) => _scoreValue(b).compareTo(_scoreValue(a)));
    } else if (generatingType == 'Same') {
      list.sort(
        (a, b) =>
            _roundGroupValue(a, round).compareTo(_roundGroupValue(b, round)),
      );
    }

    // Assign groups and write
    final Map<String, Object?> updates = {};
    for (int i = 0; i < list.length; i++) {
      final player = list[i];
      int group = 0;
      if (replicateGroups) {
        group = _roundGroupValue(player, round);
      } else if (mixedGroups != null) {
        group = mixedGroups[i];
      } else if (generatingType == 'Ranked') {
        group = ((i / list.length * totalGroups) + 1).floor();
      } else if (generatingType == 'Same') {
        group = _lastRoundGroupValue(player);
      } else {
        group = ((i % totalGroups) + 1);
      }
      if (pairMembers != null &&
          player.pairId != null &&
          player.pairId!.isNotEmpty) {
        final members = pairMembers[player.pairId!] ?? const <String>[];
        for (final uid in members) {
          final path = '_players/$uid/rounds/$round/group';
          updates[path] = group;
        }
      } else {
        final path = '_players/${player.uid}/rounds/$round/group';
        updates[path] = group;
      }
    }

    if (updates.isNotEmpty) {
      await eventRef.update(updates);
    }
  }

  Future<void> updatePlayerGroup(String playerUid, int group, int round) async {
    final roundsRef = eventRef
        .child('_players')
        .child(playerUid)
        .child('rounds')
        .child('$round');
    await roundsRef.update({'group': group});
  }

  Future<void> resetGroups(
    List<LeaguePlayer> checkedInPlayers,
    int round,
  ) async {
    final Map<String, Object?> updates = {};
    for (final p in checkedInPlayers) {
      updates['_players/${p.uid}/rounds/$round/group'] = 0;
    }
    if (updates.isNotEmpty) {
      await eventRef.update(updates);
    }
  }
}

int _roundGroupValue(LeaguePlayer player, int round) {
  if (round <= 0) return 0;
  final rounds = player.rounds;
  if (rounds == null || rounds.length < round) return 0;
  return rounds[round - 1].group ?? 0;
}

int _lastRoundGroupValue(LeaguePlayer player) {
  return player.lastRoundGroup ?? 0;
}

int _scoreValue(LeaguePlayer player) {
  return player.totalScore ?? 0;
}
