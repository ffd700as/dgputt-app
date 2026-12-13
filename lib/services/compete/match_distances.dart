/// Distances a match is set up from, as rungs on the shared 0–11 ladder where
/// index 0 is the tap-in end (4m / 13ft).
///
/// Held in one place rather than in either the setup screen or the match
/// creator: the two have to agree on what a match with no explicit distance was
/// played from, and they only agree by accident when each keeps its own copy.
abstract final class MatchDistances {
  /// Where a new match starts out, before the player picks anything.
  static const int defaultIndex = 4;

  /// Jyly always opens its ladder here, whatever the players' max is.
  static const int jylyStartIndex = 5;
}
