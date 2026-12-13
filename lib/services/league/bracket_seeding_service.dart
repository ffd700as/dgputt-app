// lib/services/league/bracket_seeding_service.dart

import 'dart:math';

import 'package:dgputt/models/league_event_enums.dart';

/// One entrant going into a seeded draw: a player, or a team in doubles.
class BracketEntrant {
  const BracketEntrant({required this.uid, this.seedingNumber, this.rating});

  final String uid;

  /// Where this entrant finished in the event they were copied from,
  /// 1 = winner. Only read when the draw is seeded by placement.
  final int? seedingNumber;

  /// Current putting rating, higher is stronger. Null where never rated.
  final int? rating;
}

/// A seeded draw: who plays whom in round one, and what seed everyone got.
class SeededBracket {
  const SeededBracket({
    required this.slots,
    required this.seedByUid,
    required this.size,
  });

  /// Round-one slots in bracket order, two per match, `null` for a bye.
  ///
  /// Length is always [size], so `slots[2 * i]` plays `slots[2 * i + 1]` in
  /// match `i`.
  final List<String?> slots;

  /// The seed each entrant was given, 1 = strongest.
  final Map<String, int> seedByUid;

  /// The field rounded up to a power of two.
  final int size;

  int get entrantCount => seedByUid.length;

  int get byeCount => size - entrantCount;

  /// Round-one pairs as [a, b], either side `null` for a bye.
  List<List<String?>> get pairs => <List<String?>>[
    for (int i = 0; i < slots.length; i += 2) <String?>[slots[i], slots[i + 1]],
  ];
}

/// Seeds a single-elimination draw so the strongest entrants meet as late as
/// the bracket allows.
///
/// Placement is the standard recursive method rather than a table per field
/// size: start from `[1]` and, for each doubling, follow every seed already
/// placed with its complement in the new round. That puts seeds 1 and 2 in
/// opposite halves, the top four in separate quarters, and so on for any size.
///
/// Byes are not assigned separately. Seed `k` meets seed `size + 1 - k`, so
/// when that number is past the end of the field the slot is simply empty, and
/// the byes land on the top seeds by construction. A field of 11 rounds up to
/// 16, which is 5 byes, going to seeds 1 through 5.
class BracketSeedingService {
  const BracketSeedingService();

  /// Seeds [entrants] by [mode] and lays out round one.
  ///
  /// Only one source ranks the field, the one the admin picked. Entrants that
  /// source knows nothing about go last, shuffled among themselves rather than
  /// left in roster order.
  ///
  /// [BracketDrawMode.random] is not a seeding at all and belongs to the
  /// caller; passing it here throws.
  SeededBracket seed({
    required List<BracketEntrant> entrants,
    required BracketDrawMode mode,
    Random? rng,
  }) {
    if (mode == BracketDrawMode.random) {
      throw ArgumentError('A random draw is not seeded.');
    }
    final Random random = rng ?? Random();

    final List<BracketEntrant> known = <BracketEntrant>[];
    final List<BracketEntrant> unknown = <BracketEntrant>[];
    for (final BracketEntrant e in entrants) {
      if (e.uid.trim().isEmpty) continue;
      final bool hasSource = mode == BracketDrawMode.placement
          ? (e.seedingNumber ?? 0) > 0
          : e.rating != null;
      (hasSource ? known : unknown).add(e);
    }

    known.sort((a, b) {
      final int by = mode == BracketDrawMode.placement
          // A placement is a rank, so 1 is the strongest.
          ? a.seedingNumber!.compareTo(b.seedingNumber!)
          // A rating is a score, so the biggest is the strongest.
          : b.rating!.compareTo(a.rating!);
      return by != 0 ? by : a.uid.compareTo(b.uid);
    });
    unknown.shuffle(random);

    final List<BracketEntrant> ordered = <BracketEntrant>[...known, ...unknown];
    final Map<String, int> seedByUid = <String, int>{
      for (int i = 0; i < ordered.length; i++) ordered[i].uid: i + 1,
    };

    final int size = nextPowerOfTwo(ordered.length);
    final List<int> order = placementOrder(size);
    final List<String?> slots = <String?>[
      for (final int seed in order)
        seed <= ordered.length ? ordered[seed - 1].uid : null,
    ];

    return SeededBracket(slots: slots, seedByUid: seedByUid, size: size);
  }

  /// Seed numbers in bracket order for a draw of [size], which must be a power
  /// of two. For 8 this is `1, 8, 4, 5, 2, 7, 3, 6`.
  static List<int> placementOrder(int size) {
    if (size <= 1) return <int>[1];
    List<int> order = <int>[1];
    while (order.length < size) {
      final int complement = order.length * 2 + 1;
      final List<int> next = <int>[];
      for (final int seed in order) {
        next.add(seed);
        next.add(complement - seed);
      }
      order = next;
    }
    return order;
  }

  static int nextPowerOfTwo(int n) {
    if (n <= 1) return 1;
    int p = 1;
    while (p < n) {
      p <<= 1;
    }
    return p;
  }
}
