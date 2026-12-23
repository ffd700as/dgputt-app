import 'package:dgputt/models/battle_record.dart';
import 'package:dgputt/models/experiment.dart';

export 'package:dgputt/models/battle_record.dart' show BattleStanding;

/// What the player taps after a round; every other putter did the opposite.
enum BattleTap { misses, hits }

/// A battle between putters, or other options such as stances: one putt with
/// each per round, most hits wins.
///
/// Only totals count. The rounds are kept just to take the last one back.
class PutterBattle {
  PutterBattle({
    required this.putterIds,
    required this.distanceIndex,
    required this.plannedRounds,
    required this.expectedRate,
    this.usualRate,
    this.countInProgress = true,
    this.parameter = LabParameter.putter,
    this.names = const {},
  }) : assert(putterIds.length >= minPutters),
       assert(putterIds.length <= maxPutters),
       assert(putterIds.toSet().length == putterIds.length),
       assert(plannedRounds > 0),
       _order = List.of(putterIds),
       _hits = {for (final String id in putterIds) id: 0} {
    _tap = _suggestedTap(BattleTap.misses);
    _missed = _untouched();
  }

  static const int minPutters = 2;
  static const int maxPutters = 10;

  /// How many putts [expectedRate] weighs against those of the battle, so one
  /// odd round does not turn the scoring around.
  static const int _expectedPutts = 10;

  /// Below this hit rate there are clearly fewer hits to tap, above
  /// [_mostlyHits] clearly fewer misses. In between nothing changes.
  static const double _mostlyMisses = 0.45;
  static const double _mostlyHits = 0.55;

  /// In the order they started.
  final List<String> putterIds;
  final int distanceIndex;
  final int plannedRounds;

  /// The player's hit rate from this distance before the battle, 0 to 1.
  final double expectedRate;

  /// What the player usually makes from this distance, 0 to 1. Null when they
  /// have too few putts from it to say.
  final double? usualRate;

  /// What battles it out.
  final LabParameter parameter;

  /// The options by id, empty when they are putters.
  final Map<String, String> names;

  /// Whether the putts also count in the player's statistics.
  final bool countInProgress;

  List<String> _order;
  Map<String, int> _hits;
  late Set<String> _missed;
  late BattleTap _tap;
  bool _tapChosen = false;
  final List<_Round> _past = [];

  /// Rounds saved so far.
  int get rounds => _past.length;

  bool get isOver => rounds >= plannedRounds;
  bool get canUndo => _past.isNotEmpty;

  BattleTap get tap => _tap;

  /// How many putters missed in the round being scored.
  int get missedCount => _missed.length;
  int get putterCount => _order.length;

  /// Every putt of the battle, whichever putter.
  int get totalPutts => rounds * putterCount;
  int get totalHits => _hits.values.fold(0, (int a, int b) => a + b);

  bool missed(String putterId) => _missed.contains(putterId);

  Map<String, int> get hits => Map.unmodifiable(_hits);

  /// Best first. Putters with the same total share a place, and keep the
  /// order they had so that rows never swap without a reason.
  List<BattleStanding> get standings => [
    for (final String id in _order)
      (
        putterId: id,
        hits: _hits[id]!,
        place: 1 + _hits.values.where((int h) => h > _hits[id]!).length,
      ),
  ];

  /// Everyone in first place: a tie is a shared title.
  List<String> get champions => [
    for (final BattleStanding s in standings)
      if (s.place == 1) s.putterId,
  ];

  /// Turns a hit into a miss, or back.
  void toggle(String putterId) {
    if (isOver || !_hits.containsKey(putterId)) return;
    if (!_missed.remove(putterId)) _missed.add(putterId);
  }

  /// The player's own choice, which sticks for the rest of the battle. Starts
  /// the round over with nothing tapped.
  void chooseTap(BattleTap tap) {
    if (isOver) return;
    _tap = tap;
    _tapChosen = true;
    _missed = _untouched();
  }

  void saveRound() {
    if (isOver) return;
    _past.add(
      _Round(
        order: _order,
        hits: _hits,
        missed: _missed,
        tap: _tap,
        tapChosen: _tapChosen,
      ),
    );
    _hits = {
      for (final MapEntry<String, int> e in _hits.entries)
        e.key: e.value + (_missed.contains(e.key) ? 0 : 1),
    };
    final Map<String, int> before = {
      for (final (int i, String id) in _order.indexed) id: i,
    };
    _order = List.of(_order)
      ..sort((String a, String b) {
        final int byHits = _hits[b]!.compareTo(_hits[a]!);
        return byHits != 0 ? byHits : before[a]!.compareTo(before[b]!);
      });
    if (!_tapChosen) _tap = _suggestedTap(_tap);
    _missed = _untouched();
  }

  /// Back to the last round as it was right before it was saved.
  void undoRound() {
    if (_past.isEmpty) return;
    final _Round last = _past.removeLast();
    _order = last.order;
    _hits = last.hits;
    _missed = last.missed;
    _tap = last.tap;
    _tapChosen = last.tapChosen;
  }

  /// The same battle from the start.
  PutterBattle again() => PutterBattle(
    putterIds: putterIds,
    distanceIndex: distanceIndex,
    plannedRounds: plannedRounds,
    expectedRate: expectedRate,
    usualRate: usualRate,
    countInProgress: countInProgress,
    parameter: parameter,
    names: names,
  );

  /// The result as it stands.
  BattleRecord toRecord(String id) => BattleRecord(
    id: id,
    finishedAt: DateTime.now().millisecondsSinceEpoch,
    distanceIndex: distanceIndex,
    rounds: rounds,
    hits: {for (final BattleStanding s in standings) s.putterId: s.hits},
    parameter: parameter,
    names: names,
  );

  /// Everything needed to go on later, undo included.
  Map<String, Object?> toJson() => {
    'putters': putterIds,
    'distanceIndex': distanceIndex,
    'plannedRounds': plannedRounds,
    'expectedRate': expectedRate,
    'usualRate': usualRate,
    'countInProgress': countInProgress,
    'parameter': parameter.name,
    'names': names,
    'rounds': [
      for (final _Round r in _past) _tapped(r.missed, r.tap, r.tapChosen),
    ],
    'now': _tapped(_missed, _tap, _tapChosen),
  };

  static Map<String, Object?> _tapped(
    Set<String> missed,
    BattleTap tap,
    bool chosen,
  ) => {'missed': missed.toList(), 'tap': tap.name, 'chosen': chosen};

  /// Plays the rounds again. Null when [json] is not a battle.
  static PutterBattle? fromJson(Object? json) {
    try {
      final Map<String, Object?> all = json! as Map<String, Object?>;
      final PutterBattle battle = PutterBattle(
        putterIds: (all['putters']! as List).cast<String>().toList(),
        distanceIndex: all['distanceIndex']! as int,
        plannedRounds: all['plannedRounds']! as int,
        expectedRate: (all['expectedRate']! as num).toDouble(),
        usualRate: (all['usualRate'] as num?)?.toDouble(),
        countInProgress: all['countInProgress']! as bool,
        parameter: all['parameter'] == null
            ? LabParameter.putter
            : LabParameter.parse(all['parameter']),
        names: {...?(all['names'] as Map?)?.cast<String, String>()},
      );
      void tapped(Object? state) {
        final Map<String, Object?> now = state! as Map<String, Object?>;
        battle
          .._missed = (now['missed']! as List).cast<String>().toSet()
          .._tap = BattleTap.values.byName(now['tap']! as String)
          .._tapChosen = now['chosen']! as bool;
      }

      for (final Object? round in all['rounds']! as List) {
        tapped(round);
        battle.saveRound();
      }
      tapped(all['now']);
      return battle;
    } on Object {
      return null;
    }
  }

  Set<String> _untouched() =>
      _tap == BattleTap.misses ? <String>{} : _order.toSet();

  /// Whichever leaves the least to tap.
  BattleTap _suggestedTap(BattleTap current) {
    final int hits = _hits.values.fold(0, (int a, int b) => a + b);
    final int putts = rounds * putterCount;
    final double rate =
        (expectedRate * _expectedPutts + hits) / (_expectedPutts + putts);
    if (rate < _mostlyMisses) return BattleTap.hits;
    if (rate > _mostlyHits) return BattleTap.misses;
    return current;
  }
}

/// The battle right before a round was saved.
class _Round {
  const _Round({
    required this.order,
    required this.hits,
    required this.missed,
    required this.tap,
    required this.tapChosen,
  });

  final List<String> order;
  final Map<String, int> hits;
  final Set<String> missed;
  final BattleTap tap;
  final bool tapChosen;
}
