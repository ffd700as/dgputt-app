/// Decides when the database connection is renewed after the app was away.
///
/// A phone can cut the network while the app is in the background without
/// the database client noticing, which leaves old data on screen until the
/// dead connection times out. Renewing it makes every listener catch up.
class DatabaseReconnectPolicy {
  DatabaseReconnectPolicy({DateTime Function()? now})
    : _now = now ?? DateTime.now;

  /// Shorter trips away rarely lose the connection.
  static const Duration minimumAway = Duration(seconds: 30);

  final DateTime Function() _now;
  DateTime? _leftAt;

  void appLeft() => _leftAt ??= _now();

  /// True when the connection should be renewed. Never while [saving]: that
  /// would interrupt the save.
  bool appReturned({required bool saving}) {
    final DateTime? leftAt = _leftAt;
    _leftAt = null;
    if (leftAt == null || saving) return false;
    return _now().difference(leftAt) >= minimumAway;
  }
}
