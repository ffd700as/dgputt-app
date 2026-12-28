/// What a player did in one event of a finished league season.
enum SeasonEventResult { missed, played, won }

/// A player's finished league season, for its page in the yearly recap. Built
/// by `LeagueSeasonRecapService`.
class LeagueSeasonRecap {
  const LeagueSeasonRecap({
    required this.league,
    required this.season,
    required this.place,
    required this.players,
    required this.points,
    required this.events,
  });

  /// The league's name.
  final String league;

  /// The season's name, or the months it ran in a league without seasons.
  final String season;

  /// The final position on the league's leaderboard, and how many are on it.
  final int place;
  final int players;
  final int points;

  /// The player's result in each event that counts, first to last.
  final List<SeasonEventResult> events;

  int get attended =>
      events.where((event) => event != SeasonEventResult.missed).length;

  int get wins =>
      events.where((event) => event == SeasonEventResult.won).length;
}
