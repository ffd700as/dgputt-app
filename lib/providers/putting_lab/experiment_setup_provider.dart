import 'dart:math' as math;

import 'package:dgputt/models/battle_entry.dart';
import 'package:dgputt/models/experiment.dart';
import 'package:dgputt/models/putter.dart';
import 'package:dgputt/providers/putting_lab/putting_lab_provider.dart';
import 'package:dgputt/services/putting_lab/distance_advice.dart';
import 'package:dgputt/services/putting_lab/putter_battle.dart';
import 'package:flutter/foundation.dart';

/// How an experiment is run.
enum LabMode {
  battle('Battle', 'A set number of rounds. Most hits wins.'),
  comparison(
    'Comparison',
    'No set number of putts. Go on until you are satisfied with the answer.',
  );

  const LabMode(this.label, this.description);

  final String label;
  final String description;
}

/// An option while it is being set up. Not a value: two that are the same are
/// still two.
class SetupOption {
  SetupOption(this.value);

  /// The name, or the id of a putter. Empty until there is one.
  String value;
}

/// The next experiment: what is tested, how, from where and for how long.
class ExperimentSetupProvider extends ChangeNotifier {
  ExperimentSetupProvider({
    required this.lab,
    this.parameter = LabParameter.putter,
    this.mode = LabMode.comparison,
    List<String> putterIds = const [],
    List<String> names = const [],
    int? distanceIndex,
  }) : _distances = [distanceIndex ?? 4],
       _distanceChosen = distanceIndex != null {
    final List<String> start = isPutters ? putterIds : names;
    if (start.isNotEmpty) _rows[parameter] = _rowsOf(start);
  }

  /// Knows the player's putters and tags.
  final PuttingLabProvider lab;

  static const int minRounds = 5;
  static const int maxRounds = 50;
  static const int roundStep = 5;

  LabParameter parameter;
  LabMode mode;

  /// By type, so that going to another and back changes nothing.
  final Map<LabParameter, List<SetupOption>> _rows = {};

  /// Where the best option shows quickest. Null while the player's statistics
  /// are being read.
  DistanceAdvice? advice;

  /// 8 m, until there is a recommendation.
  final List<int> _distances;
  bool _distanceChosen;

  int rounds = 20;

  /// Null until the player picks a number, as what suits depends on the type.
  int? _puttsPerSet;
  LabOrder order = LabOrder.balancedSets;
  bool sealed = false;
  bool countInProgress = true;
  bool _disposed = false;

  bool get isBattle => mode == LabMode.battle;
  bool get isPutters => parameter == LabParameter.putter;

  void setParameter(LabParameter value) => _set(() => parameter = value);
  void setMode(LabMode value) => _set(() => mode = value);
  void setOrder(LabOrder value) => _set(() => order = value);
  void setSealed(bool value) => _set(() => sealed = value);
  void setCountInProgress(bool value) => _set(() => countInProgress = value);

  // The options.

  /// Never fewer than an experiment needs. Putters start out not chosen, as
  /// nobody can guess which ones are to meet.
  List<SetupOption> get rows => _rows.putIfAbsent(
    parameter,
    () => _rowsOf(
      isPutters
          ? const []
          : parameter.isTyped
          ? parameter.suggestions
          : parameter.choices.take(LabExperiment.minOptions),
    ),
  );

  static List<SetupOption> _rowsOf(Iterable<String> values) => [
    for (final String value in values) SetupOption(value),
    for (int i = values.length; i < LabExperiment.minOptions; i++)
      SetupOption(''),
  ];

  /// The putter of [option]. Null when none is chosen, or it was retired since.
  Putter? putterOf(SetupOption option) => switch (lab.putter(option.value)) {
    final Putter p when !p.retired => p,
    _ => null,
  };

  List<String> get _choices => isPutters
      ? [for (final Putter p in lab.putters) p.id]
      : lab.choicesFor(parameter);

  /// What [option] can be: everything another option is not.
  List<String> choicesFor(SetupOption option) {
    final Set<String> taken = {
      for (final SetupOption o in rows)
        if (o != option) o.value,
    };
    return [
      for (final String c in _choices)
        if (!taken.contains(c)) c,
    ];
  }

  Iterable<String> get _freeChoices =>
      _choices.where((String c) => !rows.any((SetupOption o) => o.value == c));

  /// There can always be another putter, as new ones can be added.
  bool get canAdd =>
      rows.length < LabExperiment.maxOptions &&
      (parameter.isTyped || isPutters || _freeChoices.isNotEmpty);

  void add() => _set(
    () => rows.add(
      SetupOption(parameter.isTyped ? '' : _freeChoices.firstOrNull ?? ''),
    ),
  );

  void change(SetupOption option, String value) =>
      _set(() => option.value = value);

  bool get canRemove => rows.length > LabExperiment.minOptions;

  void remove(SetupOption option) => _set(() => rows.remove(option));

  /// Adds a putter to the player's own, and makes it [option]. A player has one
  /// of each, so when another option already has it, the two trade places.
  Future<String> addPutter(
    SetupOption option,
    String moldId,
    String plasticId,
  ) async {
    final String id = await lab.addPutter(moldId, plasticId);
    _set(() {
      for (final SetupOption o in rows) {
        if (o.value == id) o.value = option.value;
      }
      option.value = id;
    });
    return id;
  }

  /// What is tested. Null until every option is there, and all are different.
  List<LabOption>? get options {
    if (isPutters) {
      final List<Putter> putters = [
        for (final SetupOption o in rows) ?putterOf(o),
      ];
      if (putters.length < rows.length) return null;
      // The mold is enough, unless there are more of it.
      bool same(Putter p) =>
          putters.where((Putter o) => o.shortName == p.shortName).length > 1;
      return [
        for (final Putter p in putters)
          LabOption(same(p) ? p.fullName : p.shortName, putterId: p.id),
      ];
    }
    final List<LabOption> all = [
      for (final SetupOption o in rows) LabOption(o.value.trim()),
    ];
    final Set<String> different = {
      for (final LabOption o in all) o.name.toLowerCase(),
    };
    return different.length < all.length || different.contains('') ? null : all;
  }

  // Where from, and how long.

  /// Only recommends a distance and what to tap in the first round of a
  /// battle, so nothing waits for it.
  void recommend(DistanceAdvice read) => _set(() {
    advice = read;
    if (!_distanceChosen) _distances[0] = read.best;
  });

  /// A battle is from one distance, a comparison from up to three.
  List<int> get distances =>
      List.unmodifiable(isBattle ? _distances.take(1) : _distances);

  bool get canAddDistance =>
      !isBattle && _distances.length < LabExperiment.maxDistances;

  void setDistance(int index, {int at = 0}) => _set(() {
    _distanceChosen = true;
    // One that is already there, but not shown in a battle, trades places.
    final int other = _distances.indexOf(index);
    if (other >= 0) _distances[other] = _distances[at];
    _distances[at] = index;
  });

  /// The next one further out of [count], or else the closest free one.
  void addDistance(int count) => _set(() {
    _distanceChosen = true;
    final List<int> free = [
      for (int d = 0; d < count; d++)
        if (!_distances.contains(d)) d,
    ];
    _distances.add(
      free.firstWhere((int d) => d > _distances.last, orElse: () => free.first),
    );
  });

  void removeDistance(int at) => _set(() => _distances.removeAt(at));

  void changeRounds(int steps) => _set(
    () => rounds = (rounds + steps * roundStep).clamp(minRounds, maxRounds),
  );

  int get puttsPerSet =>
      _puttsPerSet ?? LabExperiment.usualPuttsPerSet(parameter);

  void changePuttsPerSet(int by) => _set(
    () => _puttsPerSet = math.min(
      math.max(puttsPerSet + by, LabExperiment.minPuttsPerSet),
      LabExperiment.maxPuttsPerSet,
    ),
  );

  // What it becomes.

  PutterBattle newBattle() {
    final DistanceAdvice advice = this.advice ?? DistanceAdvice();
    final int distance = _distances.first;
    final List<LabOption> all = options!;
    final Map<String, String> names = isPutters
        ? const {}
        : {
            for (final (int i, LabOption o) in all.indexed)
              labLetters[i]: o.name,
          };
    return PutterBattle(
      putterIds: isPutters
          ? [for (final LabOption o in all) o.putterId!]
          : [...names.keys],
      distanceIndex: distance,
      plannedRounds: rounds,
      expectedRate: advice.expectedRate(distance),
      usualRate: advice.usualRate(distance),
      countInProgress: countInProgress,
      parameter: parameter,
      names: names,
    );
  }

  /// Who takes part in [battle], by id.
  Map<String, BattleEntry> entriesOf(PutterBattle battle) =>
      lab.entries(battle.putterIds, battle.names);

  LabExperiment newExperiment() => LabExperiment(
    id: lab.newKey(),
    parameter: parameter,
    options: options!,
    distances: [...distances]..sort(),
    puttsPerSet: puttsPerSet,
    order: order,
    createdAt: DateTime.now().millisecondsSinceEpoch,
    sealed: sealed,
    countInProgress: countInProgress,
  );

  void _set(VoidCallback change) {
    change();
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
