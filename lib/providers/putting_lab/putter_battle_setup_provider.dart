import 'package:dgputt/models/putter.dart';
import 'package:dgputt/providers/putting_lab/putter_picker.dart';
import 'package:dgputt/services/putting_lab/distance_advice.dart';
import 'package:dgputt/services/putting_lab/putter_battle.dart';
import 'package:dgputt/services/putting_lab/putting_lab_service.dart';
import 'package:flutter/foundation.dart';

/// Who is in the next putter battle, from where, and for how long.
class PutterBattleSetupProvider extends ChangeNotifier implements PutterPicker {
  PutterBattleSetupProvider({
    required this.service,
    required this._fetchStats,
    this.timeout = const Duration(seconds: 10),
  });

  final PuttingLabService service;

  /// The player's `_totalStats` node.
  final Future<Object?> Function() _fetchStats;

  /// Without a connection the database never answers.
  final Duration timeout;

  static const int minRounds = 5;
  static const int maxRounds = 50;
  static const int roundStep = 5;

  PutterCatalog _catalog = const PutterCatalog(molds: {}, plastics: {});
  List<Putter> _putters = const [];
  bool _distanceChosen = false;
  final Set<String> _selected = {};
  bool _disposed = false;

  bool loading = true;
  bool failed = false;

  /// Where a battle separates putters best. Null while the player's
  /// statistics are being read.
  DistanceAdvice? advice;

  /// 8 m, until there is a recommendation.
  int distanceIndex = 4;
  int rounds = 20;
  bool countInProgress = true;

  @override
  PutterCatalog get catalog => _catalog;

  @override
  List<Putter> get putters => [
    for (final Putter p in _putters)
      if (!p.retired) p,
  ];

  List<Putter> get selected => [
    for (final Putter p in putters)
      if (_selected.contains(p.id)) p,
  ];

  @override
  int get pickedCount => selected.length;
  @override
  bool isSelected(String id) => _selected.contains(id);
  @override
  bool get isFull => _selected.length >= PutterBattle.maxPutters;
  @override
  String? get note => isFull
      ? '${PutterBattle.maxPutters} putters is the most in one battle.'
      : null;

  bool get canStart => _selected.length >= PutterBattle.minPutters;

  Future<void> load() async {
    loading = true;
    failed = false;
    _notify();
    final Future<void> advice = _loadAdvice();
    try {
      final PutterCatalog catalog = await service.fetchCatalog().timeout(
        timeout,
      );
      if (catalog.isEmpty) throw StateError('No putter catalog');
      _putters = await service.fetchPutters(catalog).timeout(timeout);
      _catalog = catalog;
    } catch (e) {
      debugPrint('Putting Lab did not load: $e');
      failed = true;
    }
    loading = false;
    _notify();
    await advice;
  }

  /// Only recommends a distance and what to tap in the first round, so nothing
  /// waits for it.
  Future<void> _loadAdvice() async {
    final DistanceAdvice read = await DistanceAdvice.read(_fetchStats, timeout);
    advice = read;
    if (!_distanceChosen) distanceIndex = read.best;
    _notify();
  }

  @override
  void toggle(String id) {
    if (!_selected.remove(id) && !isFull) _selected.add(id);
    _notify();
  }

  void setDistance(int index) {
    _distanceChosen = true;
    distanceIndex = index;
    _notify();
  }

  void changeRounds(int steps) {
    rounds = (rounds + steps * roundStep).clamp(minRounds, maxRounds);
    _notify();
  }

  void setCountInProgress(bool count) {
    countInProgress = count;
    _notify();
  }

  /// Adds a putter and puts it in the battle. A player has one of each, so
  /// one they already have is only selected, or brought back when retired.
  @override
  Future<String> addPutter(String moldId, String plasticId) async {
    final String id = await service
        .own(_putters, moldId: moldId, plasticId: plasticId)
        .timeout(timeout);
    await reloadPutters();
    if (!isFull) _selected.add(id);
    _notify();
    return id;
  }

  /// After changes made elsewhere. A retired putter leaves the battle.
  Future<void> reloadPutters() async {
    _putters = await service.fetchPutters(_catalog).timeout(timeout);
    _selected.retainAll({for (final Putter p in putters) p.id});
    _notify();
  }

  PutterBattle newBattle() {
    final DistanceAdvice advice = this.advice ?? DistanceAdvice();
    return PutterBattle(
      putterIds: [for (final Putter p in selected) p.id],
      distanceIndex: distanceIndex,
      plannedRounds: rounds,
      expectedRate: advice.expectedRate(distanceIndex),
      usualRate: advice.usualRate(distanceIndex),
      countInProgress: countInProgress,
    );
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
