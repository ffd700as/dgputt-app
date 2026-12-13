import 'package:dgputt/models/league_event_enums.dart';
import 'package:dgputt/models/round.dart';
import 'package:dgputt/screens/league/views/event/components/share/league_event_share.dart';
import 'package:dgputt/services/league/cornhole_standings_service.dart';

/// Folds a player's rounds in a finished event into the one card they share.
///
/// An event can run several rounds; the card reports the event, so hits and
/// putts are totalled and the rating is the whole event's movement rather than
/// any single round's.
class LeagueEventCardService {
  const LeagueEventCardService._();

  /// Null when the player has no played round, so there is nothing to show.
  ///
  /// A round counts as played when it finished and was not a DNS. DNF rounds
  /// count on what they recorded, matching how the rating treats them.
  static LeagueEventCardData? buildForPlayer({
    required String eventId,
    required String eventTitle,
    required EventFormat? format,
    required List<Round> rounds,
    String? leagueName,
    bool isSingleEvent = false,
    required int place,
    required int fieldSize,
    required DateTime date,
    String? distanceLabel,
    String? flag,
  }) {
    int hits = 0;
    int putts = 0;
    bool played = false;

    int? ratingOld;
    int? ratingNew;
    int ratingDelta = 0;
    bool rated = false;

    for (final Round round in rounds) {
      if ((round.finished ?? false) != true) continue;
      if (round.dns == true) continue;
      played = true;
      hits += round.hits ?? 0;
      putts += round.putts ?? 0;

      final RoundRatingSummary? summary = round.ratingSummary;
      if (summary == null) continue;
      // Rounds are in play order, so the first summary holds where the player
      // started the event and the last where they ended it.
      ratingOld ??= summary.oldRating;
      ratingNew = summary.newRating;
      ratingDelta += summary.delta;
      rated = true;
    }

    if (!played) return null;

    return LeagueEventCardData(
      eventId: eventId,
      eventTitle: eventTitle,
      format: format ?? EventFormat.stormputt,
      leagueName: leagueName,
      isSingleEvent: isSingleEvent,
      place: place,
      fieldSize: fieldSize,
      hits: hits,
      putts: putts,
      ratingOld: rated ? ratingOld : null,
      ratingNew: rated ? ratingNew : null,
      ratingDelta: rated ? ratingDelta : null,
      distanceLabel: distanceLabel,
      flag: flag,
      date: date,
    );
  }

  /// The card for one entrant in a cornhole event.
  ///
  /// A cornhole event keeps no hits, putts or rating on its players' event
  /// rounds - all of it lives on the matches - so the card is built from the
  /// standings rather than from [buildForPlayer]'s rounds. Place and hit share
  /// therefore come from the same tally the leaderboard shows.
  ///
  /// Null when the entrant played no finished match, so there is nothing to
  /// report.
  static LeagueEventCardData? buildForCornholeEntrant({
    required String eventId,
    required String eventTitle,
    required CornholeStanding? standing,
    required int place,
    required int fieldSize,
    required DateTime date,
    String? leagueName,
    bool isSingleEvent = false,
    String? distanceLabel,
    String? flag,
  }) {
    if (standing == null || standing.roundsPlayed <= 0) return null;

    return LeagueEventCardData(
      eventId: eventId,
      eventTitle: eventTitle,
      format: EventFormat.cornhole,
      leagueName: leagueName,
      isSingleEvent: isSingleEvent,
      place: place,
      fieldSize: fieldSize,
      hits: standing.hits,
      putts: standing.attempts,
      ratingOld: standing.ratingOld,
      ratingNew: standing.ratingNew,
      ratingDelta: standing.ratingDelta,
      distanceLabel: distanceLabel,
      flag: flag,
      date: date,
    );
  }

  /// The "RANGE" the card prints, in the viewer's own units.
  ///
  /// StormPutt walks fixed 5 to 10 m stations, so it names that span rather
  /// than a single distance, the way a jyly match card names its ladder.
  /// Stations varies per station and has no single honest answer, so it prints
  /// nothing. Cornhole fixes one distance and names it.
  static String? rangeLabel({
    required EventFormat? format,
    required List<String> distanceLabels,
    int? dstIndex,
  }) {
    String? at(int index) => (index >= 0 && index < distanceLabels.length)
        ? distanceLabels[index]
        : null;

    switch (format) {
      case EventFormat.stormputt:
        // Indices 1..6 on the 0-11 table are 5m..10m.
        final String? low = at(1);
        final String? high = at(6);
        if (low == null || high == null) return null;
        return '$low-$high';
      case EventFormat.cornhole:
        if (dstIndex == null) return null;
        return at(dstIndex);
      case EventFormat.stations:
      default:
        return null;
    }
  }

  /// Total hits per player from a raw `_players` node.
  ///
  /// Used where the card is built without the event provider - the popup
  /// trigger reads the event straight from the database.
  static Map<String, int> totalHitsByUid(Map<dynamic, dynamic> playersRaw) {
    final Map<String, int> totals = <String, int>{};
    for (final MapEntry<dynamic, dynamic> entry in playersRaw.entries) {
      if (entry.value is! Map) continue;
      final Map<dynamic, dynamic> player = Map<dynamic, dynamic>.from(
        entry.value as Map,
      );
      final String uid = (player['uid'] ?? entry.key).toString();
      int total = 0;
      for (final Round round in roundsFrom(player['rounds'])) {
        total += round.hits ?? 0;
      }
      totals[uid] = total;
    }
    return totals;
  }

  /// Competition ranking (1, 2, 2, 4) on total hits descending.
  ///
  /// Same rule as the results screen's `calculatePositions`, so a card and the
  /// standings it came from can never disagree.
  static Map<String, int> placesFromTotals(Map<String, int> totalsByUid) {
    final List<MapEntry<String, int>> ranked = totalsByUid.entries.toList()
      ..sort((a, b) {
        final int byScore = b.value.compareTo(a.value);
        return byScore != 0 ? byScore : a.key.compareTo(b.key);
      });

    final Map<String, int> places = <String, int>{};
    for (int i = 0; i < ranked.length; i++) {
      places[ranked[i].key] = (i > 0 && ranked[i].value == ranked[i - 1].value)
          ? places[ranked[i - 1].key]!
          : i + 1;
    }
    return places;
  }

  /// A player's rounds from a raw `_players/{uid}` node, in round order.
  ///
  /// RTDB stores `rounds` as a List or a Map; both keep the index, and the
  /// card needs them ordered because the rating spans the event.
  static List<Round> roundsFrom(dynamic raw) {
    final Map<int, Round> byIndex = <int, Round>{};
    if (raw is List) {
      for (int i = 0; i < raw.length; i++) {
        if (raw[i] is Map) {
          byIndex[i] = Round.fromJson(Map<String, dynamic>.from(raw[i] as Map));
        }
      }
    } else if (raw is Map) {
      for (final MapEntry<dynamic, dynamic> e in raw.entries) {
        final int? index = int.tryParse(e.key.toString());
        if (index == null || e.value is! Map) continue;
        byIndex[index] = Round.fromJson(
          Map<String, dynamic>.from(e.value as Map),
        );
      }
    }
    final List<int> order = byIndex.keys.toList()..sort();
    return <Round>[for (final int i in order) byIndex[i]!];
  }

  /// Whether [uid] is a real account that can follow a league.
  ///
  /// Dummies and BYEs have no account; a blank uid is nobody.
  static bool isFollowableUid(String uid) {
    final String trimmed = uid.trim();
    if (trimmed.isEmpty) return false;
    if (trimmed == 'BYE') return false;
    if (trimmed.startsWith('dummy_')) return false;
    return true;
  }
}
