import 'package:dgputt/services/data/db_service.dart';
import 'package:dgputt/services/data/personal_best_service.dart';

/// Resolves the "best true thing" highlight badge for a finished session using
/// a priority ladder over the player's live stats. Reused across game share
/// flows.
///
/// Read [loadStats] once *before* the current round is saved (e.g. when the
/// game starts), then call [describe] synchronously at finish time - so the
/// stored bests/averages reflect the previous state, not the current round.
class SessionHighlightService {
  SessionHighlightService({DbService? db}) : _db = db ?? DbService();

  final DbService _db;

  /// Round-count milestones that earn a badge.
  static const List<int> _milestones = [100, 1000, 10000, 100000];

  /// Evergreen fallback shown when nothing higher on the ladder fired.
  static const String fallback = 'PUTTING IN THE EFFORT';

  /// The badge texts that mark a genuine personal achievement - as opposed to
  /// a round-count milestone, "above my average", or the evergreen fallback.
  /// Callers (e.g. the post-round summary) use this to decide whether to
  /// swap other copy out for the highlight badge.
  static const Set<String> personalAchievements = {
    'PERSONAL BEST',
    'FLAWLESS',
    'TIED MY BEST',
    'BEST THIS YEAR',
    'BEST THIS MONTH',
  };

  /// Load the player's full stats node (`_totalStats/user/{uid}`). Returns null
  /// on any error (offline / missing) so [describe] falls back gracefully.
  Future<Map?> loadStats() async {
    try {
      final value = (await _db.fetchTotalUserData()).snapshot.value;
      return value is Map ? value : null;
    } catch (_) {
      return null;
    }
  }

  /// The highlight descriptor for a just-finished session.
  ///
  /// [value] is the comparable result (score, or putts for lower-is-better
  /// games); [flawless] is whether the session was perfect.
  String describe({
    required Map? stats,
    required String game,
    required String statsKey,
    required int value,
    required bool flawless,
    required DateTime date,
    String? gameName,
  }) {
    final year = date.year.toString();
    final month = date.month.toString();

    final allTime = _node(stats, ['statsPerGame', statsKey]);
    final yearNode = _node(stats, [year, 'statsPerGame', statsKey]);
    final monthNode = _node(stats, [year, month, 'statsPerGame', statsKey]);

    final allTimePb = _pb(allTime);
    final yearPb = _pb(yearNode);
    final monthPb = _pb(monthNode);
    final rounds = _int(allTime?['rounds']) ?? 0;
    final yearRounds = _int(yearNode?['rounds']) ?? 0;
    final monthRounds = _int(monthNode?['rounds']) ?? 0;
    final totalScore = _int(allTime?['score']);

    // 1. New all-time record.
    if (PersonalBestService.beats(
      game: game,
      storedPb: allTimePb,
      value: value,
    )) {
      return 'PERSONAL BEST';
    }
    // 2. Round-count milestone (this session is round #rounds+1). High on the
    // ladder because it rarely fires and is worth celebrating over a good score.
    final roundNumber = rounds + 1;
    if (_milestones.contains(roundNumber)) {
      final name = (gameName ?? game).trim();
      final prefix = name.isEmpty ? '' : '$name ';
      return '${prefix}ROUND #${_thousands(roundNumber)}';
    }
    // 3. Perfect score.
    if (flawless) return 'FLAWLESS';
    // 4. Equalled the all-time best.
    if (allTimePb != null && value == allTimePb) return 'TIED MY BEST';
    // 5. Best this year, else this month (year wins if both). Guarded by
    // rounds-so-far, not just a null PB: a period's very first round is never
    // "the best this year/month" - it's the only round, so it hasn't beaten
    // anything yet.
    if (yearRounds > 0 &&
        PersonalBestService.beats(game: game, storedPb: yearPb, value: value)) {
      return 'BEST THIS YEAR';
    }
    if (monthRounds > 0 &&
        PersonalBestService.beats(
          game: game,
          storedPb: monthPb,
          value: value,
        )) {
      return 'BEST THIS MONTH';
    }
    // 6. Above the all-time average.
    if (totalScore != null && rounds > 0) {
      final average = totalScore / rounds;
      final above = PersonalBestService.lowerIsBetter(game)
          ? value < average
          : value > average;
      if (above) return 'ABOVE MY AVERAGE';
    }
    // 7. Fallback.
    return fallback;
  }

  /// Walk [root] down [path], returning the map at the end or null.
  Map? _node(Map? root, List<String> path) {
    dynamic current = root;
    for (final key in path) {
      if (current is Map && current[key] != null) {
        current = current[key];
      } else {
        return null;
      }
    }
    return current is Map ? current : null;
  }

  int? _pb(Map? node) {
    final v = _int(node?['pb']);
    return (v != null && v > 0) ? v : null;
  }

  int? _int(dynamic v) => v is num ? v.toInt() : null;

  /// Format an integer with thousands separators, e.g. 1000 -> "1,000".
  static String _thousands(int n) {
    final s = n.toString();
    final buffer = StringBuffer();
    for (var i = 0; i < s.length; i++) {
      if (i > 0 && (s.length - i) % 3 == 0) buffer.write(',');
      buffer.write(s[i]);
    }
    return buffer.toString();
  }
}
