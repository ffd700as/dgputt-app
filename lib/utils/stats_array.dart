/// Reading the per-distance arrays stored in the `_totalStats` tree.
///
/// Realtime Database hands a stored array back as a `List`, but as a `Map`
/// keyed by index whenever leading entries are missing: a player who has only
/// ever putted from 8m has nothing at indices 0–6, and their `puttsPerDst`
/// arrives as `{"7": 42}` rather than a list with seven nulls in front. Both
/// shapes mean the same thing, and every read of a stored array has to accept
/// either - a `List`-typed read of the sparse shape throws, and a length-based
/// one silently sees nothing.
///
/// These are the one place that knowledge lives, so a caller only has to say
/// which shape it wants back.
library;

/// Rungs on the fixed distance ladder - the width of a full per-distance array.
const int distanceSlots = 12;

/// The value at [index] of a stored array in either shape, or null when the
/// array has nothing there.
int? statsIntAt(dynamic array, int index) {
  if (index < 0) return null;
  if (array is List) {
    return index < array.length ? _int(array[index]) : null;
  }
  if (array is Map) return _int(array['$index'] ?? array[index]);
  return null;
}

/// A stored array as a dense `List<int>`, or an empty list when there is no
/// array there at all.
///
/// Length follows the data rather than the ladder: a `List` keeps its own
/// length and a `Map` is filled out to its highest index, so "nothing stored"
/// stays distinguishable from "stored, and all zero". Callers that need every
/// rung present should use [statsIntList].
List<int> statsArray(dynamic value) {
  if (value is List) return [for (final item in value) _int(item) ?? 0];
  if (value is Map) {
    var highest = -1;
    for (final key in value.keys) {
      final index = key is int ? key : int.tryParse('$key');
      if (index != null && index > highest) highest = index;
    }
    if (highest < 0) return const <int>[];
    return [for (var i = 0; i <= highest; i++) statsIntAt(value, i) ?? 0];
  }
  return const <int>[];
}

/// A stored array as exactly [length] slots, padding what is missing with zero
/// - the shape a model that walks the whole ladder wants.
List<int> statsIntList(dynamic value, {int length = distanceSlots}) => [
  for (var i = 0; i < length; i++) statsIntAt(value, i) ?? 0,
];

int? _int(dynamic value) => value is num ? value.toInt() : null;
