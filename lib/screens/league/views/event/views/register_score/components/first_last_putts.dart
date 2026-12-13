/// Which of a station's first and last putts were made, as marked with the
/// "Made first" / "Made last" toggles in the score buttons.
class FirstLastPutts {
  const FirstLastPutts({required this.first, required this.last});

  final bool first;
  final bool last;

  /// Least number of the asked first/last putts that must have been made
  /// for [hits] of [putts] to add up. Only matters when both are asked:
  /// with 4 of 5 made only one putt was missed, so the first and the last
  /// can't both be misses.
  static int minTicked({
    required bool askFirst,
    required bool askLast,
    required int hits,
    required int putts,
  }) {
    final int asked = (askFirst ? 1 : 0) + (askLast ? 1 : 0);
    final int need = asked - (putts - hits);
    return need < 0 ? 0 : need;
  }

  int _ticked({required bool askFirst, required bool askLast}) =>
      (askFirst && first ? 1 : 0) + (askLast && last ? 1 : 0);

  /// Why these toggles can't go with [hits] of [putts] made, or null when
  /// they can. Every putt made always fits (all bonuses apply).
  String? problem({
    required bool askFirst,
    required bool askLast,
    required int hits,
    required int putts,
  }) {
    if (hits >= putts) return null;
    final int ticked = _ticked(askFirst: askFirst, askLast: askLast);
    if (hits == 0 && ticked > 0) {
      return '0 made, but a bonus putt is marked as made. '
          'Untick it or enter the hits.';
    }
    if (ticked > hits) {
      return '$hits made can\'t be both the first and the last putt.';
    }
    final int need = minTicked(
      askFirst: askFirst,
      askLast: askLast,
      hits: hits,
      putts: putts,
    );
    if (ticked < need) {
      final int misses = putts - hits;
      return 'With $hits of $putts made, only $misses '
          '${misses == 1 ? 'putt was' : 'putts were'} missed, so the first '
          'or the last putt was made. Mark it before entering the hits.';
    }
    return null;
  }

  /// True when [problem] finds nothing wrong.
  bool fits({
    required bool askFirst,
    required bool askLast,
    required int hits,
    required int putts,
  }) =>
      problem(askFirst: askFirst, askLast: askLast, hits: hits, putts: putts) ==
      null;

  /// Made-putt mask for scoring (bit 0 = first putt). Only the first and
  /// last putts affect bonuses; the other makes fill the putts in between so
  /// the mask still holds [hits] made putts.
  int toMask({required int hits, required int putts}) {
    if (putts <= 0 || hits <= 0) return 0;
    if (hits >= putts) return (1 << putts) - 1;
    int mask = 0;
    if (first) mask |= 1;
    if (last) mask |= 1 << (putts - 1);
    int remaining = hits - (first ? 1 : 0) - (last ? 1 : 0);
    for (int i = 1; i < putts - 1 && remaining > 0; i++) {
      mask |= 1 << i;
      remaining--;
    }
    return mask;
  }
}
