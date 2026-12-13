import 'package:dgputt/models/league_models.dart';
import 'package:dgputt/models/season_mode.dart';

/// What putting a league's seasons and events in order would do.
class SeasonAssignmentPlan {
  const SeasonAssignmentPlan({
    required this.seasons,
    required this.assignments,
    required this.createdSeasons,
    required this.removedSeasons,
    this.activeSeasonId,
  });

  /// The league's seasons once the plan is applied.
  final List<LeagueSeason> seasons;

  /// Event id to the season it should be tagged with, or null to clear its
  /// season. Holds only the events whose season changes.
  final Map<String, String?> assignments;

  final List<LeagueSeason> createdSeasons;
  final List<LeagueSeason> removedSeasons;

  /// The season covering today, which every plan makes sure exists.
  final String? activeSeasonId;

  bool get isEmpty =>
      assignments.isEmpty && createdSeasons.isEmpty && removedSeasons.isEmpty;
}

/// Works out a league's seasons from event dates, for leagues that keep them
/// automatically.
class SeasonService {
  const SeasonService._();

  /// A split-year season starts on 1 August.
  static const int splitYearStartMonth = 8;

  /// The season [date] falls in, as its title.
  static String titleFor(DateTime date, SeasonMode mode) {
    switch (mode) {
      case SeasonMode.splitYear:
        final int start = date.month >= splitYearStartMonth
            ? date.year
            : date.year - 1;
        return '$start/${start + 1}';
      case SeasonMode.calendarYear:
        return '${date.year}';
      case SeasonMode.manual:
        return '';
    }
  }

  /// A stable id for an automatic season, so running the assignment twice
  /// finds the season it made the first time.
  static String idForTitle(String title) =>
      'auto-${title.replaceAll('/', '-')}';

  /// [seasons] with any repeated id dropped, first one kept.
  ///
  /// A season picker builds one item per season, and Flutter's dropdown
  /// asserts when two items share a value. Seasons are rewritten by
  /// auto-assign, moved events and hand edits, so the list is cleaned where
  /// it is shown rather than trusted.
  static List<LeagueSeason> distinctById(List<LeagueSeason> seasons) {
    final Set<String> seen = <String>{};
    return <LeagueSeason>[
      for (final LeagueSeason season in seasons)
        if (seen.add(season.id)) season,
    ];
  }

  /// [selectedId] when [seasons] still holds it, else [fallbackId] when that
  /// is held, else null.
  ///
  /// A picker remembers the season it was on, and auto-assign can delete that
  /// season. Handing the dropdown an id it has no item for throws, so a
  /// season that is gone reads as the fallback (usually the active season)
  /// or as no season.
  static String? selectableId(
    String? selectedId,
    List<LeagueSeason> seasons, {
    String? fallbackId,
  }) {
    bool held(String? id) =>
        id != null && seasons.any((LeagueSeason s) => s.id == id);
    if (held(selectedId)) return selectedId;
    if (held(fallbackId)) return fallbackId;
    return null;
  }

  /// The league's season called [title], ignoring case and spacing.
  static LeagueSeason? findByTitle(List<LeagueSeason> seasons, String title) {
    final String wanted = title.trim().toLowerCase();
    for (final LeagueSeason season in seasons) {
      if (season.title.trim().toLowerCase() == wanted) return season;
    }
    return null;
  }

  /// The season for [date] among [seasons], and [seasons] with it added when
  /// the league did not have it yet.
  static ({LeagueSeason season, List<LeagueSeason> seasons}) seasonFor(
    DateTime date,
    SeasonMode mode,
    List<LeagueSeason> seasons,
  ) {
    final String title = titleFor(date, mode);
    final LeagueSeason? existing = findByTitle(seasons, title);
    if (existing != null) return (season: existing, seasons: seasons);
    final LeagueSeason created = LeagueSeason(
      id: idForTitle(title),
      title: title,
    );
    return (season: created, seasons: [...seasons, created]);
  }

  /// Whether [title] is a season name [mode] would produce: "2026/2027" with
  /// consecutive years for split-year, a plain year for cross-year.
  static bool matchesMode(String title, SeasonMode mode) {
    final String t = title.trim();
    switch (mode) {
      case SeasonMode.splitYear:
        final RegExpMatch? m = RegExp(r'^(\d{4})/(\d{4})$').firstMatch(t);
        return m != null &&
            int.parse(m.group(2)!) == int.parse(m.group(1)!) + 1;
      case SeasonMode.calendarYear:
        return RegExp(r'^\d{4}$').hasMatch(t);
      case SeasonMode.manual:
        return true;
    }
  }

  /// Puts a league's seasons in line with [mode]: creates the seasons its
  /// events and today fall in, drops the seasons that are not named the way
  /// [mode] names them, and tags every event with the season its date falls
  /// in, whatever it was tagged with before.
  ///
  /// An event without a readable date keeps its season unless that season is
  /// being dropped, in which case it is cleared.
  static SeasonAssignmentPlan plan({
    required SeasonMode mode,
    required List<LeagueSeason> seasons,
    required Iterable<LeagueEvent> events,
    DateTime? today,
  }) {
    if (!mode.isAuto) {
      return SeasonAssignmentPlan(
        seasons: seasons,
        assignments: const <String, String?>{},
        createdSeasons: const <LeagueSeason>[],
        removedSeasons: const <LeagueSeason>[],
      );
    }
    final List<LeagueSeason> kept = [
      for (final LeagueSeason s in seasons)
        if (matchesMode(s.title, mode)) s,
    ];
    final List<LeagueSeason> removed = [
      for (final LeagueSeason s in seasons)
        if (!matchesMode(s.title, mode)) s,
    ];
    final Set<String> removedIds = {for (final s in removed) s.id};

    List<LeagueSeason> merged = kept;
    final List<LeagueSeason> created = <LeagueSeason>[];
    LeagueSeason need(DateTime date) {
      final result = seasonFor(date, mode, merged);
      if (!identical(result.seasons, merged)) {
        merged = result.seasons;
        created.add(result.season);
      }
      return result.season;
    }

    final Map<String, String?> assignments = <String, String?>{};
    for (final LeagueEvent event in events) {
      final String? id = event.id;
      if (id == null || id.isEmpty) continue;
      final String current = event.seasonId ?? '';
      final DateTime? date = DateTime.tryParse(event.date ?? '');
      if (date == null) {
        if (removedIds.contains(current)) assignments[id] = null;
        continue;
      }
      final String target = need(date).id;
      if (target != current) assignments[id] = target;
    }

    final LeagueSeason now = need(today ?? DateTime.now());
    return SeasonAssignmentPlan(
      seasons: merged,
      assignments: assignments,
      createdSeasons: created,
      removedSeasons: removed,
      activeSeasonId: now.id,
    );
  }
}
