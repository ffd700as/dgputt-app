/// A putter's total and place in a battle.
typedef BattleStanding = ({String putterId, int hits, int place});

/// A finished putter battle.
class BattleRecord {
  const BattleRecord({
    required this.id,
    required this.finishedAt,
    required this.distanceIndex,
    required this.rounds,
    required this.hits,
  });

  final String id;
  final int finishedAt;
  final int distanceIndex;
  final int rounds;

  /// By putter id.
  final Map<String, int> hits;

  static BattleRecord? fromJson(String id, Object? json) {
    if (json is! Map || json['putters'] is! Map) return null;
    int number(Object? v) => (v as num?)?.toInt() ?? 0;
    return BattleRecord(
      id: id,
      finishedAt: number(json['finishedAt']),
      distanceIndex: number(json['distanceIndex']),
      rounds: number(json['rounds']),
      hits: {
        for (final MapEntry<Object?, Object?> e
            in (json['putters'] as Map).entries)
          '${e.key}': number(e.value),
      },
    );
  }

  /// Best first. Putters with the same total share a place.
  List<BattleStanding> get standings {
    final List<String> ids = hits.keys.toList();
    final Map<String, int> before = {
      for (final (int i, String id) in ids.indexed) id: i,
    };
    ids.sort((String a, String b) {
      final int byHits = hits[b]!.compareTo(hits[a]!);
      return byHits != 0 ? byHits : before[a]!.compareTo(before[b]!);
    });
    return [
      for (final String id in ids)
        (putterId: id, hits: hits[id]!, place: placeOf(id)),
    ];
  }

  /// Everyone in first place: a tie is a shared title.
  List<String> get champions => [
    for (final BattleStanding s in standings)
      if (s.place == 1) s.putterId,
  ];

  int get totalHits => hits.values.fold(0, (int a, int b) => a + b);
  int get totalPutts => rounds * hits.length;

  int placeOf(String putterId) =>
      1 + hits.values.where((int h) => h > hits[putterId]!).length;

  bool isShared(String putterId) =>
      hits.values.where((int h) => h == hits[putterId]).length > 1;
}

/// What a putter has done in battles.
class PutterStats {
  PutterStats(this.putterId, Iterable<BattleRecord> all, {int? distanceIndex})
    : battles =
          [
            for (final BattleRecord b in all)
              if (b.hits.containsKey(putterId) &&
                  (distanceIndex == null || b.distanceIndex == distanceIndex))
                b,
          ]..sort(
            (BattleRecord a, BattleRecord b) =>
                b.finishedAt.compareTo(a.finishedAt),
          );

  final String putterId;

  /// Latest first.
  final List<BattleRecord> battles;

  int get hits =>
      battles.fold(0, (int sum, BattleRecord b) => sum + b.hits[putterId]!);
  int get putts => battles.fold(0, (int sum, BattleRecord b) => sum + b.rounds);

  /// First places, shared ones too.
  int get titles =>
      battles.where((BattleRecord b) => b.placeOf(putterId) == 1).length;

  /// Null without a putt.
  double? get rate => putts == 0 ? null : hits / putts;

  /// Hits and putts from every distance it has battled at, nearest first.
  Map<int, (int, int)> get byDistance {
    final List<int> distances = {
      for (final BattleRecord b in battles) b.distanceIndex,
    }.toList()..sort();
    return {
      for (final int d in distances)
        d: battles.where((BattleRecord b) => b.distanceIndex == d).fold(
          (0, 0),
          ((int, int) sum, BattleRecord b) =>
              (sum.$1 + b.hits[putterId]!, sum.$2 + b.rounds),
        ),
    };
  }
}
