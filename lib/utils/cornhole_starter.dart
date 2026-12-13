import 'dart:math';

final Random _starterRng = Random();

/// Coin flip for who throws first in a cornhole match.
///
/// Returns the uid of one of the two sides, or null when either side is
/// missing or a BYE (nothing to throw).
String? flipCornholeStarter(String? uid1, String? uid2, [Random? rng]) {
  final String a = uid1 ?? '';
  final String b = uid2 ?? '';
  if (a.isEmpty || b.isEmpty || a == 'BYE' || b == 'BYE') return null;
  return (rng ?? _starterRng).nextBool() ? a : b;
}
