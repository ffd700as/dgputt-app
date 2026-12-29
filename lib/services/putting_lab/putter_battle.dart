import 'package:dgputt/models/battle_record.dart';
import 'package:dgputt/models/experiment.dart';
import 'package:dgputt/services/putting_lab/round_taps.dart';

export 'package:dgputt/models/battle_record.dart' show BattleStanding;
export 'package:dgputt/services/putting_lab/round_taps.dart' show BattleTap;

/// A battle between putters, or other options such as stances: as many putts
/// with each per round, most hits wins.
///
/// Putters are all thrown, and then the misses or hits are tapped. Only the
/// discs can show what missed, so anything else is putted set by set.
///
/// Only totals count. The rounds are kept just to take the last one back.
class PutterBattle {
  PutterBattle({
    required this.putterIds,
    required this.distanceIndex,
    required this.plannedRounds,
    required this.expectedRate,
    this.usualRate,
    this.puttsEach = 1,
    this.hidden = false,
    LabOrder order = LabOrder.balancedSets,
    int? seed,
    this.countInProgress = true,
    this.parameter = LabParameter.putter,
    this.names = const {},
  }) : assert(putterIds.length >= minPutters),
       assert(putterIds.length <= maxPutters),
       assert(putterIds.toSet().length == putterIds.length),
       assert(plannedRounds > 0),
       assert(puttsEach > 0),
       _turns = order,
       _seed = seed ?? DateTime.now().millisecondsSinceEpoch,
       _order = List.of(putterIds),
       _hits = {for (final String id in putterIds) id: 0} {
    _taps = _nextTaps(RoundTaps(putterIds, puttsEach: puttsEach));
  }

  static const int minPutters = 2;
  static const int maxPutters = 10;

  /// In the order they started.
  final List<String> putterIds;
  final int distanceIndex;
  final int plannedRounds;

  /// With each, every round.
  final int puttsEach;

  /// The standings stay hidden until the battle is over.
  final bool hidden;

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

  /// How the options take turns, set by set.
  final LabOrder _turns;

  /// Makes a random order the same when the battle is opened again.
  final int _seed;

  List<String> _order;
  Map<String, int> _hits;
  late RoundTaps _taps;

  /// Hits of the sets putted in the round under way.
  List<int> _sets = const [];
  final List<_Round> _past = [];

  /// Rounds saved so far.
  int get rounds => _past.length;

  /// The player has asked for the result.
  bool _ended = false;

  bool get isOver => _ended || rounds >= plannedRounds;
  bool get canUndo => !_ended && hasStarted;

  /// Whether there is anything to keep. A few taps alone are not.
  bool get hasStarted => _past.isNotEmpty || _sets.isNotEmpty;

  /// One option at a time, instead of all at once.
  bool get bySets => parameter != LabParameter.putter;

  /// The round being scored, when all are thrown at once.
  RoundTaps get taps => _taps;

  int get putterCount => _order.length;

  /// Every putt of the saved rounds, whichever putter.
  int get totalPutts => rounds * puttsEach * putterCount;
  int get totalHits => _hits.values.fold(0, (int a, int b) => a + b);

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

  /// Settles the result as it stands. It may be saved from here on, even when
  /// the phone never hears so, and is then not to change.
  void end() => _ended = true;

  // All at once.

  /// One more miss or hit with a putter.
  void tapOn(String putterId) {
    if (!isOver) _taps = _taps.tapped(putterId);
  }

  void chooseTap(BattleTap tap) {
    if (!isOver) _taps = _taps.choose(tap);
  }

  void saveRound() {
    if (!isOver) _save({for (final String id in _order) id: _taps.hitsOf(id)});
  }

  // Set by set.

  /// The sets of the round under way, in order. Those to come have no hits.
  List<({int option, int? hits})> get turns => [
    for (final (int at, int option) in _turnsOf(rounds).indexed)
      (option: option, hits: at < _sets.length ? _sets[at] : null),
  ];

  /// Which of [turns] is next.
  int get turn => _sets.length;

  /// Every option once.
  List<int> _turnsOf(int round) {
    final List<int> all = [for (int i = 0; i < putterCount; i++) i];
    return switch (_turns) {
      LabOrder.balancedSets => round.isEven ? all : [...all.reversed],
      LabOrder.randomSets => labShuffled(putterCount, '$_seed/$round'),
      _ => all,
    };
  }

  /// Saves the round with the last option.
  void addSet(int hits) {
    if (isOver) return;
    _sets = [..._sets, hits];
    if (_sets.length < putterCount) return;
    _save({for (final t in turns) putterIds[t.option]: t.hits!});
  }

  void _save(Map<String, int> round) {
    _past.add((order: _order, hits: _hits, taps: _taps, sets: _sets));
    _hits = {
      for (final MapEntry<String, int> e in _hits.entries)
        e.key: e.value + round[e.key]!,
    };
    final Map<String, int> before = {
      for (final (int i, String id) in _order.indexed) id: i,
    };
    _order = List.of(_order)
      ..sort((String a, String b) {
        final int byHits = _hits[b]!.compareTo(_hits[a]!);
        return byHits != 0 ? byHits : before[a]!.compareTo(before[b]!);
      });
    _taps = _nextTaps(_taps);
    _sets = const [];
  }

  /// Back to the last round as it was right before it was saved, or only one
  /// set back when the options take turns.
  void undo() {
    if (_ended) return;
    if (_sets.isEmpty) {
      if (_past.isEmpty) return;
      final _Round last = _past.removeLast();
      _order = last.order;
      _hits = last.hits;
      _taps = last.taps;
      _sets = last.sets;
    }
    if (_sets.isNotEmpty) _sets = _sets.sublist(0, _sets.length - 1);
  }

  /// The same battle from the start.
  PutterBattle again() => PutterBattle(
    putterIds: putterIds,
    distanceIndex: distanceIndex,
    plannedRounds: plannedRounds,
    puttsEach: puttsEach,
    hidden: hidden,
    order: _turns,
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
    puttsEach: puttsEach,
    hits: {for (final BattleStanding s in standings) s.putterId: s.hits},
    parameter: parameter,
    names: names,
  );

  /// Everything needed to go on later, undo included.
  Map<String, Object?> toJson() => {
    'putters': putterIds,
    'distanceIndex': distanceIndex,
    'plannedRounds': plannedRounds,
    'puttsEach': puttsEach,
    'hidden': hidden,
    'order': _turns.name,
    'seed': _seed,
    'expectedRate': expectedRate,
    'usualRate': usualRate,
    'countInProgress': countInProgress,
    'parameter': parameter.name,
    'names': names,
    'rounds': [for (final _Round r in _past) bySets ? r.sets : r.taps.toJson()],
    'now': bySets ? _sets : _taps.toJson(),
    'ended': _ended,
  };

  /// Plays the rounds again. Null when [json] is not a battle.
  static PutterBattle? fromJson(Object? json) {
    try {
      final Map<String, Object?> all = json! as Map<String, Object?>;
      final List<String> ids = (all['putters']! as List)
          .cast<String>()
          .toList();
      final int puttsEach = all['puttsEach'] as int? ?? 1;
      final PutterBattle battle = PutterBattle(
        putterIds: ids,
        distanceIndex: all['distanceIndex']! as int,
        plannedRounds: all['plannedRounds']! as int,
        puttsEach: puttsEach,
        hidden: all['hidden'] == true,
        order: LabOrder.parse(all['order']),
        seed: all['seed'] as int? ?? 0,
        expectedRate: (all['expectedRate']! as num).toDouble(),
        usualRate: (all['usualRate'] as num?)?.toDouble(),
        countInProgress: all['countInProgress']! as bool,
        parameter: all['parameter'] == null
            ? LabParameter.putter
            : LabParameter.parse(all['parameter']),
        names: {...?(all['names'] as Map?)?.cast<String, String>()},
      );
      for (final (int i, Object? round) in [
        ...all['rounds']! as List,
        all['now'],
      ].indexed) {
        final bool saved = i < (all['rounds']! as List).length;
        if (round is List) {
          round.cast<int>().forEach(battle.addSet);
          continue;
        }
        final RoundTaps taps = RoundTaps.fromJson(
          round,
          ids,
          puttsEach: puttsEach,
        );
        if (!battle.bySets) {
          battle._taps = taps;
          if (saved) battle.saveRound();
        } else if (saved) {
          // The first battles were tapped, whatever was tested.
          for (final t in battle.turns) {
            battle.addSet(taps.hitsOf(ids[t.option]));
          }
        }
      }
      if (all['ended'] == true) battle.end();
      return battle;
    } on Object {
      return null;
    }
  }

  RoundTaps _nextTaps(RoundTaps last) =>
      last.next(expectedRate: expectedRate, hits: totalHits, putts: totalPutts);
}

/// The battle right before a round was saved.
typedef _Round = ({
  List<String> order,
  Map<String, int> hits,
  RoundTaps taps,
  List<int> sets,
});
