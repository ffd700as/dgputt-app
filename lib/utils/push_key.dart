/// The alphabet of Realtime Database push keys, in sort order.
const String _alphabet =
    '-0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZ_abcdefghijklmnopqrstuvwxyz';

/// The time part of a push key made at [time]: its first 8 characters.
///
/// Sorts before every key made at or after [time], so it can start a query by
/// key.
String pushKeyAt(DateTime time) {
  var rest = time.millisecondsSinceEpoch;
  var key = '';
  for (var i = 0; i < 8; i++) {
    key = _alphabet[rest % 64] + key;
    rest ~/= 64;
  }
  return key;
}
