import 'package:dgputt/models/league_models.dart';
import 'package:dgputt/models/single_event_models.dart';
import 'package:dgputt/services/league/league_next_event_service.dart';

/// Decides which leagues are worth showing first when searching, and in what
/// order.
///
/// Everything here is pure. Which leagues are live and how they are ranked is
/// the part that is easy to get subtly wrong and impossible to eyeball
/// against a database, so it is decided from values a test can supply.
///
/// All of it runs off the league's cached event
/// (`_leaguesData/{leagueId}/nextEvent`), which already holds the soonest
/// upcoming event or, failing that, the last one held. No further reads.
class LeagueActivityService {
  /// How long after its last event a league still counts as active.
  ///
  /// Long enough to cover a league that has finished a season and not yet
  /// scheduled the next, short enough that a league nobody has touched since
  /// last year drops out of the way.
  static const Duration activeWindow = Duration(days: 60);

  /// Whether a league with this cached event date counts as active.
  ///
  /// Null means the league has no cached event at all, which is either a
  /// league that has never held one or one whose cache was never written.
  /// Both read as dormant; neither belongs above a league running next week.
  static bool isActive(DateTime? cachedEventDate, DateTime now) {
    if (cachedEventDate == null) return false;
    if (LeagueNextEventService.isUpcoming(cachedEventDate, now)) return true;
    return now.difference(cachedEventDate) <= activeWindow;
  }

  /// Orders active leagues nearest first.
  ///
  /// Leagues sort into three bands, because that is as far as the data goes.
  /// A league has no position of its own: only its cached event may carry
  /// coordinates, and only since events started being geocoded. What every
  /// league does have is a country.
  ///
  ///   1. Measured distance, nearest first. Needs the player's position and
  ///      a geocoded event.
  ///   2. Same country as the player, alphabetical.
  ///   3. Everything else, alphabetical.
  ///
  /// Sorting band 1 above band 2 is deliberate even though an unmeasured
  /// league in the same country might really be closer: a known distance is
  /// worth more than a guess, and the row shows the distance it was ranked
  /// on. With no position and no country the whole list collapses to band 3,
  /// which is plain alphabetical, and nothing looks broken.
  static List<RankedLeague> sortByDistance(List<RankedLeague> leagues) {
    final List<RankedLeague> sorted = List<RankedLeague>.of(leagues);
    sorted.sort((a, b) {
      final int band = a._band.compareTo(b._band);
      if (band != 0) return band;

      if (a._band == 0) {
        final int distance = a.distanceMeters!.compareTo(b.distanceMeters!);
        if (distance != 0) return distance;
      }

      return a._sortTitle.compareTo(b._sortTitle);
    });
    return sorted;
  }
}

/// An active league with everything the ordering and the row need.
class RankedLeague {
  RankedLeague({
    required this.league,
    required this.event,
    required this.date,
    this.distanceMeters,
    this.inPlayerCountry = false,
  });

  final LeagueInstance league;

  /// The league's cached event: upcoming, or the last one it held.
  final SingleEventInstance event;

  /// [event]'s date, already parsed.
  final DateTime date;

  /// Metres from the player to the cached event, where both are known.
  final double? distanceMeters;

  /// Whether the league's country matches the player's own.
  final bool inPlayerCountry;

  /// Whether the cached event is still to come, as opposed to the league's
  /// last sign of life.
  bool isUpcoming(DateTime now) => LeagueNextEventService.isUpcoming(date, now);

  int get _band => distanceMeters != null
      ? 0
      : inPlayerCountry
      ? 1
      : 2;

  String get _sortTitle => (league.title ?? '').toLowerCase();
}
