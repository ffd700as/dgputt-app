import 'dart:convert';

import 'package:dgputt/models/format_config.dart';

/// The station a player most likely wants after [stations], for their own
/// games.
///
/// The second station is a copy of the first. After that every setting
/// follows its own pattern in the stations so far (see [_nextNumber]), so
/// the distance can go up while the putts stay the same. Without a clear
/// pattern a setting is copied from the last station.
StationDef nextStation(List<StationDef> stations) {
  if (stations.isEmpty) return StationDef.blank;
  final last = stations.last;
  if (stations.length == 1) return last;

  // Points, bonuses, tags and the rest repeat or stay as they are.
  final rest = stations[_nextIndex([for (final s in stations) _restOf(s)])];
  return _withNextDistance(stations, rest).copyWith(
    putts: _nextNumber(
      [for (final s in stations) s.putts],
      min: 1,
      max: StationDef.maxPutts,
    ),
    weight: _nextNumber([for (final s in stations) s.weight], min: 0, max: 99),
  );
}

enum _DistanceKind { fixed, random, chosen }

_DistanceKind _kindOf(StationDef s) => s.choosesDistance
    ? _DistanceKind.chosen
    : s.isRandom
    ? _DistanceKind.random
    : _DistanceKind.fixed;

/// [to] with the next distance. Its kind follows a pattern of its own, and
/// the numbers continue from the stations of that kind.
StationDef _withNextDistance(List<StationDef> stations, StationDef to) {
  final kinds = [for (final s in stations) _kindOf(s)];
  final kind = kinds[_nextIndex(kinds)];
  final same = [
    for (final s in stations)
      if (_kindOf(s) == kind) s,
  ];
  int next(int Function(StationDef s) of) => _nextNumber(
    [for (final s in same) of(s)],
    min: 0,
    max: FormatConfig.standardDistanceCount - 1,
  );
  final from = same.last;
  if (kind == _DistanceKind.chosen || (from.distanceIndex ?? -1) < 0) {
    return _withDistance(to, from, from.distanceIndex, from.maxDistanceIndex);
  }
  final index = next((s) => s.distanceIndex ?? -1);
  if (kind == _DistanceKind.fixed) return _withDistance(to, from, index, null);
  final max = next((s) => s.maxDistanceIndex!);
  return max < index
      ? _withDistance(to, from, from.distanceIndex, from.maxDistanceIndex)
      : _withDistance(to, from, index, max);
}

StationDef _withDistance(
  StationDef to,
  StationDef from,
  int? index,
  int? max,
) => to.copyWith(
  distanceIndex: index,
  maxDistanceIndex: max,
  choosesDistance: from.choosesDistance,
  customDistance: from.customDistance,
);

/// Everything the other patterns don't look at, to compare stations by.
String _restOf(StationDef s) => jsonEncode(
  s.toJson()..removeWhere(
    (key, _) => const {
      'key',
      'putts',
      'weight',
      'distanceIndex',
      'maxDistanceIndex',
      'choosesDistance',
      'customDistance',
    }.contains(key),
  ),
);

/// The number after [values]:
///  * an even step: 5, 6, 7 → 8
///  * a repeat: 5, 8, 5 → 8
///  * repeating steps: 5, 5, 6, 6 → 7
///  * out and back: 5, 6, 7, 6 → 5
///  * the last three in an even step: 9, 5, 6, 7 → 8
///
/// Otherwise, and past [min] or [max], the last one again.
int _nextNumber(List<int> values, {required int min, required int max}) {
  final last = values.last;
  final next = _continued(values);
  return next < min || next > max ? last : next;
}

int _continued(List<int> values) {
  final n = values.length;
  if (n == 1) return values.last;
  final steps = [for (int i = 1; i < n; i++) values[i] - values[i - 1]];
  if (steps.every((s) => s == steps.first)) return values.last + steps.first;
  final repeat = _repeatIndex(values);
  if (repeat != null) return values[repeat];
  final step = _repeatIndex(steps);
  if (step != null) return values.last + steps[step];
  final back = _wayBackIndex(values);
  if (back != null) return values[back];
  final m = steps.length;
  return steps[m - 1] == steps[m - 2] ? values.last + steps.last : values.last;
}

/// Index of the value that comes next in [values], or of the last one.
int _nextIndex(List<Object> values) =>
    _repeatIndex(values) ?? _wayBackIndex(values) ?? values.length - 1;

/// Next in a sequence that has started over, by the shortest repeat.
int? _repeatIndex(List<Object> values) {
  final n = values.length;
  for (int length = 1; length < n; length++) {
    bool repeats = true;
    for (int i = length; i < n && repeats; i++) {
      repeats = values[i] == values[i - length];
    }
    if (repeats) return n - length;
  }
  return null;
}

/// Next in a sequence that has turned and is on its way back.
int? _wayBackIndex(List<Object> values) {
  final n = values.length;
  for (int turn = n - 2; turn > 0; turn--) {
    final back = n - 1 - turn;
    if (turn - back - 1 < 0) return null;
    bool mirrored = true;
    for (int i = 1; i <= back && mirrored; i++) {
      mirrored = values[turn + i] == values[turn - i];
    }
    if (mirrored) return turn - back - 1;
  }
  return null;
}
