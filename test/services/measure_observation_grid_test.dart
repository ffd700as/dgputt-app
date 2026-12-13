import 'package:dgputt/services/measure_observation_grid.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('MeasureObservationGrid', () {
    test('keeps a cell blank until three stable observations arrive', () {
      final grid = MeasureObservationGrid();

      final first = grid.addObservation(x: 0.2, z: -0.3, height: 0.1);
      final second = grid.addObservation(x: 0.21, z: -0.31, height: 0.11);
      final stable = grid.addObservation(x: 0.19, z: -0.29, height: 0.09);

      expect(first, isNull);
      expect(second, isNull);
      expect(stable, isNotNull);
      expect(stable!.x, 0);
      expect(stable.z, 0);
      expect(stable.height, closeTo(0.1, 1e-9));
      expect(grid.populatedCellCount, 1);
    });

    test('keeps horizontal coordinates fixed at the cell centre', () {
      final grid = MeasureObservationGrid(requiredStableObservations: 1);

      final first = grid.addObservation(x: 0.2, z: -0.3, height: 0.1);
      final updated = grid.addObservation(x: 0.4, z: -0.45, height: 0.3);

      expect(updated!.cellId, first!.cellId);
      expect(updated.x, first.x);
      expect(updated.z, first.z);
      expect(grid.populatedCellCount, 1);
    });

    test('exposes one current point per populated cell', () {
      final grid = MeasureObservationGrid(requiredStableObservations: 1);

      grid.addObservation(x: 0.1, z: 0.1, height: 0.1);
      grid.addObservation(x: 0.20, z: 0, height: 0.30);
      grid.addObservation(x: 0.19, z: 0.02, height: 0.31);
      grid.addObservation(x: 0.18, z: 0.04, height: 0.32);

      expect(grid.points, hasLength(1));
      expect(grid.points.single.x, 0);
      expect(grid.points.single.z, 0);
      // Still provisional, and a published height never rises - so the
      // three later readings near 0.31 cannot lift it off the first one.
      expect(grid.points.single.locked, isFalse);
      expect(grid.points.single.height, closeTo(0.1, 1e-9));
    });

    test('creates a separate point after crossing a cell boundary', () {
      final grid = MeasureObservationGrid(requiredStableObservations: 1);

      final centre = grid.addObservation(x: 0.49, z: 0, height: 0);
      final neighbour = grid.addObservation(x: 0.51, z: 0, height: 0.05);

      expect(centre!.x, 0);
      expect(neighbour!.x, 1);
      expect(grid.populatedCellCount, 2);
    });

    test('uses near-centre median instead of whole-cell observations', () {
      final grid = MeasureObservationGrid();

      grid.addObservation(x: 0.40, z: 0, height: 0.40);
      grid.addObservation(x: -0.40, z: 0, height: -0.40);
      final point = grid.addObservation(x: 0.05, z: 0, height: 0.05);

      expect(point, isNotNull);
      expect(point!.height, closeTo(0.05, 1e-9));
    });

    test('prefers a supported lower near-centre height cluster', () {
      final grid = MeasureObservationGrid();
      MeasureObservationGridPoint? point;

      for (var i = 0; i < 5; i++) {
        point = grid.addObservation(x: 0.20, z: 0, height: 0.24 + i * 0.005);
      }
      // Seeing through to ground 24 cm lower re-locks the cell, but only
      // once that lower level has a full lock band of its own behind it.
      for (var i = 0; i < 5; i++) {
        point = grid.addObservation(x: 0, z: 0, height: 0.01 + i * 0.005);
      }

      expect(point, isNotNull);
      expect(point!.height, closeTo(0.02, 1e-9));
    });

    test('an isolated low near-centre hit cannot replace the median', () {
      final grid = MeasureObservationGrid();
      MeasureObservationGridPoint? point;

      for (var i = 0; i < 5; i++) {
        point = grid.addObservation(x: 0.20, z: 0, height: 0.24 + i * 0.005);
      }
      point = grid.addObservation(x: 0, z: 0, height: 0.01);

      expect(point, isNotNull);
      expect(point!.height, closeTo(0.25, 1e-9));
    });

    test('falls back to whole-cell median without central hits', () {
      final grid = MeasureObservationGrid();

      grid.addObservation(x: 0.30, z: 0, height: 0.30);
      grid.addObservation(x: 0.40, z: 0, height: 0.40);
      final point = grid.addObservation(x: -0.40, z: 0, height: -0.40);

      expect(point, isNotNull);
      expect(point!.height, closeTo(0.30, 1e-9));
    });

    test('does not prefer a lower cluster in the whole-cell fallback', () {
      final grid = MeasureObservationGrid();
      MeasureObservationGridPoint? point;

      for (var i = 0; i < 5; i++) {
        point = grid.addObservation(x: 0.49, z: 0, height: 0.20 + i * 0.005);
      }
      for (var i = 0; i < 3; i++) {
        point = grid.addObservation(x: 0.30, z: 0, height: i * 0.005);
      }

      expect(point, isNotNull);
      expect(point!.height, closeTo(0.2025, 1e-9));
    });

    test('allows stable observations following a 45 degree slope', () {
      final grid = MeasureObservationGrid();

      grid.addObservation(x: -0.40, z: 0, height: -0.40);
      grid.addObservation(x: 0, z: 0, height: 0);
      final point = grid.addObservation(x: 0.40, z: 0, height: 0.40);

      expect(point, isNotNull);
      expect(point!.height, 0);
    });

    test('does not reject a stable height relative to the basket', () {
      final grid = MeasureObservationGrid();

      grid.addObservation(x: 2.00, z: 0, height: 1.50);
      grid.addObservation(x: 2.01, z: 0, height: 1.51);
      final point = grid.addObservation(x: 1.99, z: 0, height: 1.49);

      expect(point, isNotNull);
      expect(point!.height, closeTo(1.50, 1e-9));
    });

    test('does not populate from observations steeper than 45 degrees', () {
      final grid = MeasureObservationGrid();

      grid.addObservation(x: 0.30, z: 0, height: 0);
      grid.addObservation(x: 0.35, z: 0, height: 0.30);
      final point = grid.addObservation(x: 0.40, z: 0, height: 0.60);

      expect(point, isNull);
      expect(grid.populatedCellCount, 0);
    });

    test('moves an established point down on three supported observations', () {
      final grid = MeasureObservationGrid();

      grid.addObservation(x: 0, z: 0, height: 0.30);
      grid.addObservation(x: 0, z: 0, height: 0.31);
      var point = grid.addObservation(x: 0, z: 0, height: 0.32);
      expect(point!.height, closeTo(0.31, 1e-9));

      grid.addObservation(x: 0, z: 0, height: 0.10);
      grid.addObservation(x: 0, z: 0, height: 0.11);
      point = grid.addObservation(x: 0, z: 0, height: 0.12);

      expect(point!.height, closeTo(0.11, 1e-9));
    });

    group('locking', () {
      test('stays provisional until enough readings agree tightly', () {
        final grid = MeasureObservationGrid();

        grid.addObservation(x: 0, z: 0, height: 0.10);
        grid.addObservation(x: 0, z: 0, height: 0.11);
        final third = grid.addObservation(x: 0, z: 0, height: 0.12);
        expect(third!.locked, isFalse);

        grid.addObservation(x: 0, z: 0, height: 0.11);
        final fifth = grid.addObservation(x: 0, z: 0, height: 0.10);

        expect(fifth!.locked, isTrue);
      });

      test('a settling cell never rises either', () {
        final grid = MeasureObservationGrid();
        for (final height in [0.10, 0.11, 0.12]) {
          grid.addObservation(x: 0, z: 0, height: height);
        }
        final settled = grid.points.single;
        expect(settled.locked, isFalse);

        // A sustained run 40 cm higher, never tight enough to lock. Before
        // the published height was pinned this walked the whole cell up.
        for (final height in [0.50, 0.44, 0.52, 0.58, 0.46, 0.55]) {
          grid.addObservation(x: 0, z: 0, height: height);
        }

        expect(grid.points.single.height, lessThanOrEqualTo(settled.height));
      });

      test('a settling cell still drops on corroborated lower ground', () {
        final grid = MeasureObservationGrid();
        for (final height in [0.30, 0.31, 0.32]) {
          grid.addObservation(x: 0, z: 0, height: height);
        }
        expect(grid.points.single.height, closeTo(0.31, 1e-9));

        for (final height in [0.10, 0.11, 0.12]) {
          grid.addObservation(x: 0, z: 0, height: height);
        }

        expect(grid.points.single.height, closeTo(0.11, 1e-9));
      });

      test('readings off a fitted surface never lock a cell', () {
        final grid = MeasureObservationGrid();
        // A plane laid over tall grass: many readings, agreeing almost
        // exactly, all of them too high. Precision is not accuracy.
        for (var i = 0; i < 12; i++) {
          grid.addObservation(
            x: 0,
            z: 0,
            height: 0.30 + i * 0.001,
            source: MeasureObservationSource.mappedSurface,
          );
        }

        expect(grid.points.single.locked, isFalse);
      });

      test('measured readings under a fitted surface still lock', () {
        final grid = MeasureObservationGrid();
        for (var i = 0; i < 6; i++) {
          grid.addObservation(
            x: 0,
            z: 0,
            height: 0.30,
            source: MeasureObservationSource.mappedSurface,
          );
        }
        expect(grid.points.single.locked, isFalse);

        // Readings that actually reached the ground: noisier, lower, and the
        // only ones allowed to commit.
        for (final height in [0.06, 0.09, 0.05, 0.10, 0.07]) {
          grid.addObservation(
            x: 0,
            z: 0,
            height: height,
            source: MeasureObservationSource.estimatedPoint,
          );
        }

        expect(grid.points.single.locked, isTrue);
        expect(grid.points.single.height, closeTo(0.07, 1e-9));
      });

      test('scattered readings never lock', () {
        final grid = MeasureObservationGrid();
        // Spread far wider than the 4 cm lock band, so no five of them ever
        // group tightly enough to commit.
        for (final height in [0.10, 0.30, 0.20, 0.40, 0.35, 0.25]) {
          grid.addObservation(x: 0, z: 0, height: height);
        }

        expect(grid.points.single.locked, isFalse);
      });

      test('a locked height never rises, however much evidence arrives', () {
        final grid = MeasureObservationGrid();
        for (var i = 0; i < 5; i++) {
          grid.addObservation(x: 0, z: 0, height: 0.10);
        }
        final locked = grid.points.single;
        expect(locked.locked, isTrue);

        // A sustained, tightly grouped run 20 cm higher - exactly what would
        // have walked the old model upward.
        for (var i = 0; i < 12; i++) {
          grid.addObservation(x: 0, z: 0, height: 0.30);
        }

        expect(grid.points.single.height, closeTo(locked.height, 1e-9));
      });

      test('a clearly lower, equally supported reading re-locks', () {
        final grid = MeasureObservationGrid();
        for (var i = 0; i < 5; i++) {
          grid.addObservation(x: 0, z: 0, height: 0.30);
        }
        expect(grid.points.single.height, closeTo(0.30, 1e-9));

        for (var i = 0; i < 5; i++) {
          grid.addObservation(x: 0, z: 0, height: 0.10);
        }

        expect(grid.points.single.height, closeTo(0.10, 1e-9));
        expect(grid.points.single.locked, isTrue);
      });

      test('a locked cell follows small corroborated drops', () {
        final grid = MeasureObservationGrid();
        for (var i = 0; i < 5; i++) {
          grid.addObservation(x: 0, z: 0, height: 0.30);
        }

        // 2 cm below, with a full lock band behind it. Small drops must be
        // followed: this is how the grid absorbs the origin shifting under
        // it as tracking refines, which arrives a centimetre at a time.
        for (var i = 0; i < 8; i++) {
          grid.addObservation(x: 0, z: 0, height: 0.28);
        }

        expect(grid.points.single.height, closeTo(0.28, 1e-9));
      });

      test('a lone lower reading still cannot move a locked cell', () {
        final grid = MeasureObservationGrid();
        for (var i = 0; i < 5; i++) {
          grid.addObservation(x: 0, z: 0, height: 0.30);
        }

        // One reading is not a lock band, so it cannot drag the cell down
        // however far below it sits.
        grid.addObservation(x: 0, z: 0, height: 0.05);

        expect(grid.points.single.height, closeTo(0.30, 1e-9));
      });
    });

    test('clear removes all observed cells', () {
      final grid = MeasureObservationGrid(requiredStableObservations: 1);
      grid.addObservation(x: 2, z: 3, height: 0.1);

      grid.clear();

      expect(grid.populatedCellCount, 0);
      expect(grid.points, isEmpty);
    });

    group('observation spread', () {
      test('a single observation has no spread', () {
        final grid = MeasureObservationGrid(requiredStableObservations: 1);

        final point = grid.addObservation(x: 0, z: 0, height: 0.1);

        expect(point!.spreadMeters, 0);
      });

      test('reports the range of the observations behind the height', () {
        final grid = MeasureObservationGrid(requiredStableObservations: 3);
        grid.addObservation(x: 0, z: 0, height: 0.10);
        grid.addObservation(x: 0, z: 0, height: 0.13);

        final point = grid.addObservation(x: 0, z: 0, height: 0.12);

        expect(point!.spreadMeters, closeTo(0.03, 1e-9));
      });

      test('a clean slope is not counted as disagreement', () {
        final grid = MeasureObservationGrid(requiredStableObservations: 3);
        // Five perfectly measured readings on a 50% slope through one cell:
        // 20 cm of raw height range, none of it measurement error.
        for (final x in [-0.2, -0.1, 0.0, 0.1, 0.2]) {
          grid.addObservation(x: x, z: 0, height: x * 0.5);
        }

        expect(grid.points.single.spreadMeters, lessThan(0.03));
      });

      test('scatter at one spot is still reported in full', () {
        final grid = MeasureObservationGrid(requiredStableObservations: 3);
        // Same position every time, so no slope can explain the disagreement.
        for (final height in [0.10, 0.14, 0.12]) {
          grid.addObservation(x: 0, z: 0, height: height);
        }

        expect(grid.points.single.spreadMeters, closeTo(0.04, 1e-9));
      });

      test('a sloped cell reads tighter than a scattered flat one', () {
        final sloped = MeasureObservationGrid(requiredStableObservations: 3);
        for (final x in [-0.2, -0.1, 0.0, 0.1, 0.2]) {
          sloped.addObservation(x: x, z: 0, height: x * 0.5);
        }
        final scattered = MeasureObservationGrid(requiredStableObservations: 3);
        for (final (i, height) in [0.10, 0.18, 0.12, 0.16, 0.11].indexed) {
          scattered.addObservation(x: (i - 2) * 0.1, z: 0, height: height);
        }

        expect(
          sloped.points.single.spreadMeters,
          lessThan(scattered.points.single.spreadMeters),
        );
      });

      test('agreeing observations read tighter than scattered ones', () {
        final tight = MeasureObservationGrid(requiredStableObservations: 3);
        for (final height in [0.100, 0.101, 0.102]) {
          tight.addObservation(x: 0, z: 0, height: height);
        }
        final scattered = MeasureObservationGrid(requiredStableObservations: 3);
        for (final height in [0.08, 0.12, 0.10]) {
          scattered.addObservation(x: 0, z: 0, height: height);
        }

        expect(
          tight.points.single.spreadMeters,
          lessThan(scattered.points.single.spreadMeters),
        );
      });
    });

    group('publishing', () {
      test('a reading that moves nothing reports no change', () {
        final grid = MeasureObservationGrid(requiredStableObservations: 1);

        final first = grid.addObservation(x: 0, z: 0, height: 0.20);
        final repeat = grid.addObservation(x: 0, z: 0, height: 0.20);

        expect(first, isNotNull);
        expect(repeat, isNull);
        // The cell is still there - it just had nothing new to say.
        expect(grid.points.single.height, closeTo(0.20, 1e-9));
      });

      test('a locked cell reports nothing for readings that confirm it', () {
        final grid = MeasureObservationGrid();
        for (var i = 0; i < 5; i++) {
          grid.addObservation(x: 0, z: 0, height: 0.20);
        }
        expect(grid.points.single.locked, isTrue);

        expect(grid.addObservation(x: 0, z: 0, height: 0.20), isNull);
      });

      test('committing to a height is itself a change worth reporting', () {
        final grid = MeasureObservationGrid();
        for (final height in [0.10, 0.11, 0.12, 0.11]) {
          grid.addObservation(x: 0, z: 0, height: height);
        }
        expect(grid.points.single.locked, isFalse);

        final locked = grid.addObservation(x: 0, z: 0, height: 0.10);

        expect(locked, isNotNull);
        expect(locked!.locked, isTrue);
      });

      test('dropping onto lower ground is reported', () {
        final grid = MeasureObservationGrid(requiredStableObservations: 1);
        grid.addObservation(x: 0, z: 0, height: 0.20);
        expect(grid.addObservation(x: 0, z: 0, height: 0.20), isNull);

        final dropped = grid.addObservation(x: 0, z: 0, height: 0.05);

        expect(dropped, isNotNull);
        expect(dropped!.height, lessThan(0.20));
      });

      test('a change of evidence class reaches the published point', () {
        final grid = MeasureObservationGrid(requiredStableObservations: 1);
        for (var i = 0; i < 2; i++) {
          grid.addObservation(
            x: 0,
            z: 0,
            height: 0.20,
            source: MeasureObservationSource.mappedSurface,
          );
        }
        expect(
          grid.points.single.source,
          MeasureObservationSource.mappedSurface,
        );

        for (var i = 0; i < 5; i++) {
          grid.addObservation(
            x: 0,
            z: 0,
            height: 0.20,
            source: MeasureObservationSource.depth,
          );
        }

        // Source drives the dot's colour, so it may not be suppressed even
        // though the height never moved.
        expect(grid.points.single.source, MeasureObservationSource.depth);
      });

      test('drift below the tolerance still surfaces once it accumulates', () {
        // Each step on its own is small enough to be suppressed. Because
        // suppression is measured against the last *published* height rather
        // than the last computed one, the cell cannot creep away unreported.
        final grid = MeasureObservationGrid(requiredStableObservations: 1);
        grid.addObservation(x: 0, z: 0, height: 0.20);
        final start = grid.points.single.height;

        var reported = 0;
        for (var i = 1; i <= 40; i++) {
          if (grid.addObservation(x: 0, z: 0, height: 0.20 - i * 0.0004) !=
              null) {
            reported++;
          }
        }

        expect(reported, greaterThan(0));
        expect(grid.points.single.height, lessThan(start - 0.001));
      });
    });
  });
}
