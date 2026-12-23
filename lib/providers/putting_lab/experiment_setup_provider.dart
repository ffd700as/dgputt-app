import 'dart:math' as math;

import 'package:dgputt/models/battle_entry.dart';
import 'package:dgputt/models/experiment.dart';
import 'package:dgputt/models/putter.dart';
import 'package:dgputt/providers/putting_lab/putter_picker.dart';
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

/// An option with a name, while it is being set up. Not a value: two with the
/// same name are still two.
class NamedOption {
  NamedOption(this.name);

  String name;
}

/// The next experiment: what is tested, how, from where and for how long.
class ExperimentSetupProvider extends ChangeNotifier implements PutterPicker {
  ExperimentSetupProvider({
    required this.lab,
    this.parameter = LabParameter.putter,
    this.mode = LabMode.comparison,
    List<String> putterIds = const [],
    List<String> names = const [],
    int? distanceIndex,
  }) : _putterIds = [...putterIds],
       _distances = [distanceIndex ?? 4],
       _distanceChosen = distanceIndex != null {
    if (names.isNotEmpty) {
      _named[parameter] = [for (final String n in names) NamedOption(n)];
    }
  }

  /// Knows the player's putters and tags.
  final PuttingLabProvider lab;

  static const int minRounds = 5;
  static const int maxRounds = 50;
  static const int roundStep = 5;

  LabParameter parameter;
  LabMode mode;

  /// In the order they were picked.
  final List<String> _putterIds;

  /// By type, so that going to another and back changes nothing.
  final Map<LabParameter, List<NamedOption>> _named = {};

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

  /// Without those retired since they were picked.
  List<Putter> get selectedPutters => [
    for (final String id in _putterIds)
      if (lab.putter(id) case final Putter p when !p.retired) p,
  ];

  /// The options of a type other than putters.
  List<NamedOption> get named => _named.putIfAbsent(
    parameter,
    () => [
      for (final String name
          in parameter.isTyped
              ? parameter.suggestions
              : parameter.choices.take(LabExperiment.minOptions))
        NamedOption(name),
    ],
  );

  int get optionCount => isPutters ? selectedPutters.length : named.length;

  /// What [option] can be: everything another option is not.
  List<String> choicesFor(NamedOption option) {
    final Set<String> taken = {
      for (final NamedOption o in named)
        if (o != option) o.name,
    };
    return [
      for (final String c in lab.choicesFor(parameter))
        if (!taken.contains(c)) c,
    ];
  }

  Iterable<String> get _freeChoices => lab
      .choicesFor(parameter)
      .where((String c) => !named.any((NamedOption o) => o.name == c));

  bool get canAddNamed =>
      named.length < LabExperiment.maxOptions &&
      (parameter.isTyped || _freeChoices.isNotEmpty);

  void addNamed() => _set(
    () => named.add(NamedOption(parameter.isTyped ? '' : _freeChoices.first)),
  );

  void rename(NamedOption option, String name) =>
      _set(() => option.name = name);

  bool get canRemoveNamed => named.length > LabExperiment.minOptions;

  void removeNamed(NamedOption option) => _set(() => named.remove(option));

  /// What is tested. Null until there are enough, all different.
  List<LabOption>? get options {
    final List<LabOption> all;
    if (isPutters) {
      final List<Putter> putters = selectedPutters;
      // The mold is enough, unless there are more of it.
      bool same(Putter p) =>
          putters.where((Putter o) => o.shortName == p.shortName).length > 1;
      all = [
        for (final Putter p in putters)
          LabOption(same(p) ? p.fullName : p.shortName, putterId: p.id),
      ];
    } else {
      all = [for (final NamedOption o in named) LabOption(o.name.trim())];
      final Set<String> different = {
        for (final LabOption o in all) o.name.toLowerCase(),
      };
      if (different.length < all.length || different.contains('')) return null;
    }
    return all.length < LabExperiment.minOptions ? null : all;
  }

  // Picking putters.

  @override
  PutterCatalog get catalog => lab.catalog;

  @override
  List<Putter> get putters => lab.putters;

  @override
  int get pickedCount => selectedPutters.length;

  @override
  bool isSelected(String id) => _putterIds.contains(id);

  @override
  bool get isFull => pickedCount >= LabExperiment.maxOptions;

  @override
  String? get note => isFull
      ? '${LabExperiment.maxOptions} putters is the most in one experiment.'
      : null;

  @override
  void toggle(String id) => _set(() {
    if (!_putterIds.remove(id) && !isFull) _putterIds.add(id);
  });

  /// Adds a putter and picks it. A player has one of each, so one they already
  /// have is only picked, or brought back when retired.
  @override
  Future<String> addPutter(String moldId, String plasticId) async {
    final String id = await lab.addPutter(moldId, plasticId);
    _set(() {
      if (!isFull && !_putterIds.contains(id)) _putterIds.add(id);
    });
    return id;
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
