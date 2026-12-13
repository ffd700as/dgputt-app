// lib/services/league/round_robin_pairing_service.dart

import 'package:dgputt/models/cornhole_models.dart';
import 'package:dgputt/models/league_models.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:dgputt/utils/cornhole_starter.dart';
import 'dart:math';

class RrEpochState {
  final int epochStartRound;
  final int epochSize;
  final List<String> seatOrder;
  const RrEpochState({
    required this.epochStartRound,
    required this.epochSize,
    required this.seatOrder,
  });
}

class RoundRobinPairingService {
  final DatabaseReference eventRef;
  final List<LeaguePlayer> players;
  final List<LeaguePlayer> checkedInPlayers;
  final int rrEpochStartRound;
  final List<String> rrSeatOrder;
  final Map<String, List<LeaguePlayer>>? teamMembers;

  RoundRobinPairingService({
    required this.eventRef,
    required this.players,
    required this.checkedInPlayers,
    required this.rrEpochStartRound,
    required this.rrSeatOrder,
    this.teamMembers,
  });

  LeaguePlayer? _playerByUid(String uid) {
    for (final p in players) {
      if (p.uid == uid) return p;
    }
    return null;
  }

  int _rrRoundsForN(int n) => n.isEven ? n - 1 : n;

  /// Generate round robin pairs for a given round index (within the epoch).
  List<List<String>> _rrPairsForRound(int roundInEpoch) {
    final int M = rrSeatOrder.length;
    if (M < 2) return <List<String>>[];

    final List<String> arr = List<String>.from(rrSeatOrder);
    final List<String> rest = arr.sublist(1);

    final int r = rest.isEmpty ? 0 : roundInEpoch % rest.length;
    final List<String> rotated = [
      arr.first,
      ...rest.sublist(rest.length - r),
      ...rest.sublist(0, rest.length - r),
    ];

    final List<List<String>> pairs = <List<String>>[];
    for (int i = 0; i < M ~/ 2; i++) {
      final String a = rotated[i];
      final String b = rotated[M - 1 - i];
      pairs.add([a, b]);
    }
    return pairs;
  }

  Future<RrEpochState> ensureEpoch({
    required int roundNumber,
    required List<LeaguePlayer> checkedInPlayers,
    required List<String> currentSeatOrder,
    required int currentEpochStartRound,
    required int currentEpochSize,
  }) async {
    // Build sorted roster of uids (no nulls)
    final List<String> uids = [
      for (final p in checkedInPlayers)
        if (p.uid != null) p.uid!,
    ]..sort();

    final bool rosterChanged =
        currentSeatOrder.isEmpty ||
        (Set<String>.from(currentSeatOrder.where((e) => e != 'BYE')).length !=
            Set<String>.from(uids).length) ||
        !Set<String>.from(
          currentSeatOrder.where((e) => e != 'BYE'),
        ).containsAll(uids);

    final int epochEndRound =
        currentEpochStartRound + currentEpochSize; // exclusive
    final bool epochConsumed = roundNumber >= epochEndRound;

    int nextEpochStartRound = currentEpochStartRound;
    int nextEpochSize = currentEpochSize;
    List<String> nextSeatOrder = List<String>.from(currentSeatOrder);

    if (rosterChanged || epochConsumed) {
      final List<String> seats = List<String>.from(uids);
      if (seats.isEmpty) {
        nextSeatOrder = <String>[];
        nextEpochSize = 0;
        nextEpochStartRound = roundNumber;
      } else {
        if (seats.length.isOdd) seats.add('BYE');
        // Shuffle seats so each RR epoch starts with a random order (including BYE position)
        seats.shuffle(Random());
        nextSeatOrder = seats;
        nextEpochSize = _rrRoundsForN(seats.length);
        nextEpochStartRound = roundNumber;
      }

      await eventRef.update({
        'rr': {
          'epochStartRound': nextEpochStartRound,
          'epochSize': nextEpochSize,
          'seatOrder': nextSeatOrder,
        },
      });
    }

    return RrEpochState(
      epochStartRound: nextEpochStartRound,
      epochSize: nextEpochSize,
      seatOrder: nextSeatOrder,
    );
  }

  /// Generate matches for the given [roundNumber] in round robin mode.
  Future<void> generateRRMatchesForRound(int roundNumber) async {
    final int roundInEpoch = roundNumber - rrEpochStartRound;
    final pairsUid = _rrPairsForRound(roundInEpoch);

    final DatabaseReference matchesRef = eventRef
        .child('matches')
        .child('$roundNumber');
    final Map<String, dynamic> updates = {};

    String? nameFor(String uid) => players
        .firstWhere(
          (p) => p.uid == uid,
          orElse: () => LeaguePlayer(displayName: uid, uid: uid),
        )
        .displayName;

    Map<String, dynamic> teamPayload(String uid, {required bool winner}) {
      final members = teamMembers?[uid];
      if (members == null) {
        return {
          'displayName': nameFor(uid),
          'uid': uid,
          'sequences': [],
          'score': 0,
          'winner': winner,
        };
      }
      return {
        'displayName': nameFor(uid),
        'uid': uid,
        'sequences': [],
        'score': 0,
        'winner': winner,
        'members': members
            .where((m) => m.uid != null)
            .map(
              (m) => {
                'uid': m.uid,
                'displayName': m.displayName ?? m.uid,
                'sequences': <dynamic>[],
              },
            )
            .toList(),
      };
    }

    void markMatchForMembers(
      Map<String, dynamic> updates,
      String uid,
      String matchId,
    ) {
      final members = teamMembers?[uid];
      if (members == null) {
        updates['_players/$uid/matches/$roundNumber/$matchId'] = true;
        return;
      }
      for (final m in members) {
        final String? memberUid = m.uid;
        if (memberUid == null) continue;
        updates['_players/$memberUid/matches/$roundNumber/$matchId'] = true;
      }
    }

    void awardWin(Map<String, dynamic> updates, String uid) {
      final members = teamMembers?[uid];
      if (members == null) {
        final int prevWins = (_playerByUid(uid)?.totalScore ?? 0);
        updates['_players/$uid/wins'] = prevWins + 1;
        return;
      }
      for (final m in members) {
        final String? memberUid = m.uid;
        if (memberUid == null) continue;
        final int prevWins = m.totalScore ?? 0;
        updates['_players/$memberUid/wins'] = prevWins + 1;
      }
    }

    bool isEligibleUid(String uid) {
      if (uid == 'BYE') return true;
      if (teamMembers == null) {
        return _playerByUid(uid) != null;
      }
      final List<LeaguePlayer>? members = teamMembers![uid];
      if (members == null || members.isEmpty || members.length > 2) {
        return false;
      }
      return members.every((m) => m.uid != null && m.uid!.isNotEmpty);
    }

    int startingMemberOffsetFor(String teamAUid, String teamBUid) {
      final List<LeaguePlayer>? aMembers = teamMembers?[teamAUid];
      final List<LeaguePlayer>? bMembers = teamMembers?[teamBUid];
      if (aMembers == null || bMembers == null) return 0;
      final int count = max(1, max(aMembers.length, bMembers.length));
      if (count <= 1) return 0;
      return Random().nextInt(count);
    }

    int matchNumber = 0;
    for (final pair in pairsUid) {
      final String u1 = pair[0];
      final String u2 = pair[1];
      if (!isEligibleUid(u1) || !isEligibleUid(u2)) {
        continue;
      }
      matchNumber++;
      final String? matchId = matchesRef.push().key;

      if (u1 == 'BYE' || u2 == 'BYE') {
        final String real = u1 == 'BYE' ? u2 : u1;
        final CornholeMatch byeMatch = CornholeMatch(
          id: matchId,
          number: matchNumber,
          player1: teamPayload(real, winner: true),
          player2: {
            'displayName': 'BYE',
            'uid': 'BYE',
            'sequences': [],
            'score': 0,
            'winner': false,
          },
          finished: true,
          started: true,
          startingMemberOffset: 0,
        );
        updates['matches/$roundNumber/$matchId'] = byeMatch.toJson();
        markMatchForMembers(updates, real, matchId!);
        awardWin(updates, real);
      } else {
        final CornholeMatch match = CornholeMatch(
          id: matchId,
          number: matchNumber,
          player1: teamPayload(u1, winner: false),
          player2: teamPayload(u2, winner: false),
          finished: false,
          started: false,
          startingMemberOffset: startingMemberOffsetFor(u1, u2),
          starterUid: flipCornholeStarter(u1, u2),
        );
        updates['matches/$roundNumber/$matchId'] = match.toJson();
        markMatchForMembers(updates, u1, matchId!);
        markMatchForMembers(updates, u2, matchId);
      }
    }

    if (updates.isNotEmpty) {
      await eventRef.update(updates);
    }
  }
}
