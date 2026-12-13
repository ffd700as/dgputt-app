import 'dart:math';

import 'package:dgputt/services/measure_geometry.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vector_math/vector_math_64.dart';

void main() {
  group('ringRadiiMeters', () {
    test('covers every metre from 4 to 15', () {
      expect(MeasureGeometry.ringRadiiMeters, [
        4,
        5,
        6,
        7,
        8,
        9,
        10,
        11,
        12,
        13,
        14,
        15,
      ]);
    });

    test('includes the Circle 1 boundary', () {
      expect(
        MeasureGeometry.ringRadiiMeters,
        contains(MeasureGeometry.circleOneRadiusMeters),
      );
    });
  });

  group('isCircleOne', () {
    test('is true only for the 10 m ring', () {
      final circleOneRings = MeasureGeometry.ringRadiiMeters
          .where(MeasureGeometry.isCircleOne)
          .toList();
      expect(circleOneRings, [10]);
    });
  });

  group('metersToFeet', () {
    test('converts using the standard factor', () {
      expect(MeasureGeometry.metersToFeet(1), closeTo(3.28084, 1e-9));
      expect(MeasureGeometry.metersToFeet(10), closeTo(32.8084, 1e-9));
      expect(MeasureGeometry.metersToFeet(0), 0);
    });
  });

  group('horizontalDistanceMeters', () {
    test('measures straight-line distance on the ground plane', () {
      expect(
        MeasureGeometry.horizontalDistanceMeters(x1: 0, z1: 0, x2: 3, z2: 4),
        closeTo(5, 1e-9),
      );
    });

    test('is zero for identical points', () {
      expect(
        MeasureGeometry.horizontalDistanceMeters(x1: 2, z1: -7, x2: 2, z2: -7),
        0,
      );
    });

    test('ignores direction (symmetry)', () {
      final a = MeasureGeometry.horizontalDistanceMeters(
        x1: -1.5,
        z1: 2,
        x2: 4,
        z2: -3.5,
      );
      final b = MeasureGeometry.horizontalDistanceMeters(
        x1: 4,
        z1: -3.5,
        x2: -1.5,
        z2: 2,
      );
      expect(a, b);
    });
  });

  group('ringLabel', () {
    test('formats metres as whole numbers', () {
      expect(MeasureGeometry.ringLabel(4, useMeters: true), '4 m');
      expect(MeasureGeometry.ringLabel(10, useMeters: true), '10 m');
      expect(MeasureGeometry.ringLabel(15, useMeters: true), '15 m');
    });

    test('formats feet rounded to the nearest whole foot', () {
      expect(MeasureGeometry.ringLabel(4, useMeters: false), '13 ft');
      expect(MeasureGeometry.ringLabel(10, useMeters: false), '33 ft');
      expect(MeasureGeometry.ringLabel(15, useMeters: false), '49 ft');
    });
  });

  group('circleOneLabel', () {
    test('shows the active unit first', () {
      expect(MeasureGeometry.circleOneLabel(useMeters: true), '10 m · 33 ft');
      expect(MeasureGeometry.circleOneLabel(useMeters: false), '33 ft · 10 m');
    });
  });

  group('screenNudgeWorldDelta', () {
    test('maps screen axes to world axes for an upright phone', () {
      // Identity pose: the camera looks along world -Z, so screen-up
      // (away from the user) nudges toward -Z and screen-right toward +X.
      final away = MeasureGeometry.screenNudgeWorldDelta(
        cameraPose: Matrix4.identity(),
        rightMeters: 0,
        forwardMeters: 0.01,
      );
      expect(away.x, closeTo(0, 1e-9));
      expect(away.y, 0);
      expect(away.z, closeTo(-0.01, 1e-9));

      final right = MeasureGeometry.screenNudgeWorldDelta(
        cameraPose: Matrix4.identity(),
        rightMeters: 0.01,
        forwardMeters: 0,
      );
      expect(right.x, closeTo(0.01, 1e-9));
      expect(right.y, 0);
      expect(right.z, closeTo(0, 1e-9));
    });

    test('never moves the origin vertically, even for a pitched phone', () {
      // 45° downward pitch: the view direction has a large vertical
      // component that must be projected away, not applied.
      final delta = MeasureGeometry.screenNudgeWorldDelta(
        cameraPose: Matrix4.rotationX(-pi / 4),
        rightMeters: 0.01,
        forwardMeters: 0.01,
      );
      expect(delta.y, 0);
      // The forward step keeps its full 1 cm length in the ground plane.
      expect(delta.z, closeTo(-0.01, 1e-9));
      expect(delta.x, closeTo(0.01, 1e-9));
    });

    test('falls back to the phone top edge when aiming straight down', () {
      // -90° pitch: the view direction is vertical, so screen-up follows
      // the camera's local +Y (the top edge), which now points along -Z.
      final delta = MeasureGeometry.screenNudgeWorldDelta(
        cameraPose: Matrix4.rotationX(-pi / 2),
        rightMeters: 0,
        forwardMeters: 0.01,
      );
      expect(delta.x, closeTo(0, 1e-9));
      expect(delta.y, 0);
      expect(delta.z, closeTo(-0.01, 1e-9));
    });
  });

  group('averagePosition', () {
    test('is the component-wise mean', () {
      final mean = MeasureGeometry.averagePosition([
        Vector3(0, 1, -2),
        Vector3(2, 3, 4),
      ]);
      expect(mean.x, 1);
      expect(mean.y, 2);
      expect(mean.z, 1);
    });
  });

  group('maxHorizontalSpreadMeters', () {
    test('ignores vertical differences', () {
      expect(
        MeasureGeometry.maxHorizontalSpreadMeters([
          Vector3(0, 0, 0),
          Vector3(0, 5, 0),
        ]),
        0,
      );
    });

    test('finds the widest horizontal pair', () {
      expect(
        MeasureGeometry.maxHorizontalSpreadMeters([
          Vector3(0, 0, 0),
          Vector3(0.01, 0, 0),
          Vector3(-0.02, 0, 0),
        ]),
        closeTo(0.03, 1e-9),
      );
    });
  });

  group('labelYawRadians', () {
    test('points glyph tops away from a reader north of the origin', () {
      // Reader at +Z: yaw 0 keeps the label upright toward them.
      expect(MeasureGeometry.labelYawRadians(ux: 0, uz: 1, flipped: false), 0);
    });

    test('turns 180° when flipped', () {
      expect(
        MeasureGeometry.labelYawRadians(ux: 0, uz: 1, flipped: true),
        closeTo(pi, 1e-9),
      );
    });
  });

  group('isPlausibleCameraHeight', () {
    test('accepts typical standing camera heights', () {
      expect(MeasureGeometry.isPlausibleCameraHeight(1.4), isTrue);
      expect(MeasureGeometry.isPlausibleCameraHeight(0.9), isTrue);
      expect(MeasureGeometry.isPlausibleCameraHeight(1.8), isTrue);
    });

    test('rejects heights that imply a mis-detected ground plane', () {
      expect(MeasureGeometry.isPlausibleCameraHeight(0.2), isFalse);
      expect(MeasureGeometry.isPlausibleCameraHeight(3.0), isFalse);
    });
  });

  group('formatLiveDistance', () {
    test('shows two decimals in metres', () {
      expect(
        MeasureGeometry.formatLiveDistance(7.34, useMeters: true),
        '7.34 m',
      );
      expect(
        MeasureGeometry.formatLiveDistance(10, useMeters: true),
        '10.00 m',
      );
    });

    test('shows two decimals in feet', () {
      expect(
        MeasureGeometry.formatLiveDistance(7.34, useMeters: false),
        '24.08 ft',
      );
      expect(
        MeasureGeometry.formatLiveDistance(10, useMeters: false),
        '32.81 ft',
      );
    });
  });

  group('altitudeLabel', () {
    test('shows a signed whole foot', () {
      expect(MeasureGeometry.altitudeLabel(0.31, useMeters: false), '+1ft↑');
      expect(MeasureGeometry.altitudeLabel(-0.61, useMeters: false), '-2ft↓');
    });

    test('shows a signed one-decimal metre', () {
      expect(MeasureGeometry.altitudeLabel(0.2, useMeters: true), '+0.2m↑');
      expect(MeasureGeometry.altitudeLabel(-1.24, useMeters: true), '-1.2m↓');
    });

    test('keeps an upward arrow when the value rounds to zero', () {
      expect(MeasureGeometry.altitudeLabel(0.02, useMeters: false), '0ft↑');
      expect(MeasureGeometry.altitudeLabel(-0.02, useMeters: false), '0ft↑');
      expect(MeasureGeometry.altitudeLabel(0.02, useMeters: true), '0.0m↑');
      expect(MeasureGeometry.altitudeLabel(-0.02, useMeters: true), '0.0m↑');
    });
  });
}
