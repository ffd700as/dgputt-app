import 'dart:math';

import 'package:dgputt/services/measure_surface_field.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  MeasureSurfaceField fieldWith(List<MeasureSurfacePoint> points) =>
      MeasureSurfaceField()..replacePoints(points);

  MeasureSurfacePoint point(double x, double z, double height) =>
      MeasureSurfacePoint(x: x, z: z, height: height);

  group('height interpolation', () {
    test('an empty field is level at the origin', () {
      final field = MeasureSurfaceField();
      expect(field.heightAt(x: 0, z: 0), 0);
      expect(field.heightAt(x: 8, z: -3), 0);
      expect(field.pointCount, 0);
    });

    test('the origin stays on the ground by construction', () {
      final field = fieldWith([point(3, 0, 1.2), point(0, 4, -0.8)]);
      // The implicit origin point dominates its own location.
      expect(field.heightAt(x: 0, z: 0), closeTo(0, 0.02));
    });

    test('reads essentially the measured height at a sample point', () {
      final field = fieldWith([point(5, 0, 0.4), point(-5, 0, -0.4)]);
      expect(field.heightAt(x: 5, z: 0), closeTo(0.4, 0.02));
      expect(field.heightAt(x: -5, z: 0), closeTo(-0.4, 0.02));
    });

    test('interpolates between two measured cells', () {
      final field = fieldWith([point(4, 0, 0.0), point(6, 0, 1.0)]);
      final middle = field.heightAt(x: 5, z: 0);
      expect(middle, greaterThan(0.0));
      expect(middle, lessThan(1.0));
    });

    test('never overshoots the measured range', () {
      final field = fieldWith([
        point(4, 0, 0.0),
        point(6, 0, 1.0),
        point(5, 2, 0.5),
      ]);
      for (var r = 0.0; r <= 20; r += 0.5) {
        final height = field.heightAt(x: r, z: 0);
        expect(height, greaterThanOrEqualTo(-0.01));
        expect(height, lessThanOrEqualTo(1.01));
      }
    });

    test('extrapolates flat well beyond the scanned area', () {
      final field = fieldWith([point(3, 0, 0.5), point(4, 0, 0.5)]);
      // Far out the weights even off, so the surface stops changing rather
      // than continuing any local trend.
      final far = field.heightAt(x: 60, z: 0);
      final farther = field.heightAt(x: 120, z: 0);
      expect((farther - far).abs(), lessThan(0.02));
    });
  });

  group('corner interpolation', () {
    test('is exactly linear between marks on a measured line', () {
      final field = fieldWith([point(1, 0, 0.10), point(2, 0, 0.20)]);

      // Quarter of the way across the cell, so exactly a quarter of the rise.
      expect(field.heightAt(x: 1.25, z: 0), closeTo(0.125, 1e-9));
      expect(field.heightAt(x: 1.5, z: 0), closeTo(0.15, 1e-9));
      expect(field.heightAt(x: 1.75, z: 0), closeTo(0.175, 1e-9));
    });

    test('blends all four corners of a populated cell', () {
      final field = fieldWith([
        point(0, 0, 0),
        point(1, 0, 1),
        point(0, 1, 1),
        point(1, 1, 2),
      ]);

      expect(field.heightAt(x: 0.5, z: 0.5), closeTo(1.0, 1e-9));
      expect(field.heightAt(x: 1, z: 1), closeTo(2.0, 1e-9));
    });

    test('a distant mark cannot pull a measured cell off its own data', () {
      final near = [point(4, 0, 0.0), point(5, 0, 0.0)];
      final plain = fieldWith(near);
      // The same cell, with a large body of high ground far away. Averaging
      // every mark regardless of distance would drag this upward; reading
      // only the enclosing cell cannot.
      final withDistantHighGround = fieldWith([
        ...near,
        for (var i = 0; i < 40; i++)
          point(-10.0 - i % 8, (i / 8).floorToDouble(), 3.0),
      ]);

      expect(
        withDistantHighGround.heightAt(x: 4.5, z: 0),
        closeTo(plain.heightAt(x: 4.5, z: 0), 1e-9),
      );
    });

    test('rescaling over present corners stays continuous at a cell edge', () {
      // The cell to the right of x=1 has no far corners at all.
      final field = fieldWith([point(0, 0, 0), point(1, 0, 1), point(0, 1, 0)]);

      final approaching = field.heightAt(x: 0.999999, z: 0.4);
      final leaving = field.heightAt(x: 1.000001, z: 0.4);

      expect(leaving, closeTo(approaching, 1e-3));
    });

    test('leans to the closest mark outside the measured lattice', () {
      final field = fieldWith([point(3, 0, 0.5), point(4, 0, 0.9)]);

      // Nothing surrounds this, so it continues outward dominated by the
      // mark nearest to it rather than averaging in ones further behind.
      final height = field.heightAt(x: 20, z: 0);
      expect(height, greaterThan(0.7));
      expect(height, lessThanOrEqualTo(0.9));
    });

    test('the fallback has no step where the closest mark changes', () {
      final field = fieldWith([point(-4, 0, 0.0), point(4, 0, 1.0)]);

      // Either side of the point equidistant from both marks: a piecewise
      // nearest-mark rule would jump the whole way between them here.
      final before = field.heightAt(x: -0.001, z: 8);
      final after = field.heightAt(x: 0.001, z: 8);

      expect((after - before).abs(), lessThan(0.01));
    });

    test('averages the nearest marks when they tie', () {
      final field = fieldWith([point(4, 0, 0.0), point(6, 0, 1.0)]);

      // Equidistant from both, and the cell between them has no corners.
      expect(field.heightAt(x: 5, z: 0), closeTo(0.5, 1e-9));
    });
  });

  group('coverage', () {
    test('measured near an observation, extrapolated far from one', () {
      final field = fieldWith([point(5, 0, 0)]);
      expect(field.isMeasuredAt(x: 5, z: 0), isTrue);
      expect(field.isMeasuredAt(x: 6, z: 0), isTrue);
      expect(field.isMeasuredAt(x: 12, z: 0), isFalse);
    });

    test('the implicit origin point does not count as coverage', () {
      final field = MeasureSurfaceField();
      expect(field.isMeasuredAt(x: 0, z: 0), isFalse);
      expect(field.nearestDistanceMeters(x: 0, z: 0), double.infinity);
    });

    test('coverage ends at the coverage radius', () {
      final field = fieldWith([point(5, 0, 0)]);
      expect(field.isMeasuredAt(x: 6.4, z: 0), isTrue);
      expect(field.isMeasuredAt(x: 6.6, z: 0), isFalse);
      expect(field.isMeasuredAt(x: 6, z: 1), isTrue);
      expect(field.isMeasuredAt(x: 6.2, z: 1.2), isFalse);
    });

    test('nearest distance measures to the closest cell', () {
      final field = fieldWith([point(3, 0, 0), point(-4, 0, 0)]);
      expect(field.nearestDistanceMeters(x: 3, z: 4), closeTo(4, 1e-9));
    });
  });

  group('line-of-sight distance', () {
    test('equals the horizontal distance on level ground', () {
      final field = fieldWith([point(5, 0, 0), point(10, 0, 0)]);
      expect(field.lineOfSightDistance(x: 10, z: 0), closeTo(10, 1e-9));
    });

    test('is zero at the origin', () {
      final field = fieldWith([point(5, 0, 1)]);
      expect(field.lineOfSightDistance(x: 0, z: 0), closeTo(0, 0.02));
    });

    test('is the straight 3D line to the ground point', () {
      final field = fieldWith([point(6, 8, 1.5)]);
      expect(
        field.lineOfSightDistance(x: 6, z: 8),
        closeTo(sqrt(100 + 1.5 * 1.5), 1e-9),
      );
    });

    test('ignores the terrain between basket and ground point', () {
      // A crown in the middle, back to level at the far end: the sight line
      // passes through the crown, so the distance stays horizontal.
      final field = fieldWith([
        for (var r = 1; r <= 9; r++) point(r.toDouble(), 0, r == 5 ? 1 : 0),
        point(10, 0, 0),
      ]);
      expect(field.lineOfSightDistance(x: 10, z: 0), closeTo(10, 1e-9));
    });
  });

  group('inverse: horizontal radius for a line-of-sight distance', () {
    test('matches the distance on level ground', () {
      final field = fieldWith([point(5, 0, 0), point(12, 0, 0)]);
      expect(
        field.horizontalRadiusForLineOfSight(ux: 1, uz: 0, distance: 8),
        closeTo(8, 1e-9),
      );
    });

    test('pulls the ring inward on a slope', () {
      final field = fieldWith([
        for (var r = 1; r <= 12; r++) point(r.toDouble(), 0, r * 0.2),
      ]);
      final radius = field.horizontalRadiusForLineOfSight(
        ux: 1,
        uz: 0,
        distance: 10,
      );
      expect(radius, lessThan(10));
    });

    test('round-trips against lineOfSightDistance', () {
      final field = fieldWith([
        for (var r = 1; r <= 15; r++) point(r.toDouble(), 0, r * 0.15),
      ]);
      for (final distance in [4.0, 9.0, 15.0]) {
        final radius = field.horizontalRadiusForLineOfSight(
          ux: 1,
          uz: 0,
          distance: distance,
        );
        expect(
          field.lineOfSightDistance(x: radius, z: 0),
          closeTo(distance, 0.002),
        );
      }
    });

    test('a non-positive distance maps to a zero radius', () {
      final field = fieldWith([point(5, 0, 0.5)]);
      expect(
        field.horizontalRadiusForLineOfSight(ux: 1, uz: 0, distance: 0),
        0,
      );
    });
  });

  group('snapshot lifecycle', () {
    test('replacePoints marks the field dirty until applied', () {
      final field = MeasureSurfaceField();
      expect(field.hasNewSamples, isFalse);
      field.replacePoints([point(2, 0, 0.1)]);
      expect(field.hasNewSamples, isTrue);
      field.markApplied();
      expect(field.hasNewSamples, isFalse);
    });

    test('replacePoints replaces rather than accumulates', () {
      final field = fieldWith([point(2, 0, 0.1), point(3, 0, 0.2)]);
      expect(field.pointCount, 2);
      field.replacePoints([point(2, 0, 0.1)]);
      expect(field.pointCount, 1);
    });

    test('clear drops the points but keeps the origin anchored', () {
      final field = fieldWith([point(5, 0, 1.0)])..clear();
      expect(field.pointCount, 0);
      expect(field.hasNewSamples, isFalse);
      expect(field.heightAt(x: 5, z: 0), 0);
    });
  });
}
