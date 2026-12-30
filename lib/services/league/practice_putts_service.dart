import 'package:dgputt/models/league_models.dart';
import 'package:dgputt/models/season_mode.dart';
import 'package:dgputt/services/league/league_stats_totals_service.dart';
import 'package:dgputt/services/league/season_service.dart';
import 'package:dgputt/utils/custom_game_round.dart';

/// One round the player saved outside leagues and events.
class PracticeRound {
  const PracticeRound({
    required this.at,
    required this.hits,
    required this.putts,
    required this.distances,
  });

  final DateTime? at;
  final int hits;
  final int putts;
  final List<DistancePutts> distances;
}

/// Adds up a player's own rounds, for comparing them with their league putts.
class PracticePuttsService {
  const PracticePuttsService._();

  /// What the app tags the rounds it saves from leagues and events with.
  static const Set<String> _leagueTags = {'league', 'cornhole league'};

  /// The practice rounds in [node], a user's raw `_dgputt2` node.
  static List<PracticeRound> parse(Object? node) {
    if (node is! Map) return const [];
    final List<PracticeRound> out = [];
    for (final Object? round in node.values) {
      if (round is! Map || round['isDeleted'] == true) continue;
      if (!countsInTotals(round)) continue;
      final Object? tags = round['tags'];
      final Iterable<Object?> tagList = switch (tags) {
        final List<Object?> list => list,
        final Map<Object?, Object?> map => map.values,
        _ => const [],
      };
      if (tagList.any((t) => _leagueTags.contains('$t'.toLowerCase()))) {
        continue;
      }
      final int putts = _int(round['putts']);
      if (putts <= 0) continue;
      final PuttTotals known = PuttTotals();
      out.add(
        PracticeRound(
          at: DateTime.tryParse('${round['dateTime']}'),
          hits: _int(round['hits']),
          putts: putts,
          distances: [
            for (int i = 0; i < known.puttsPerDst.length; i++)
              if (_at(round['puttsPerDst'], i) > 0)
                (
                  index: i,
                  hits: _at(round['hitsPerDst'], i),
                  putts: _at(round['puttsPerDst'], i),
                ),
          ],
        ),
      );
    }
    return out;
  }

  /// [rounds] added up, only those within [period] when there is one.
  static PuttTotals total(
    Iterable<PracticeRound> rounds, {
    SeasonPeriod? period,
  }) {
    final PuttTotals out = PuttTotals();
    for (final PracticeRound round in rounds) {
      if (period != null) {
        final DateTime? at = round.at;
        if (at == null || at.isBefore(period.from)) continue;
        final DateTime? until = period.until;
        if (until != null && !at.isBefore(until)) continue;
      }
      out.add(round.hits, round.putts, round.distances);
    }
    return out;
  }

  /// The dates [seasonId] covers, or null for all time.
  ///
  /// Automatic seasons are named for their dates. A manual one has none, so
  /// it runs from its first event to its last, or until now while active.
  static SeasonPeriod? periodOf(LeagueInstance league, String? seasonId) {
    if (seasonId == null || seasonId.isEmpty) return null;
    final String title =
        [
          for (final LeagueSeason s in league.seasons ?? const <LeagueSeason>[])
            if (s.id == seasonId) s.title,
        ].firstOrNull ??
        '';
    final int? year = int.tryParse(title.split('/').first);
    if (year != null) {
      switch (league.seasonMode) {
        case SeasonMode.splitYear:
          const int month = SeasonService.splitYearStartMonth;
          return (
            from: DateTime(year, month),
            until: DateTime(year + 1, month),
          );
        case SeasonMode.calendarYear:
          return (from: DateTime(year), until: DateTime(year + 1));
        case SeasonMode.manual:
      }
    }
    final List<DateTime> dates = [
      for (final LeagueEvent e in league.events ?? const <LeagueEvent>[])
        if (e.seasonId == seasonId) ?DateTime.tryParse(e.date ?? ''),
    ]..sort();
    if (dates.isEmpty) return null;
    final DateTime first = dates.first;
    final DateTime last = dates.last;
    return (
      from: DateTime(first.year, first.month, first.day),
      until: seasonId == league.activeSeasonId
          ? null
          : DateTime(last.year, last.month, last.day + 1),
    );
  }

  /// RTDB hands back a list or a map for the same node, depending on its keys.
  static int _at(Object? node, int index) => switch (node) {
    final List<Object?> list => index < list.length ? _int(list[index]) : 0,
    final Map<Object?, Object?> map => _int(map['$index'] ?? map[index]),
    _ => 0,
  };

  static int _int(Object? v) =>
      v is num ? v.toInt() : (v is String ? int.tryParse(v) ?? 0 : 0);
}

/// From a day up to, but not including, another. Open ended without [until].
typedef SeasonPeriod = ({DateTime from, DateTime? until});
