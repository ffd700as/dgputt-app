/// The record, kept on a player's own rating node, of which field-event
/// results are already counted in their rating.
///
/// The rating and this ledger live under the same `_competeMatches/ratings/
/// {uid}` node, so one transaction settles both. That is the whole point: the
/// claim node's `applied` flag is a separate write, and a run that dies
/// between the two used to leave the player looking unrated and get the same
/// delta a second time on the next finish.
///
/// Pure map shaping, so the protocol is testable without a database.
class FieldRatingLedger {
  const FieldRatingLedger._();

  /// Child of `ratings/{uid}` holding the ledger.
  static const String nodeKey = 'fieldEvents';

  /// Entries kept per player, oldest dropped first.
  ///
  /// Bounded so a career of events cannot grow the node every match reads.
  /// A player would have to rate this many further rounds before an
  /// interrupted run could be resumed, by which point nothing resumes it.
  static const int maxEntries = 60;

  static const String _tokenKey = 'h';
  static const String _atKey = 't';

  /// The ledger held by a raw `ratings/{uid}` node.
  static Map<String, Object?> read(Map<dynamic, dynamic> raw) {
    final Object? value = raw[nodeKey];
    if (value is! Map) return <String, Object?>{};
    return <String, Object?>{
      for (final MapEntry<dynamic, dynamic> e in value.entries)
        e.key.toString(): e.value,
    };
  }

  /// True when [ratingId] is already recorded for exactly [token].
  ///
  /// A different token means a different result for the same round: that is a
  /// correction to unwind, not an application to skip.
  static bool holds(
    Map<dynamic, dynamic> raw, {
    required String ratingId,
    required String token,
  }) {
    final Object? entry = read(raw)[ratingId];
    if (entry is! Map) return false;
    return entry[_tokenKey]?.toString() == token;
  }

  /// True when [ratingId] is recorded at all, whatever the token.
  ///
  /// Tells a round rated before this ledger existed, which has no entry, from
  /// one whose entry was taken back.
  static bool hasEntry(Map<dynamic, dynamic> raw, {required String ratingId}) =>
      read(raw).containsKey(ratingId);

  /// The ledger with [ratingId] recorded for [token], pruned to [maxEntries].
  static Map<String, Object?> withApplied(
    Map<dynamic, dynamic> raw, {
    required String ratingId,
    required String token,
    required int nowMs,
  }) {
    final Map<String, Object?> next = read(raw);
    next[ratingId] = <String, Object?>{_tokenKey: token, _atKey: nowMs};
    return _pruned(next);
  }

  /// The ledger with [ratingId] marked taken back.
  ///
  /// A tombstone rather than a removal: an entry that simply vanished would be
  /// indistinguishable from a round rated before this ledger existed, and
  /// those are unwound on the claim's word alone. The tombstone holds no
  /// token, so the corrected result applies over it as normal.
  static Map<String, Object?> withReversed(
    Map<dynamic, dynamic> raw, {
    required String ratingId,
    required int nowMs,
  }) {
    final Map<String, Object?> next = read(raw);
    next[ratingId] = <String, Object?>{_tokenKey: '', _atKey: nowMs};
    return _pruned(next);
  }

  static Map<String, Object?> _pruned(Map<String, Object?> entries) {
    if (entries.length <= maxEntries) return entries;
    final List<String> oldestFirst = entries.keys.toList()
      ..sort((String a, String b) {
        final int byAge = _atOf(entries[a]).compareTo(_atOf(entries[b]));
        return byAge != 0 ? byAge : a.compareTo(b);
      });
    for (final String key in oldestFirst.take(entries.length - maxEntries)) {
      entries.remove(key);
    }
    return entries;
  }

  static int _atOf(Object? entry) {
    if (entry is! Map) return 0;
    return (entry[_atKey] as num?)?.toInt() ?? 0;
  }
}
