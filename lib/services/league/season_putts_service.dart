import 'package:dgputt/models/league_models.dart';
import 'package:dgputt/services/league/league_stats_totals_service.dart';

/// A player's putts in one season, in every format.
typedef SeasonPutts = ({LeagueSeason season, PuttTotals putts});

/// Splits a player's putts by season.
class SeasonPuttsService {
  const SeasonPuttsService._();

  /// One entry per season, oldest first, from the player's first season to
  /// their last. A season they sat out in between has no putts.
  ///
  /// [events] decide the order of the seasons, as seasons have no dates of
  /// their own. Events without a season, or in a deleted one, are left out.
  static List<SeasonPutts> of({
    required Iterable<LeagueEvent> events,
    required Iterable<EventPutts> played,
    required Iterable<LeagueSeason> seasons,
  }) {
    final Map<String, DateTime> starts = {};
    for (final LeagueEvent event in events) {
      final String? id = event.seasonId;
      final DateTime? date = DateTime.tryParse(event.date ?? '');
      if (id == null || date == null) continue;
      final DateTime? start = starts[id];
      if (start == null || date.isBefore(start)) starts[id] = date;
    }

    final Map<String, PuttTotals> putts = {};
    for (final EventPutts event in played) {
      final String? id = event.event.seasonId;
      if (id == null) continue;
      final PuttTotals here = event.player;
      putts.putIfAbsent(id, PuttTotals.new).add(here.hits, here.putts, [
        for (int i = 0; i < here.puttsPerDst.length; i++)
          (index: i, hits: here.hitsPerDst[i], putts: here.puttsPerDst[i]),
      ]);
    }

    final Set<String> seen = {};
    final List<SeasonPutts> all = [
      for (final LeagueSeason season in seasons)
        if (starts.containsKey(season.id) && seen.add(season.id))
          (season: season, putts: putts[season.id] ?? PuttTotals()),
    ]..sort((a, b) => starts[a.season.id]!.compareTo(starts[b.season.id]!));
    final int first = all.indexWhere((s) => s.putts.putts > 0);
    if (first < 0) return const [];
    final int last = all.lastIndexWhere((s) => s.putts.putts > 0);
    return all.sublist(first, last + 1);
  }
}
