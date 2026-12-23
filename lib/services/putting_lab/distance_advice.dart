import 'package:dgputt/services/data/player_distance_curve.dart';
import 'package:flutter/foundation.dart';

/// Which distance shows best what makes a player hit more.
class DistanceAdvice {
  /// Without a [_curve], for most players.
  DistanceAdvice([this._curve]);

  /// Read off the player's `_totalStats` node. Never fails: without it the
  /// advice is the one for most players.
  static Future<DistanceAdvice> read(
    Future<Object?> Function() fetchStats,
    Duration timeout,
  ) async {
    try {
      final Object? stats = await fetchStats().timeout(timeout);
      return DistanceAdvice(
        PlayerDistanceCurve.from(
          stats: stats is Map ? stats : null,
          date: DateTime.now(),
        ),
      );
    } catch (e) {
      debugPrint('No earlier putts for Putting Lab: $e');
      return DistanceAdvice();
    }
  }

  final PlayerDistanceCurve? _curve;

  /// A difference shows best when the player makes about this share: from
  /// closer nearly everything goes in, from further away nearly nothing.
  static const double bestRate = 0.65;

  /// From this many putts a hit rate is worth telling the player.
  static const int _enoughPutts = 20;

  late final int best = _best();

  int _best() {
    double off(int index) =>
        ((_curve?.steadyRateAt(index) ??
                    PlayerDistanceCurve.population[index]) -
                bestRate)
            .abs();
    int best = 0;
    for (int i = 1; i < PlayerDistanceCurve.rungs; i++) {
      if (off(i) < off(best)) best = i;
    }
    return best;
  }

  /// Whether the player has any putts to base this on.
  bool get knowsPlayer => _curve?.hasHistory ?? false;

  /// The player's own hit rate from a distance, null with too few putts.
  double? usualRate(int index) {
    final PlayerDistanceCurve? curve = _curve;
    if (curve == null || curve.puttsAt(index) < _enoughPutts) return null;
    return curve.ownRateAt(index);
  }

  double expectedRate(int index) =>
      _curve?.rateAt(index) ?? PlayerDistanceCurve.population[index];
}
