/// How much of a league's rounds count in a player's leaderboard total.
///
/// The share is of the rounds the league has played, so the number that counts
/// grows as events finish, and a player's best rounds up to that number are
/// added up.
enum ValidRoundsShare {
  half('half', 'Half', 1, 2),
  twoThirds('twoThirds', '2/3', 2, 3),
  all('all', 'All', 1, 1);

  const ValidRoundsShare(this.key, this.label, this._num, this._den);

  /// What is stored on the league.
  final String key;
  final String label;
  final int _num;
  final int _den;

  static const ValidRoundsShare defaultShare = ValidRoundsShare.twoThirds;

  /// How many of [totalRounds] count, rounded up so a share never drops a
  /// round the league has actually played, and never below one.
  int countFor(int totalRounds) {
    if (totalRounds <= 0) return 1;
    final int count = (totalRounds * _num + _den - 1) ~/ _den;
    return count < 1 ? 1 : count;
  }

  static ValidRoundsShare parse(Object? raw) {
    for (final ValidRoundsShare share in values) {
      if (share.key == raw) return share;
    }
    return defaultShare;
  }
}
