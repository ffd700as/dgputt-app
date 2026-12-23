import 'package:dgputt/models/putter.dart';
import 'package:dgputt/services/data/player_distance_curve.dart';
import 'package:dgputt/services/putting_lab/putter_battle.dart';
import 'package:dgputt/services/putting_lab/putting_lab_service.dart';
import 'package:flutter/foundation.dart';

/// Who is in the next putter battle, from where, and for how long.
class PutterBattleSetupProvider extends ChangeNotifier {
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
  PlayerDistanceCurve? _curve;
  bool _distanceChosen = false;
  final Set<String> _selected = {};
  bool _disposed = false;

  bool loading = true;
  bool failed = false;

  /// Putters differ most in hits when the player makes about this share: from
  /// closer nearly everything goes in, from further away nearly nothing.
  static const double _bestRate = 0.65;

  /// From this many putts a hit rate is worth telling the player.
  static const int _enoughPutts = 20;

  /// Where a battle separates putters best. Null while the player's
  /// statistics are being read.
  int? recommendedDistance;

  /// 8 m, until there is a recommendation.
  int distanceIndex = 4;
  int rounds = 20;
  bool countInProgress = true;

  PutterCatalog get catalog => _catalog;

  /// Putters to choose from, without retired ones.
  List<Putter> get putters => [
    for (final Putter p in _putters)
      if (!p.retired) p,
  ];

  List<Putter> get selected => [
    for (final Putter p in putters)
      if (_selected.contains(p.id)) p,
  ];

  bool isSelected(String id) => _selected.contains(id);
  bool get isFull => _selected.length >= PutterBattle.maxPutters;
  bool get canStart => _selected.length >= PutterBattle.minPutters;

  Future<void> load() async {
    loading = true;
    failed = false;
    _notify();
    final Future<void> curve = _loadCurve();
    try {
      final PutterCatalog catalog = await service.fetchCatalog().timeout(
        timeout,
      );
      if (catalog.isEmpty) throw StateError('No putter catalog');
      _putters = await service.fetchPutters(catalog).timeout(timeout);
      _catalog = catalog;
      _selected.addAll(
        putters.take(PutterBattle.maxPutters).map((Putter p) => p.id),
      );
    } catch (e) {
      debugPrint('Putting Lab did not load: $e');
      failed = true;
    }
    loading = false;
    _notify();
    await curve;
  }

  /// Only recommends a distance and what to tap in the first round, so nothing
  /// waits for it and a failure is no problem.
  Future<void> _loadCurve() async {
    try {
      final Object? stats = await _fetchStats().timeout(timeout);
      _curve = PlayerDistanceCurve.from(
        stats: stats is Map ? stats : null,
        date: DateTime.now(),
      );
    } catch (e) {
      debugPrint('No earlier putts for the battle: $e');
    }
    final int best = _recommend();
    recommendedDistance = best;
    if (!_distanceChosen) distanceIndex = best;
    _notify();
  }

  int _recommend() {
    double off(int index) =>
        ((_curve?.steadyRateAt(index) ??
                    PlayerDistanceCurve.population[index]) -
                _bestRate)
            .abs();
    int best = 0;
    for (int i = 1; i < PlayerDistanceCurve.rungs; i++) {
      if (off(i) < off(best)) best = i;
    }
    return best;
  }

  /// Whether the player has any putts to base the recommendation on.
  bool get knowsPlayer => _curve?.hasHistory ?? false;

  /// The player's own hit rate from a distance, null with too few putts.
  double? usualRate(int index) {
    final PlayerDistanceCurve? curve = _curve;
    if (curve == null || curve.puttsAt(index) < _enoughPutts) return null;
    return curve.ownRateAt(index);
  }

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
  Future<String> addPutter(String moldId, String plasticId) async {
    final String id = await service
        .own(_putters, moldId: moldId, plasticId: plasticId)
        .timeout(timeout);
    await reloadPutters();
    if (!isFull) _selected.add(id);
    _notify();
    return id;
  }

  /// After changes made elsewhere. New putters join the battle.
  Future<void> reloadPutters() async {
    final Set<String> known = {for (final Putter p in putters) p.id};
    _putters = await service.fetchPutters(_catalog).timeout(timeout);
    final Set<String> now = {for (final Putter p in putters) p.id};
    _selected.retainAll(now);
    for (final String id in now.difference(known)) {
      if (!isFull) _selected.add(id);
    }
    _notify();
  }

  PutterBattle newBattle() => PutterBattle(
    putterIds: [for (final Putter p in selected) p.id],
    distanceIndex: distanceIndex,
    plannedRounds: rounds,
    expectedRate:
        _curve?.rateAt(distanceIndex) ??
        PlayerDistanceCurve.population[distanceIndex],
    usualRate: usualRate(distanceIndex),
    countInProgress: countInProgress,
  );

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
