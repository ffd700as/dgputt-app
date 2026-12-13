// lib/services/league/rating_balanced_pairing_service.dart

import 'dart:math';

import 'package:dgputt/models/league_models.dart';

/// One team the rating-balanced draw produced.
class RatingBalancedTeam {
  const RatingBalancedTeam(this.members);

  final List<LeaguePlayer> members;

  bool get isSolo => members.length == 1;
}

/// What a rating-balanced draw came out as, and how much rating it had to
/// work with.
class RatingBalancedDraw {
  const RatingBalancedDraw({
    required this.teams,
    required this.ratedCount,
    required this.unratedCount,
  });

  final List<RatingBalancedTeam> teams;

  /// Players who carried a putting rating into the draw.
  final int ratedCount;

  /// Players who did not, and were treated as the lowest rated.
  final int unratedCount;
}

/// Pairs a doubles field so every team is about as strong as every other:
/// the highest rated player takes the lowest, the second highest takes the
/// second lowest, and so on inwards.
///
/// With an odd field the player left in the middle plays alone, which is the
/// one the pairing can do least for either way.
class RatingBalancedPairingService {
  const RatingBalancedPairingService();

  /// Draws teams from [players], strongest with weakest.
  ///
  /// [ratings] holds each player's current putting rating by uid; a uid that
  /// is missing or maps to null has never been rated and is ordered below
  /// every rated player. Unrated players are shuffled among themselves, so a
  /// field with no ratings at all comes out random rather than in roster
  /// order.
  RatingBalancedDraw draw({
    required List<LeaguePlayer> players,
    required Map<String, int?> ratings,
    Random? rng,
  }) {
    final Random random = rng ?? Random();

    final List<LeaguePlayer> rated = <LeaguePlayer>[];
    final List<LeaguePlayer> unrated = <LeaguePlayer>[];
    for (final LeaguePlayer p in players) {
      final String? uid = p.uid;
      if (uid == null || uid.trim().isEmpty) continue;
      if (ratings[uid] == null) {
        unrated.add(p);
      } else {
        rated.add(p);
      }
    }

    rated.sort((a, b) => ratings[b.uid]!.compareTo(ratings[a.uid]!));
    unrated.shuffle(random);

    // Strongest first, then everyone the draw knows nothing about.
    final List<LeaguePlayer> ordered = <LeaguePlayer>[...rated, ...unrated];
    final List<RatingBalancedTeam> teams = <RatingBalancedTeam>[];

    int high = 0;
    int low = ordered.length - 1;
    while (high < low) {
      teams.add(
        RatingBalancedTeam(<LeaguePlayer>[ordered[high], ordered[low]]),
      );
      high += 1;
      low -= 1;
    }
    if (high == low) {
      // The middle of an odd field: nobody left to balance them against.
      teams.add(RatingBalancedTeam(<LeaguePlayer>[ordered[high]]));
    }

    return RatingBalancedDraw(
      teams: teams,
      ratedCount: rated.length,
      unratedCount: unrated.length,
    );
  }
}
