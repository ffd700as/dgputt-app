import 'package:dgputt/services/league/league_stats_totals_service.dart';

enum CompareKind { none, league, practice, player }

/// What the player picked to compare their stats with.
class CompareChoice {
  const CompareChoice._(this.kind, [this.uid]);
  const CompareChoice.player(String uid) : this._(CompareKind.player, uid);

  static const CompareChoice none = CompareChoice._(CompareKind.none);
  static const CompareChoice league = CompareChoice._(CompareKind.league);
  static const CompareChoice practice = CompareChoice._(CompareKind.practice);

  final CompareKind kind;

  /// Only for a player.
  final String? uid;

  @override
  bool operator ==(Object other) =>
      other is CompareChoice && other.kind == kind && other.uid == uid;

  @override
  int get hashCode => Object.hash(kind, uid);
}

/// The numbers shown next to the player's own.
class StatsComparison {
  const StatsComparison({
    required this.choice,
    required this.label,
    required this.shortLabel,
    required this.putts,
  });

  final CompareChoice choice;
  final String label;

  /// Fits in a box: "League", "Practice" or a first name.
  final String shortLabel;
  final PuttTotals putts;
}

class CompareCandidate {
  const CompareCandidate({
    required this.uid,
    required this.name,
    required this.putts,
  });

  final String uid;
  final String name;
  final PuttTotals putts;
}

/// A player's place on the leaderboard, in leaderboard order.
typedef Standing = ({String uid, int place});

/// Which candidates to put first, with the reason shown under each name.
///
/// [met] counts Cornhole matches against each player.
Map<String, String> compareSuggestions({
  required Set<String> candidates,
  required List<Standing> standings,
  required String me,
  required Map<String, int> met,
  required String Function(int place) placeLabel,
  String? lastCompared,
}) {
  final Map<String, String> out = <String, String>{};
  void suggest(String? uid, String reason) {
    if (uid != null && candidates.contains(uid)) {
      out.putIfAbsent(uid, () => reason);
    }
  }

  suggest(lastCompared, 'Last compared');

  final int mine = standings.indexWhere((s) => s.uid == me);
  if (mine >= 0) {
    // The nearest one there are enough putts from.
    void neighbour(Iterable<Standing> nearestFirst, String side) {
      for (final (int i, Standing s) in nearestFirst.indexed) {
        if (!candidates.contains(s.uid)) continue;
        final String place = placeLabel(s.place);
        suggest(s.uid, switch (s.place == standings[mine].place) {
          true => 'Level with you, $place',
          false when i == 0 => 'Just $side you, $place',
          false => '${side[0].toUpperCase()}${side.substring(1)} you, $place',
        });
        return;
      }
    }

    neighbour(standings.take(mine).toList().reversed, 'ahead of');
    neighbour(standings.skip(mine + 1), 'behind');
  }
  suggest(standings.firstOrNull?.uid, 'Leads the leaderboard');

  String? rival;
  for (final MapEntry<String, int> e in met.entries) {
    if (e.value < 2 || !candidates.contains(e.key)) continue;
    if (rival == null || e.value > met[rival]!) rival = e.key;
  }
  if (rival != null) suggest(rival, 'Met ${met[rival]} times in Cornhole');
  return out;
}

/// Fewer putts than this from a distance say too little to put in words.
const int _minPutts = 10;

/// One sentence on where the player stands against [other], or null when
/// there is too little to go on. [distances] are labels, by distance index.
String? comparisonSentence(
  PuttTotals you,
  StatsComparison other,
  List<String> distances,
) {
  int percent(PuttTotals t, int i) =>
      (t.hitsPerDst[i] / t.puttsPerDst[i] * 100).round();
  final List<int> shared = [
    for (int i = 0; i < you.puttsPerDst.length && i < distances.length; i++)
      if (you.puttsPerDst[i] >= _minPutts &&
          other.putts.puttsPerDst[i] >= _minPutts)
        i,
  ];
  if (shared.isEmpty) return null;
  int gap(int i) => percent(you, i) - percent(other.putts, i);

  if (other.choice.kind == CompareKind.practice) {
    final int widest = shared.reduce(
      (a, b) => gap(b).abs() > gap(a).abs() ? b : a,
    );
    if (gap(widest) == 0) {
      return 'You putt the same in the league and in practice.';
    }
    return 'The gap is biggest from ${distances[widest]}: '
        '${percent(you, widest)}% in the league, '
        '${percent(other.putts, widest)}% in practice.';
  }

  final List<int> ahead = [
    for (final int i in shared)
      if (gap(i) > 0) i,
  ];
  final List<int> behind = [
    for (final int i in shared)
      if (gap(i) < 0) i,
  ];
  final bool league = other.choice.kind == CompareKind.league;
  final String them = league ? 'the league' : other.shortLabel;
  final String they = league ? 'The league' : other.shortLabel;
  String list(List<int> of) {
    final List<String> names = [for (final int i in of) distances[i]];
    if (names.length == 1) return names.single;
    return '${names.sublist(0, names.length - 1).join(', ')} and ${names.last}';
  }

  if (ahead.isEmpty && behind.isEmpty) return 'You are level with $them.';
  // "Every distance" would be odd about one or two.
  final bool many = shared.length > 2;
  if (many && ahead.length == shared.length) {
    return 'You are ahead of $them from every distance.';
  }
  if (many && behind.length == shared.length) {
    return '$they is ahead from every distance.';
  }
  if (many && behind.length == 1 && ahead.length == shared.length - 1) {
    return 'You are ahead of $them from every distance except '
        '${list(behind)}.';
  }
  if (ahead.isEmpty) return '$they is ahead from ${list(behind)}.';
  // Naming only where they are ahead would hide being behind from most.
  if (many &&
      ahead.length < behind.length &&
      ahead.length + behind.length == shared.length) {
    return 'You are ahead from ${list(ahead)}. '
        '$they is ahead from the other distances.';
  }
  return 'You are ahead of $them from ${list(ahead)}.';
}
