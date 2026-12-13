import 'package:dgputt/models/league_models.dart';
import 'package:dgputt/models/league_player_rating.dart';
import 'package:dgputt/services/compete/rating/player_rating_store.dart';
import 'package:dgputt/services/data/convert_services.dart';
import 'package:firebase_database/firebase_database.dart';

/// Builds a league's Players tab: who is active this season, ranked by rating.
///
/// **Current season.** When the league has seasons switched on and an active
/// season set, the current season is that season. An event belongs to it when
/// it is tagged with it, or carries no season tag at all, which is the same
/// rule the Leaderboard's season filter uses, so the two tabs agree on which
/// events make up the season. With seasons off, the whole league is one
/// season and every event counts.
///
/// **Active player.** A real player (not a dummy, BYE or blank uid) on the
/// roster of at least one event in the current season. Being registered is
/// enough: a player signed up for this season's next event is part of the
/// season before they have scored in it.
///
/// **Rated matches.** Taken from the rating node, see
/// [LeaguePlayerRating.ratedMatches]. It is the player's whole rated history,
/// the same history their rating is built from, not only this league's share.
class LeaguePlayersService {
  LeaguePlayersService({DatabaseReference? db, ConvertServices? convert})
    : _db = db,
      _convert = convert ?? ConvertServices();

  final DatabaseReference? _db;
  final ConvertServices _convert;

  DatabaseReference get _root => _db ?? FirebaseDatabase.instance.ref();

  /// The season the tab lists, or null when every event of the league counts.
  static String? currentSeasonId(LeagueInstance league) {
    if (league.seasonsEnabled != true) return null;
    if ((league.seasons ?? const <LeagueSeason>[]).isEmpty) return null;
    final String id = (league.activeSeasonId ?? '').trim();
    return id.isEmpty ? null : id;
  }

  /// Whether [event] is part of season [seasonId] (null: every event is).
  static bool isInSeason(LeagueEvent event, String? seasonId) {
    if (seasonId == null) return true;
    final String tag = (event.seasonId ?? '').trim();
    return tag.isEmpty || tag == seasonId;
  }

  /// The active players of season [seasonId], as uid to the name the event
  /// rosters give them (empty when none does).
  static Map<String, String> activePlayers(
    Iterable<LeagueEvent> events,
    String? seasonId,
  ) {
    final Map<String, String> players = <String, String>{};
    for (final LeagueEvent event in events) {
      if (!isInSeason(event, seasonId)) continue;
      final Map<String, dynamic>? roster = event.players;
      if (roster == null) continue;
      for (final MapEntry<String, dynamic> entry in roster.entries) {
        final String uid = entry.key.trim();
        if (!PlayerRatingStore.isRealPlayer(uid)) continue;
        final dynamic data = entry.value;
        if (data is Map && data['isDummy'] == true) continue;
        final String hint = data is Map
            ? ((data['displayName'] as String?) ?? '').trim()
            : '';
        final String known = players[uid] ?? '';
        players[uid] = known.isNotEmpty ? known : hint;
      }
    }
    return players;
  }

  /// [players] sorted highest rating first, with positions filled in.
  ///
  /// Players on the same rating share a position (1, 2, 2, 4), and among
  /// them the one with more rated matches, whose rating is the surer one,
  /// is listed first, then by name. Unrated players come last, by name, with
  /// no position.
  static List<LeaguePlayerRating> rank(Iterable<LeaguePlayerRating> players) {
    final List<LeaguePlayerRating> sorted = players.toList()
      ..sort((a, b) {
        if (a.isRated != b.isRated) return a.isRated ? -1 : 1;
        if (a.isRated) {
          final int byRating = b.rating!.compareTo(a.rating!);
          if (byRating != 0) return byRating;
          final int byMatches = b.ratedMatches.compareTo(a.ratedMatches);
          if (byMatches != 0) return byMatches;
        }
        final int byName = a.displayName.toLowerCase().compareTo(
          b.displayName.toLowerCase(),
        );
        if (byName != 0) return byName;
        return a.uid.compareTo(b.uid);
      });

    final List<LeaguePlayerRating> ranked = <LeaguePlayerRating>[];
    int? previousRating;
    int position = 0;
    for (int i = 0; i < sorted.length; i++) {
      final LeaguePlayerRating player = sorted[i];
      if (!player.isRated) {
        ranked.add(player.withPosition(null));
        continue;
      }
      if (player.rating != previousRating) position = i + 1;
      previousRating = player.rating;
      ranked.add(player.withPosition(position));
    }
    return ranked;
  }

  /// The ranked Players list for [league], built from its full [events].
  ///
  /// Throws when the ratings cannot be read, so the tab can show an error
  /// rather than a list of players who all look unrated.
  Future<List<LeaguePlayerRating>> fetchRankedPlayers(
    LeagueInstance league,
    Iterable<LeagueEvent> events,
  ) async {
    final Map<String, String> active = activePlayers(
      events,
      currentSeasonId(league),
    );
    if (active.isEmpty) return const <LeaguePlayerRating>[];

    final List<LeaguePlayerRating> rows = await Future.wait(
      active.entries.map((MapEntry<String, String> entry) async {
        final List<Object?> results = await Future.wait<Object?>(<Future>[
          _root.child('_competeMatches/ratings/${entry.key}').get(),
          _nameFor(entry.key, entry.value),
        ]);
        final Object? raw = (results[0] as DataSnapshot).value;
        return LeaguePlayerRating.fromJson(
          entry.key,
          results[1] as String,
          raw is Map ? raw : null,
        );
      }),
    );
    return rank(rows);
  }

  Future<String> _nameFor(String uid, String hint) async {
    try {
      final String name = await _convert.getDisplayNameFromUid(uid);
      // The lookup answers with the uid itself when the user has no name.
      if (name.isNotEmpty && name != uid) return name;
    } catch (_) {
      // A missing name is no reason to drop the player from the list.
    }
    return hint.isNotEmpty ? hint : uid;
  }
}
