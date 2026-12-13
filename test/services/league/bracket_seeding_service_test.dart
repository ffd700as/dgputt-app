import 'dart:math';

import 'package:dgputt/models/league_event_enums.dart';
import 'package:dgputt/services/league/bracket_seeding_service.dart';
import 'package:flutter_test/flutter_test.dart';

const BracketSeedingService service = BracketSeedingService();

/// A field of [n] players, `p1` strongest down to `pn`, rated so the order is
/// unambiguous.
List<BracketEntrant> ratedField(int n) {
  return <BracketEntrant>[
    for (int i = 1; i <= n; i++)
      BracketEntrant(uid: 'p$i', rating: 1000 - i * 10),
  ];
}

/// Round-one pairs as seed numbers, with 0 for a bye.
List<List<int>> seedPairs(SeededBracket b) {
  return <List<int>>[
    for (final List<String?> pair in b.pairs)
      <int>[
        for (final String? uid in pair) uid == null ? 0 : b.seedByUid[uid]!,
      ],
  ];
}

/// The seeds in the first half of the draw.
Set<int> topHalf(SeededBracket b) {
  return <int>{
    for (final String? uid in b.slots.take(b.size ~/ 2))
      if (uid != null) b.seedByUid[uid]!,
  };
}

void main() {
  group('the placement order itself', () {
    test('8 is the textbook order', () {
      expect(BracketSeedingService.placementOrder(8), <int>[
        1,
        8,
        4,
        5,
        2,
        7,
        3,
        6,
      ]);
    });

    test('it doubles cleanly, and every seed appears once', () {
      for (final int size in <int>[1, 2, 4, 8, 16, 32, 64]) {
        final List<int> order = BracketSeedingService.placementOrder(size);
        expect(order.length, size, reason: 'size $size');
        expect(order.toSet().length, size, reason: 'size $size');
        expect(order.first, 1, reason: 'size $size');
      }
    });

    test('paired seeds always add up to size + 1', () {
      final List<int> order = BracketSeedingService.placementOrder(16);
      for (int i = 0; i < order.length; i += 2) {
        expect(order[i] + order[i + 1], 17);
      }
    });
  });

  group('how a full field is drawn', () {
    test('eight players meet 1v8, 4v5, 2v7, 3v6', () {
      final SeededBracket b = service.seed(
        mode: BracketDrawMode.rating,
        entrants: ratedField(8),
      );

      expect(seedPairs(b), <List<int>>[
        <int>[1, 8],
        <int>[4, 5],
        <int>[2, 7],
        <int>[3, 6],
      ]);
      expect(b.byeCount, 0);
    });

    test('this is not sequential pairing: 1 and 2 are kept apart', () {
      for (final int n in <int>[4, 8, 16, 32]) {
        final SeededBracket b = service.seed(
          mode: BracketDrawMode.rating,
          entrants: ratedField(n),
        );
        final Set<int> half = topHalf(b);
        expect(half.contains(1), isTrue, reason: 'n=$n');
        expect(
          half.contains(2),
          isFalse,
          reason: 'n=$n put seeds 1 and 2 in the same half',
        );
      }
    });

    test('the top four land in four separate quarters', () {
      final SeededBracket b = service.seed(
        mode: BracketDrawMode.rating,
        entrants: ratedField(16),
      );
      final int quarter = b.size ~/ 4;

      final Map<int, int> quarterOfSeed = <int, int>{};
      for (int i = 0; i < b.slots.length; i++) {
        final String? uid = b.slots[i];
        if (uid == null) continue;
        quarterOfSeed[b.seedByUid[uid]!] = i ~/ quarter;
      }

      final List<int> quarters = <int>[
        quarterOfSeed[1]!,
        quarterOfSeed[2]!,
        quarterOfSeed[3]!,
        quarterOfSeed[4]!,
      ];
      expect(quarters.toSet().length, 4, reason: 'quarters: $quarters');
    });
  });

  group('fields that are not a power of two', () {
    test('six players means two byes, to seeds 1 and 2', () {
      final SeededBracket b = service.seed(
        mode: BracketDrawMode.rating,
        entrants: ratedField(6),
      );

      expect(b.size, 8);
      expect(b.byeCount, 2);
      expect(seedPairs(b), <List<int>>[
        <int>[1, 0],
        <int>[4, 5],
        <int>[2, 0],
        <int>[3, 6],
      ]);
    });

    test('eleven players means five byes, to seeds 1 through 5', () {
      final SeededBracket b = service.seed(
        mode: BracketDrawMode.rating,
        entrants: ratedField(11),
      );

      expect(b.size, 16);
      expect(b.byeCount, 5);

      final Set<int> onBye = <int>{
        for (final List<int> pair in seedPairs(b))
          if (pair.contains(0)) pair.firstWhere((s) => s != 0),
      };
      expect(onBye, <int>{1, 2, 3, 4, 5});
    });

    test('a bye never goes to a weaker seed than one that plays', () {
      for (final int n in <int>[3, 5, 6, 7, 9, 11, 13, 17, 23]) {
        final SeededBracket b = service.seed(
          mode: BracketDrawMode.rating,
          entrants: ratedField(n),
        );
        final Set<int> onBye = <int>{
          for (final List<int> pair in seedPairs(b))
            if (pair.contains(0)) pair.firstWhere((s) => s != 0),
        };
        expect(onBye.length, b.byeCount, reason: 'n=$n');
        expect(
          onBye,
          <int>{for (int s = 1; s <= b.byeCount; s++) s},
          reason: 'n=$n gave a bye to someone outside the top ${b.byeCount}',
        );
      }
    });

    test('everyone is drawn exactly once, whatever the size', () {
      for (int n = 2; n <= 33; n++) {
        final SeededBracket b = service.seed(
          mode: BracketDrawMode.rating,
          entrants: ratedField(n),
        );
        final List<String> drawn = b.slots.whereType<String>().toList();
        expect(drawn.length, n, reason: 'n=$n');
        expect(drawn.toSet().length, n, reason: 'n=$n');
        expect(b.slots.length, b.size, reason: 'n=$n');
      }
    });
  });

  group('which source ranks the field', () {
    test('a rating draw goes by rating and ignores any placement', () {
      final SeededBracket b = service.seed(
        mode: BracketDrawMode.rating,
        entrants: <BracketEntrant>[
          const BracketEntrant(uid: 'rated', rating: 1200),
          const BracketEntrant(uid: 'placed', seedingNumber: 1, rating: 800),
        ],
      );

      expect(b.seedByUid['rated'], 1);
      expect(b.seedByUid['placed'], 2);
    });

    test('a placement draw goes by placement and ignores any rating', () {
      final SeededBracket b = service.seed(
        mode: BracketDrawMode.placement,
        entrants: <BracketEntrant>[
          const BracketEntrant(uid: 'runnerUp', seedingNumber: 2, rating: 1200),
          const BracketEntrant(uid: 'winner', seedingNumber: 1, rating: 800),
        ],
      );

      expect(b.seedByUid['winner'], 1);
      expect(b.seedByUid['runnerUp'], 2);
    });

    test('placements keep their order however they are numbered', () {
      final SeededBracket b = service.seed(
        mode: BracketDrawMode.placement,
        entrants: <BracketEntrant>[
          const BracketEntrant(uid: 'third', seedingNumber: 7),
          const BracketEntrant(uid: 'first', seedingNumber: 2),
          const BracketEntrant(uid: 'second', seedingNumber: 4),
        ],
      );

      expect(b.seedByUid['first'], 1);
      expect(b.seedByUid['second'], 2);
      expect(b.seedByUid['third'], 3);
    });

    test('whoever the source knows nothing about goes last', () {
      final SeededBracket byRating = service.seed(
        mode: BracketDrawMode.rating,
        entrants: <BracketEntrant>[
          const BracketEntrant(uid: 'unrated'),
          const BracketEntrant(uid: 'weak', rating: 700),
          const BracketEntrant(uid: 'strong', rating: 1100),
        ],
        rng: Random(1),
      );
      expect(byRating.seedByUid['strong'], 1);
      expect(byRating.seedByUid['weak'], 2);
      expect(byRating.seedByUid['unrated'], 3);

      // A player who was not copied in has no placement, so a placement draw
      // knows nothing about them however well rated they are.
      final SeededBracket byPlacement = service.seed(
        mode: BracketDrawMode.placement,
        entrants: <BracketEntrant>[
          const BracketEntrant(uid: 'newcomer', rating: 1300),
          const BracketEntrant(uid: 'second', seedingNumber: 2),
          const BracketEntrant(uid: 'first', seedingNumber: 1),
        ],
        rng: Random(1),
      );
      expect(byPlacement.seedByUid['first'], 1);
      expect(byPlacement.seedByUid['second'], 2);
      expect(byPlacement.seedByUid['newcomer'], 3);
    });

    test('a field the source knows nothing about comes out shuffled', () {
      final List<BracketEntrant> field = <BracketEntrant>[
        for (int i = 0; i < 12; i++) BracketEntrant(uid: 'p$i'),
      ];

      final SeededBracket a = service.seed(
        mode: BracketDrawMode.rating,
        entrants: field,
        rng: Random(1),
      );
      final SeededBracket b = service.seed(
        mode: BracketDrawMode.rating,
        entrants: field,
        rng: Random(2),
      );

      expect(a.slots, isNot(b.slots));
      expect(a.seedByUid.length, 12);
    });

    test('a random draw is not this service\'s business', () {
      expect(
        () =>
            service.seed(mode: BracketDrawMode.random, entrants: ratedField(4)),
        throwsArgumentError,
      );
    });

    test('an entrant with no uid is left out', () {
      final SeededBracket b = service.seed(
        mode: BracketDrawMode.rating,
        entrants: <BracketEntrant>[
          const BracketEntrant(uid: 'a', rating: 900),
          const BracketEntrant(uid: '  '),
          const BracketEntrant(uid: 'b', rating: 800),
        ],
      );

      expect(b.entrantCount, 2);
      expect(b.size, 2);
      expect(b.slots, <String?>['a', 'b']);
    });
  });
}
