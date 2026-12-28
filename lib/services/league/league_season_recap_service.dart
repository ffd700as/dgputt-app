import 'package:dgputt/models/league_models.dart';
import 'package:dgputt/models/league_season_recap.dart';
import 'package:dgputt/models/valid_rounds_share.dart';
import 'package:dgputt/providers/league/active_league/active_league_provider.dart';
import 'package:dgputt/providers/league/active_league/leaderboard_provider.dart';
import 'package:dgputt/utils/recap_format.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';

/// A season that is over: which events to add up, and what to call it.
typedef FinishedSeason = ({
  /// Null in a league that keeps no seasons.
  String? id,
  String title,

  /// The format the league's leaderboard is for: its only one, or null for all
  /// of them together.
  LeaderboardFormatFilter? format,

  /// Finished events, first to last.
  List<LeagueEvent> events,
});

/// Finds the league seasons a player finished in the first half of a year.
///
/// Leagues mostly run through the winter, so by the time a yearly recap is
/// shown the season that ended in spring is settled, while the one from the
/// autumn is still going.
class LeagueSeasonRecapService {
  const LeagueSeasonRecapService();

  static const int maxSeasons = 4;

  /// A season has to be over by the end of this month.
  static const int _lastMonth = DateTime.june;

  /// Where a season starts in a league that keeps none, the year before.
  static const int _firstMonth = DateTime.august;

  /// What the leaderboard needs to know about a league.
  static const List<String> _leagueFields = [
    'title',
    'competitionType',
    'format',
    'seasons',
    'seasonsEnabled',
    'validRoundsShare',
    'pointsSystem',
  ];

  /// The signed-in player's seasons, most attended first. Only leagues they
  /// follow are looked in: nothing else ties a player to a league.
  ///
  /// The events' short summaries tell which seasons are over, so rosters and
  /// scores are only read for those.
  Future<List<LeagueSeasonRecap>> load(int year) async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return const [];
    final db = FirebaseDatabase.instance.ref();
    final followed = await db.child('_users/$uid/favouriteLeagues').get();
    if (followed.value is! Map) return const [];

    final perLeague = await Future.wait([
      for (final id in (followed.value! as Map).keys)
        // One league that can't be read shouldn't hide the others.
        _loadLeague(
          db,
          '$id',
          uid,
          year,
        ).catchError((Object _) => const <LeagueSeasonRecap>[]),
    ]);
    final seasons = perLeague.expand((seasons) => seasons).toList()
      ..sort((a, b) => b.attended.compareTo(a.attended));
    return seasons.take(maxSeasons).toList();
  }

  Future<List<LeagueSeasonRecap>> _loadLeague(
    DatabaseReference db,
    String leagueId,
    String uid,
    int year,
  ) async {
    final summaries = _events(
      (await db.child('_leagueEventsData/$leagueId').get()).value,
    );
    // Saves reading the league itself when nothing in it can qualify.
    if (!summaries.any((event) => _endsInTime(event, year))) return const [];

    final fields = await Future.wait([
      for (final field in _leagueFields)
        db.child('_leagues/$leagueId/$field').get(),
    ]);
    final league = LeagueInstance.fromJson({
      'id': leagueId,
      for (final (i, field) in _leagueFields.indexed)
        if (fields[i].value != null) field: fields[i].value,
    });

    final recaps = <LeagueSeasonRecap>[];
    for (final season in finishedSeasons(league, summaries, year)) {
      // A season can be a megabyte, and following a league isn't playing in it.
      final entries = await Future.wait([
        for (final event in season.events)
          db
              .child('_leagues/$leagueId/events/${event.id}/_players/$uid/uid')
              .get(),
      ]);
      if (!entries.any((entry) => entry.exists)) continue;

      final snapshots = await Future.wait([
        for (final event in season.events)
          db.child('_leagues/$leagueId/events/${event.id}').get(),
      ]);
      final raw = {
        for (final (i, event) in season.events.indexed)
          event.id!: snapshots[i].value,
      };
      final recap = await build(
        league: league,
        season: season,
        rawEvents: raw,
        uid: uid,
      );
      if (recap != null) recaps.add(recap);
    }
    return recaps;
  }

  static List<LeagueEvent> _events(Object? raw) => [
    if (raw is Map)
      for (final MapEntry(:key, :value) in raw.entries)
        if (value is Map)
          LeagueEvent.fromJson({
            ...Map<String, dynamic>.from(value),
            'id': '$key',
          }),
  ];

  /// The seasons of [league] whose last event was in the first half of [year].
  ///
  /// Seasons have no dates of their own, so their events decide. An event that
  /// was never finished, called off say, counts for when the season ended but
  /// not as one to attend.
  static List<FinishedSeason> finishedSeasons(
    LeagueInstance league,
    List<LeagueEvent> events,
    int year,
  ) {
    final hasSeasons =
        (league.seasonsEnabled ?? false) &&
        (league.seasons?.isNotEmpty ?? false);
    final dated = [
      for (final event in events)
        if (_date(event) != null) event,
    ]..sort((a, b) => _date(a)!.compareTo(_date(b)!));

    // From every event, as on the leaderboard: a league with two formats has an
    // overall table even in a season with one.
    final formats = LeaderboardProvider.formatsIn(events);
    final format = formats.length == 1 ? formats.single : null;

    // [own] decides when the season ended, [counted] is what it adds up.
    FinishedSeason? finished(
      String? id,
      String? title,
      Iterable<LeagueEvent> own,
      Iterable<LeagueEvent> counted,
    ) {
      if (own.isEmpty || !_endsInTime(own.last, year)) return null;
      final done = [
        for (final event in counted)
          if (event.finished == true) event,
      ];
      if (done.isEmpty) return null;
      return (
        id: id,
        format: format,
        title: title ?? recapMonthSpan(_date(done.first)!, _date(done.last)!),
        events: done,
      );
    }

    if (!hasSeasons) {
      final start = DateTime(year - 1, _firstMonth);
      return [
        ?finished(
          null,
          null,
          dated,
          dated.where((event) => !_date(event)!.isBefore(start)),
        ),
      ];
    }
    final seen = <String>{};
    return [
      for (final season in league.seasons!)
        if (seen.add(season.id))
          ?finished(
            season.id,
            season.title,
            dated.where((event) => event.seasonId == season.id),
            // With the events that have no season, as on the leaderboard.
            dated.where(
              (event) =>
                  LeaderboardProvider.matchesSeasonFilter(event, season.id),
            ),
          ),
    ];
  }

  static DateTime? _date(LeagueEvent event) =>
      DateTime.tryParse(event.date ?? '');

  static bool _endsInTime(LeagueEvent event, int year) {
    final date = _date(event);
    return date != null && date.year == year && date.month <= _lastMonth;
  }

  /// [uid]'s result in [season], or null when they played none of it.
  ///
  /// [rawEvents] are the events in full, by id. The league's own leaderboard
  /// adds them up, so the two always agree.
  static Future<LeagueSeasonRecap?> build({
    required LeagueInstance league,
    required FinishedSeason season,
    required Map<String, Object?> rawEvents,
    required String uid,
  }) async {
    final events = _events(rawEvents);
    league.events = events;
    final format = season.format;

    final source = ActiveLeagueProvider()..activeLeague = league;
    final leaderboard = LeaderboardProvider(activeLeagueProvider: source);
    final List<Map<String, dynamic>> rows;
    try {
      rows = await leaderboard.getOverallStandings(
        formatFilter: format,
        validRoundsShare:
            league.validRoundsShare ?? ValidRoundsShare.defaultShare,
        withNames: false,
        matches: {
          for (final MapEntry(:key, :value) in rawEvents.entries)
            key: value is Map ? value['matches'] : null,
        },
      );
    } finally {
      leaderboard.dispose();
      source.dispose();
    }

    final mine = rows.where((row) => row['uid'] == uid).firstOrNull;
    if (mine == null) return null;
    final places = mine['eventPlaces'] as Map<String, int>;
    final counting = {
      for (final event in events)
        if (LeaderboardProvider.matchesFormatFilter(event, format)) event.id,
    };
    return LeagueSeasonRecap(
      league: league.title ?? 'League',
      season: season.title,
      place: mine['pos'] as int,
      players: rows.length,
      points: mine['points'] as int,
      events: [
        for (final event in season.events)
          if (counting.contains(event.id))
            switch (places[event.id]) {
              null => SeasonEventResult.missed,
              1 => SeasonEventResult.won,
              _ => SeasonEventResult.played,
            },
      ],
    );
  }
}
