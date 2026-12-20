import 'dart:math' as math;

/// Hits per set for both sides of a cornhole match; null where nothing has
/// been entered.
class CornholeScoreSheet {
  const CornholeScoreSheet(this.player1, this.player2);

  /// Reads the sets from a match's two sides. In [doubles] each teammate holds
  /// their own sets: they take turns, starting with number [startingOffset].
  factory CornholeScoreSheet.fromMatch({
    required Map<String, dynamic> player1,
    required Map<String, dynamic> player2,
    required bool doubles,
    required int startingOffset,
  }) {
    final List<List<int>> team1 = _memberSequences(player1);
    final List<List<int>> team2 = _memberSequences(player2);
    if (!doubles || team1.isEmpty || team2.isEmpty) {
      return CornholeScoreSheet(
        parseSequence(player1['sequences']),
        parseSequence(player2['sequences']),
      );
    }
    final int teamSize = math.max(team1.length, team2.length);
    final int sets = math.max(_setCount(team1), _setCount(team2));
    List<int?> side(List<List<int>> team) => <int?>[
      for (int i = 0; i < sets; i++)
        if (team.length == 1)
          _at(team.single, i)
        else if (memberForSet(i, teamSize, startingOffset) < team.length)
          _at(team[memberForSet(i, teamSize, startingOffset)], i ~/ teamSize)
        else
          null,
    ];
    return CornholeScoreSheet(side(team1), side(team2));
  }

  final List<int?> player1;
  final List<int?> player2;

  /// [stored] with the changes made on this phone since it last heard from the
  /// database: what differs between [before] and [now]. Anything else stays as
  /// stored, so a score entered on another phone isn't lost.
  static CornholeScoreSheet merge({
    required CornholeScoreSheet stored,
    required CornholeScoreSheet before,
    required CornholeScoreSheet now,
  }) {
    List<int?> side(List<int?> s, List<int?> b, List<int?> n) => <int?>[
      for (int i = 0; i < math.max(s.length, n.length); i++)
        _at(n, i) == _at(b, i) ? _at(s, i) : _at(n, i),
    ];
    return CornholeScoreSheet(
      side(stored.player1, before.player1, now.player1),
      side(stored.player2, before.player2, now.player2),
    );
  }

  int get length => math.max(player1.length, player2.length);

  int? hits(String side, int set) =>
      _at(side == 'player1' ? player1 : player2, set);

  bool _isComplete(int set) =>
      hits('player1', set) != null && hits('player2', set) != null;

  /// Only one side has thrown in some set.
  bool get hasHalfSet => <int>[for (int i = 0; i < length; i++) i].any(
    (int i) => (hits('player1', i) == null) != (hits('player2', i) == null),
  );

  int get completedSets =>
      <int>[for (int i = 0; i < length; i++) i].where(_isComplete).length;

  int score(String side) {
    int total = 0;
    for (int i = 0; i < length; i++) {
      total += pointsFor(hits(side, i) ?? 0);
    }
    return total;
  }

  /// The side's hits in order, up to the first set without any.
  List<int> sequence(String side) =>
      _untilGap(<int?>[for (int i = 0; i < length; i++) hits(side, i)]);

  /// The sets thrown by teammate [member] of a side with [members] players,
  /// where the larger team has [teamSize]. Someone alone throws every set.
  List<int> memberSequence(
    String side,
    int member, {
    required int members,
    required int teamSize,
    required int startingOffset,
  }) => _untilGap(<int?>[
    for (int i = 0; i < length; i++)
      if (members <= 1 || memberForSet(i, teamSize, startingOffset) == member)
        hits(side, i),
  ]);

  static int pointsFor(int hits) => switch (hits) {
    1 => 1,
    2 => 3,
    _ => 0,
  };

  /// Which teammate throws in [set].
  static int memberForSet(int set, int teamSize, int startingOffset) =>
      teamSize <= 1 ? 0 : (set + startingOffset) % teamSize;

  /// A stored list of hits, which can come back as a map or a single number.
  static List<int> parseSequence(Object? raw) {
    int parse(Object? v) => v is int ? v : int.tryParse('$v') ?? 0;
    if (raw is Map) {
      int order(Object? key) => int.tryParse('$key') ?? 0;
      final List<MapEntry<dynamic, dynamic>> entries = raw.entries.toList()
        ..sort((a, b) => order(a.key).compareTo(order(b.key)));
      return <int>[for (final e in entries) parse(e.value)];
    }
    if (raw is Iterable) return <int>[for (final Object? v in raw) parse(v)];
    final int? single = raw == null ? null : int.tryParse('$raw');
    return <int>[?single];
  }

  static List<List<int>> _memberSequences(Map<String, dynamic> team) {
    final Object? members = team['members'];
    return <List<int>>[
      if (members is List)
        for (final Map<dynamic, dynamic> m in members.whereType<Map>())
          parseSequence(m['sequences']),
    ];
  }

  static int _setCount(List<List<int>> team) =>
      team.map((List<int> s) => s.length).fold(0, math.max) * team.length;

  static List<int> _untilGap(List<int?> hits) =>
      hits.takeWhile((int? h) => h != null).cast<int>().toList();

  static int? _at(List<int?> list, int i) => i < list.length ? list[i] : null;
}
