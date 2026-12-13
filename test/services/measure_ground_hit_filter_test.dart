import 'package:dgputt/services/measure_ar_types.dart';
import 'package:dgputt/services/measure_ground_hit_filter.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vector_math/vector_math_64.dart';

void main() {
  MeasureArHit hit(
    double x,
    double y,
    double z, {
    MeasureArHitKind kind = MeasureArHitKind.depth,
    double? normalUp,
  }) => MeasureArHit(
    kind: kind,
    position: Vector3(x, y, z),
    distanceMeters: 1.5,
    planeId: kind == MeasureArHitKind.depth ? null : 'ground',
    surfaceNormalUp: normalUp,
  );

  test('returns the median after a compact run of observed hits', () {
    final filter = MeasureGroundHitFilter(requiredSamples: 5);
    expect(filter.add(hit(1.00, 0.01, 2.00)), isNull);
    expect(filter.add(hit(1.02, 0.00, 1.99)), isNull);
    expect(filter.add(hit(0.99, -0.01, 2.01)), isNull);
    expect(filter.add(hit(1.01, 0.01, 2.02)), isNull);
    final stable = filter.add(hit(1.00, 0.00, 2.00));

    expect(stable, isNotNull);
    expect(stable!.position.x, 1.00);
    expect(stable.position.y, 0.00);
    expect(stable.position.z, 2.00);
  });

  test('a jump resets the run and cannot lock immediately', () {
    final filter = MeasureGroundHitFilter(requiredSamples: 3);
    filter.add(hit(0.00, 0.00, 1.00));
    filter.add(hit(0.01, 0.00, 1.01));

    expect(filter.add(hit(3.00, 0.50, 4.00)), isNull);
    expect(filter.add(hit(3.01, 0.50, 4.01)), isNull);
    expect(filter.add(hit(2.99, 0.49, 4.00)), isNotNull);
  });

  test('unobserved hits clear accumulated confidence', () {
    final filter = MeasureGroundHitFilter(requiredSamples: 3);
    filter.add(hit(0.00, 0.00, 1.00));
    filter.add(hit(0.01, 0.00, 1.01));
    expect(
      filter.add(hit(0.00, 0.00, 1.00, kind: MeasureArHitKind.planeInfinite)),
      isNull,
    );
    expect(filter.add(hit(0.00, 0.00, 1.00)), isNull);
  });

  test('broad-angle terrain cannot establish the reference point', () {
    final filter = MeasureGroundHitFilter(requiredSamples: 3);

    expect(filter.add(hit(0, 0, 1, normalUp: 0.75)), isNull);
    expect(filter.add(hit(0.01, 0, 1, normalUp: 0.75)), isNull);
    expect(filter.add(hit(0, 0, 1.01, normalUp: 0.75)), isNull);

    expect(filter.add(hit(0, 0, 1, normalUp: 0.95)), isNull);
    expect(filter.add(hit(0.01, 0, 1, normalUp: 0.95)), isNull);
    expect(filter.add(hit(0, 0, 1.01, normalUp: 0.95)), isNotNull);
  });

  group('observed-point instance', () {
    MeasureGroundHitFilter observedPointFilter() => MeasureGroundHitFilter(
      requiredSamples: 3,
      accepts: (hit) => hit.onObservedPoint,
    );

    test('locks on a compact run of feature points', () {
      final filter = observedPointFilter();
      const kind = MeasureArHitKind.featurePoint;

      expect(filter.add(hit(1.00, 0.01, 2.00, kind: kind)), isNull);
      expect(filter.add(hit(1.02, 0.00, 1.99, kind: kind)), isNull);
      expect(filter.add(hit(1.00, 0.00, 2.00, kind: kind)), isNotNull);
    });

    test('rejects the plane and depth hits the origin filter accepts', () {
      final filter = observedPointFilter();

      expect(filter.add(hit(0, 0, 1, kind: MeasureArHitKind.depth)), isNull);
      expect(
        filter.add(hit(0, 0, 1, kind: MeasureArHitKind.planeGeometry)),
        isNull,
      );
      expect(
        filter.add(hit(0, 0, 1, kind: MeasureArHitKind.planeExtent)),
        isNull,
      );
    });

    test('a plane hit mid-run clears accumulated confidence', () {
      final filter = observedPointFilter();
      const kind = MeasureArHitKind.featurePoint;

      filter.add(hit(0.00, 0.00, 1.00, kind: kind));
      filter.add(hit(0.01, 0.00, 1.01, kind: kind));
      expect(
        filter.add(hit(0, 0, 1, kind: MeasureArHitKind.planeGeometry)),
        isNull,
      );
      expect(filter.add(hit(0.00, 0.00, 1.00, kind: kind)), isNull);
    });
  });
}
