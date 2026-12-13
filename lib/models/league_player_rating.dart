/// One row of a league's Players tab: a player active in the current season,
/// with their putting rating and how many rated matches it rests on.
class LeaguePlayerRating {
  const LeaguePlayerRating({
    required this.uid,
    required this.displayName,
    required this.rating,
    required this.ratedMatches,
    this.position,
  });

  final String uid;
  final String displayName;

  /// The player's current rating, or null when they have never been rated.
  final int? rating;

  /// Every rated match the player has played, across all leagues and events.
  ///
  /// Read from `ratedMatchesPlayed` on `_competeMatches/ratings/{uid}`, the
  /// count the rating engine itself keeps: one per rated cornhole match and
  /// one per rated field event. Zero for a player with no rating node.
  final int ratedMatches;

  /// Position in the list, shared by players on the same rating. Null for an
  /// unrated player, who has no place in a ranking by rating.
  final int? position;

  bool get isRated => rating != null;

  /// Builds a row from a raw `_competeMatches/ratings/{uid}` node, which is
  /// null or empty for a player who has never played a rated match.
  factory LeaguePlayerRating.fromJson(
    String uid,
    String displayName,
    Map<dynamic, dynamic>? json,
  ) {
    final Map<dynamic, dynamic> node = json ?? const <dynamic, dynamic>{};
    return LeaguePlayerRating(
      uid: uid,
      displayName: displayName,
      rating: (node['rating'] as num?)?.toInt(),
      ratedMatches: (node['ratedMatchesPlayed'] as num?)?.toInt() ?? 0,
    );
  }

  LeaguePlayerRating withPosition(int? value) => LeaguePlayerRating(
    uid: uid,
    displayName: displayName,
    rating: rating,
    ratedMatches: ratedMatches,
    position: value,
  );
}
