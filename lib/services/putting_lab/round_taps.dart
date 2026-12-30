/// What the player taps after a round; every other putt was the opposite.
enum BattleTap { misses, hits }

/// A round where everything is thrown before it is scored: how often each
/// putter has been tapped. Never changes, so an earlier one can be kept.
class RoundTaps {
  RoundTaps(
    Iterable<String> ids, {
    required this.puttsEach,
    this.tap = BattleTap.misses,
    this.chosen = false,
  }) : _taps = {for (final String id in ids) id: 0};

  const RoundTaps._(
    this._taps, {
    required this.puttsEach,
    required this.tap,
    required this.chosen,
  });

  /// How many putts what the player usually hits weighs against those of the
  /// test, so one odd round does not turn the scoring around.
  static const int _expectedPutts = 10;

  /// Below this hit rate there are clearly fewer hits to tap, above
  /// [_mostlyHits] clearly fewer misses. In between nothing changes.
  static const double _mostlyMisses = 0.45;
  static const double _mostlyHits = 0.55;

  final Map<String, int> _taps;

  /// With every putter.
  final int puttsEach;
  final BattleTap tap;

  /// Whether [tap] is the player's own choice, which then sticks.
  final bool chosen;

  int tapsOf(String id) => _taps[id]!;
  int hitsOf(String id) =>
      tap == BattleTap.hits ? tapsOf(id) : puttsEach - tapsOf(id);

  int get _total => _taps.values.fold(0, (int a, int b) => a + b);

  /// One more miss or hit with [id]. After the last it starts over, which is
  /// how a tap too many is taken back.
  RoundTaps tapped(String id) => RoundTaps._(
    {..._taps, id: (tapsOf(id) + 1) % (puttsEach + 1)},
    puttsEach: puttsEach,
    tap: tap,
    chosen: chosen,
  );

  /// The player's own choice of what to tap. Starts the round over.
  RoundTaps choose(BattleTap tap) =>
      RoundTaps(_taps.keys, puttsEach: puttsEach, tap: tap, chosen: true);

  /// A new round, tapping whichever leaves the least to tap.
  RoundTaps next({
    required double expectedRate,
    required int hits,
    required int putts,
  }) {
    final double rate =
        (expectedRate * _expectedPutts + hits) / (_expectedPutts + putts);
    return RoundTaps(
      _taps.keys,
      puttsEach: puttsEach,
      chosen: chosen,
      tap: chosen
          ? tap
          : rate < _mostlyMisses
          ? BattleTap.hits
          : rate > _mostlyHits
          ? BattleTap.misses
          : tap,
    );
  }

  /// `Save, 2 missed`.
  String get saveLabel {
    final int total = _total;
    final bool misses = tap == BattleTap.misses;
    if (total == 0) return misses ? 'Save, all in' : 'Save, all missed';
    if (total == puttsEach * _taps.length) {
      return misses ? 'Save, all missed' : 'Save, all in';
    }
    return 'Save, $total ${misses ? 'missed' : 'in'}';
  }

  Map<String, Object?> toJson() => {
    'taps': _taps,
    'tap': tap.name,
    'chosen': chosen,
  };

  /// Throws when [json] is not a round of [ids].
  static RoundTaps fromJson(
    Object? json,
    List<String> ids, {
    required int puttsEach,
  }) {
    final Map<String, Object?> all = json! as Map<String, Object?>;
    final BattleTap tap = BattleTap.values.byName(all['tap']! as String);
    // The first battles had one putt with each, and kept those that missed.
    final List<Object?>? missed = all['missed'] as List<Object?>?;
    return RoundTaps._(
      {
        for (final String id in ids)
          id: missed == null
              ? (all['taps']! as Map)[id]! as int
              : missed.contains(id) == (tap == BattleTap.misses)
              ? 1
              : 0,
      },
      puttsEach: puttsEach,
      tap: tap,
      chosen: all['chosen']! as bool,
    );
  }
}
