import 'package:dgputt/models/points_system.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('standard is the Formula 1 table with a floor of 1', () {
    const PointsSystem s = PointsSystem.standard;
    expect(s.floor, 1);
    expect(s.pointsFor(1, completed: true), 25);
    expect(s.pointsFor(2, completed: true), 18);
    expect(s.pointsFor(10, completed: true), 1);
    expect(s.pointsFor(11, completed: true), 1);
    expect(s.pointsFor(40, completed: true), 1);
  });

  test(
    'a floor of 0 gives nothing beyond 10th, a higher floor lifts the tail',
    () {
      const PointsSystem zero = PointsSystem(floor: 0);
      expect(zero.pointsFor(11, completed: true), 0);
      const PointsSystem five = PointsSystem(floor: 5);
      expect(five.pointsFor(7, completed: true), 6);
      expect(five.pointsFor(8, completed: true), 5);
      expect(five.pointsFor(30, completed: true), 5);
    },
  );

  test('no points for not finishing, whatever the floor', () {
    const PointsSystem s = PointsSystem(floor: 10);
    expect(s.pointsFor(1, completed: false), 0);
  });

  test('custom places beyond the table get the floor', () {
    const PointsSystem s = PointsSystem(
      kind: PointsSystemKind.custom,
      floor: 2,
      customPoints: [10, 6, 3],
    );
    expect(s.validate(), isNull);
    expect(s.pointsFor(1, completed: true), 10);
    expect(s.pointsFor(3, completed: true), 3);
    expect(s.pointsFor(4, completed: true), 2);
  });

  test('custom points must fall with each place and stay above the floor', () {
    PointsSystem custom(List<int> p, {int floor = 1}) => PointsSystem(
      kind: PointsSystemKind.custom,
      floor: floor,
      customPoints: p,
    );
    expect(custom([5, 5]).validate(), isNotNull);
    expect(custom([3, 5]).validate(), isNotNull);
    expect(custom([5, 3, 0]).validate(), isNotNull);
    expect(custom([]).validate(), isNotNull);
    expect(custom([5, 3], floor: 4).validate(), isNotNull);
    expect(custom([5, 3], floor: 3).validate(), isNull);
    expect(const PointsSystem(floor: 11).validate(), isNotNull);
  });

  test('reads back what it wrote, and falls back to standard', () {
    const PointsSystem s = PointsSystem(
      kind: PointsSystemKind.custom,
      floor: 3,
      customPoints: [9, 5],
    );
    final PointsSystem back = PointsSystem.parse(s.toJson());
    expect(back.isCustom, isTrue);
    expect(back.floor, 3);
    expect(back.customPoints, [9, 5]);

    expect(PointsSystem.parse(null).isCustom, isFalse);
    expect(PointsSystem.parse(null).floor, 1);
    expect(
      PointsSystem.parse({
        'type': 'custom',
        'floor': 1,
        'places': [1, 2],
      }).isCustom,
      isFalse,
    );
  });
}
