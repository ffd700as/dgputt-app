import 'dart:math' as math;

import 'package:dgputt/utils/stats_array.dart';
import 'package:dgputt/utils/stats_keys.dart';

/// What a player makes from each rung of the 0–11 distance ladder.
///
/// Built for the games whose own per-distance record cannot be trusted.
/// Stormputt, twenty, frøysa and the rest take a fixed number of putts from
/// each distance whatever happens, so their stored rates are clean. Survival
/// does not: you stay on a rung until you either make one or run out of
/// lives, so a visit ends on a hit or on death. That biases the rate *down*
/// everywhere - the final make is censored away whenever a round ends - and
/// pins it at exactly zero on the furthest rung reached, which is by
/// definition the one you died on. Reading skill off that would tell every
/// player they cannot putt at all from their own best distance.
///
/// The fix is to stop asking one game. Every game putts from the same twelve
/// physical distances, and `_totalStats` already aggregates hits and putts
/// per distance across all of them, at the root and per month. That pool is
/// larger, and it is dominated by the fixed-count games, so it is clean.
///
/// Three sources in order, per rung:
///   1. the recent window, once there are enough putts;
///   2. all-time, for a rung rarely visited lately;
///   3. the population curve, shifted to the player's own level.
///
/// Only the third can invent a number, and it never invents a *shape* - the
/// curve's slope is measured, and the player only moves it up or down.
///
/// [PlayerDistanceCurve.forGames] narrows the pool to named games instead.
/// That is the right call only where the question is about those games - and
/// only where their own record is clean, which is the condition survival
/// fails and every fixed-count game meets.
class PlayerDistanceCurve {
  const PlayerDistanceCurve._({
    required this._windowHits,
    required this._windowPutts,
    required this._lifetimeHits,
    required this._lifetimePutts,
    required this.skillOffset,
  });

  final List<int> _windowHits;
  final List<int> _windowPutts;
  final List<int> _lifetimeHits;
  final List<int> _lifetimePutts;

  /// How far the player sits above or below the population curve, in logit
  /// units, from every putt they have on record.
  final double skillOffset;

  static const int rungs = 12;

  /// Putts needed at a rung before its own rate is preferred to the one
  /// below it in the cascade.
  static const int minPutts = 5;

  /// Population make rate per rung, 4m to 15m.
  ///
  /// The 5–10m values are the fitted curve from twenty and fifty. The rest
  /// extend it along its own slope on the logit scale - the fitted stretch
  /// falls a steady 0.387 logit per metre, and nothing about a putting green
  /// suggests that changes shape just past where the fit stops.
  static const List<double> population = [
    0.8779, // 4m  extrapolated
    0.8300, // 5m  fitted
    0.7680, // 6m  fitted
    0.7120, // 7m  fitted
    0.6320, // 8m  fitted
    0.5030, // 9m  fitted
    0.4130, // 10m fitted
    0.3232, // 11m extrapolated
    0.2448, // 12m extrapolated
    0.1804, // 13m extrapolated
    0.1300, // 14m extrapolated
    0.0921, // 15m extrapolated
  ];

  static const double _minRate = 0.02;
  static const double _maxRate = 0.98;
  static const double _maxOffset = 4;

  /// Read the curve off a `_totalStats/user/{uid}` snapshot.
  ///
  /// [windowMonths] of history feed the recent source; the all-time node
  /// backs it. No extra reads - both live in the snapshot already loaded
  /// before the round was saved.
  factory PlayerDistanceCurve.from({
    required Map? stats,
    required DateTime date,
    int windowMonths = 6,
  }) {
    final windowHits = List<int>.filled(rungs, 0);
    final windowPutts = List<int>.filled(rungs, 0);
    for (var i = 0; i < windowMonths; i++) {
      final month = DateTime(date.year, date.month - i);
      final node = _node(stats, ['${month.year}', '${month.month}']);
      if (node == null) continue;
      for (var d = 0; d < rungs; d++) {
        windowHits[d] += statsIntAt(node['hitsPerDst'], d) ?? 0;
        windowPutts[d] += statsIntAt(node['puttsPerDst'], d) ?? 0;
      }
    }

    final lifetimeHits = [
      for (var d = 0; d < rungs; d++) statsIntAt(stats?['hitsPerDst'], d) ?? 0,
    ];
    final lifetimePutts = [
      for (var d = 0; d < rungs; d++) statsIntAt(stats?['puttsPerDst'], d) ?? 0,
    ];

    return PlayerDistanceCurve._(
      windowHits: windowHits,
      windowPutts: windowPutts,
      lifetimeHits: lifetimeHits,
      lifetimePutts: lifetimePutts,
      skillOffset: _estimateOffset(
        hits: windowPutts.any((p) => p > 0) ? windowHits : lifetimeHits,
        putts: windowPutts.any((p) => p > 0) ? windowPutts : lifetimePutts,
      ),
    );
  }

  /// Read the curve off named games only, rather than the whole pool.
  ///
  /// [keyPrefixes] are `statsPerGame` key stems - a game's variants are that
  /// stem plus a setup suffix (`cornhole0`, `cornhole1`), matched by the same
  /// [statsKeyIsVariantOf] the level ladder uses, and for the same reason: it
  /// keeps a stem from swallowing a different game that merely starts with it.
  /// Several prefixes can name one game where its key has been renamed over
  /// the years.
  ///
  /// Same three-source cascade as [PlayerDistanceCurve.from], including the
  /// population fallback - but the skill offset behind that fallback is
  /// measured from these games alone, so an inferred rung still describes the
  /// player as this game sees them.
  factory PlayerDistanceCurve.forGames({
    required Map? stats,
    required DateTime date,
    required List<String> keyPrefixes,
    int windowMonths = 6,
  }) {
    final windowHits = List<int>.filled(rungs, 0);
    final windowPutts = List<int>.filled(rungs, 0);
    for (var i = 0; i < windowMonths; i++) {
      final month = DateTime(date.year, date.month - i);
      _sumGames(
        _node(stats, ['${month.year}', '${month.month}', 'statsPerGame']),
        keyPrefixes,
        windowHits,
        windowPutts,
      );
    }

    final lifetimeHits = List<int>.filled(rungs, 0);
    final lifetimePutts = List<int>.filled(rungs, 0);
    _sumGames(
      _node(stats, ['statsPerGame']),
      keyPrefixes,
      lifetimeHits,
      lifetimePutts,
    );

    final hasWindow = windowPutts.any((p) => p > 0);
    return PlayerDistanceCurve._(
      windowHits: windowHits,
      windowPutts: windowPutts,
      lifetimeHits: lifetimeHits,
      lifetimePutts: lifetimePutts,
      skillOffset: _estimateOffset(
        hits: hasWindow ? windowHits : lifetimeHits,
        putts: hasWindow ? windowPutts : lifetimePutts,
      ),
    );
  }

  /// Add every `statsPerGame` entry under [perGame] whose key is one of
  /// [keyPrefixes] or a setup variant of one into [hits]/[putts].
  static void _sumGames(
    Map? perGame,
    List<String> keyPrefixes,
    List<int> hits,
    List<int> putts,
  ) {
    if (perGame == null) return;
    for (final entry in perGame.entries) {
      final key = entry.key;
      if (key is! String) continue;
      if (!statsKeyIsVariantOfAny(key, keyPrefixes)) continue;
      final node = entry.value;
      if (node is! Map) continue;
      for (var d = 0; d < rungs; d++) {
        hits[d] += statsIntAt(node['hitsPerDst'], d) ?? 0;
        putts[d] += statsIntAt(node['puttsPerDst'], d) ?? 0;
      }
    }
  }

  /// Whether any rung has enough behind it to call this a measured curve.
  bool get hasHistory {
    for (var d = 0; d < rungs; d++) {
      if (_measured(d) != null) return true;
    }
    return false;
  }

  /// Whether rung [index] is read off the player's own putts rather than
  /// inferred from the population curve.
  bool isMeasured(int index) => _measured(index) != null;

  /// The player's make rate at rung [index]. Never null: an unvisited rung
  /// falls back to the population curve at the player's own level.
  double rateAt(int index) {
    final measured = _measured(index);
    if (measured != null) return measured;
    if (index < 0 || index >= rungs) return _minRate;
    return _shift(population[index], skillOffset);
  }

  /// How many of the player's own putts there are from rung [index].
  int puttsAt(int index) => _own(index).$2;

  /// The player's own rate over those putts, null without any.
  double? ownRateAt(int index) {
    final (int hits, int putts) = _own(index);
    return putts == 0 ? null : hits / putts;
  }

  /// Like [rateAt], for choosing between rungs. A few putts from a rung say
  /// little, so they only pull the rate the player's level predicts there
  /// towards their own; many putts take over.
  double steadyRateAt(int index) {
    final (int hits, int putts) = _own(index);
    final double predicted = _shift(population[index], skillOffset);
    return (hits + _priorPutts * predicted) / (putts + _priorPutts);
  }

  static const int _priorPutts = 30;

  /// Hits and putts from the recent window, or all-time when that is thin.
  (int, int) _own(int index) => _windowPutts[index] >= _priorPutts
      ? (_windowHits[index], _windowPutts[index])
      : (_lifetimeHits[index], _lifetimePutts[index]);

  double? _measured(int index) {
    if (index < 0 || index >= rungs) return null;
    for (final (hits, putts) in [
      (_windowHits[index], _windowPutts[index]),
      (_lifetimeHits[index], _lifetimePutts[index]),
    ]) {
      // A rung with putts but no makes is what censoring looks like, not a
      // measurement - fall through rather than report a zero rate.
      if (putts >= minPutts && hits > 0) {
        return (hits / putts).clamp(_minRate, _maxRate).toDouble();
      }
    }
    return null;
  }

  /// The single logit shift that reconciles the population curve with every
  /// putt the player has taken, weighted by where they took them.
  static double _estimateOffset({
    required List<int> hits,
    required List<int> putts,
  }) {
    var totalHits = 0;
    var totalPutts = 0;
    for (var d = 0; d < rungs; d++) {
      if (putts[d] <= 0) continue;
      totalPutts += putts[d];
      totalHits += hits[d];
    }
    if (totalPutts <= 0) return 0;

    double predicted(double offset) {
      var made = 0.0;
      for (var d = 0; d < rungs; d++) {
        if (putts[d] <= 0) continue;
        made += putts[d] * _shift(population[d], offset);
      }
      return made;
    }

    var low = -_maxOffset;
    var high = _maxOffset;
    if (totalHits <= predicted(low)) return low;
    if (totalHits >= predicted(high)) return high;
    for (var i = 0; i < 60; i++) {
      final mid = (low + high) / 2;
      if (predicted(mid) < totalHits) {
        low = mid;
      } else {
        high = mid;
      }
    }
    return (low + high) / 2;
  }

  static double _shift(double rate, double offset) {
    final clamped = rate.clamp(_minRate, _maxRate);
    final x = math.log(clamped / (1 - clamped)) + offset;
    return (1 / (1 + math.exp(-x))).clamp(_minRate, _maxRate).toDouble();
  }

  static Map? _node(Map? root, List<String> path) {
    dynamic current = root;
    for (final key in path) {
      if (current is Map && current[key] != null) {
        current = current[key];
      } else {
        return null;
      }
    }
    return current is Map ? current : null;
  }
}
