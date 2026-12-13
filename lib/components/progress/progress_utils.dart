// General-purpose utilities for progress and stats features in dgputt.

// Abbreviated month letters, 1-based (index 1 = January).
const List<String> monthLetters = [
  '', // 0, unused for 1-based indexing
  'j', 'f', 'm', 'a', 'm', 'j', 'j', 'a', 's', 'o', 'n', 'd',
];

// Returns the one-letter month label for a DateTime.
String monthLetter(DateTime dt) => monthLetters[dt.month];

/// Parses dynamic input to int, or returns null if not valid.
int? parseInt(dynamic v) {
  if (v is int) return v;
  if (v is String) return int.tryParse(v);
  return null;
}

/// Parses dynamic input to num (int/double), or returns null if not valid.
num? toDoubleSafe(dynamic v) {
  if (v == null) return null;
  if (v is num) return v;
  if (v is String) return num.tryParse(v);
  return null;
}

/// Parses dynamic input to num, or returns 0 if not valid.
/// Useful for aggregations where 0 is a sensible default.
num toNum(dynamic v) {
  if (v == null) return 0;
  if (v is num) return v;
  if (v is String) return num.tryParse(v) ?? 0;
  return 0;
}
