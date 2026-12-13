import 'package:dgputt/models/valid_rounds_share.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('2/3 is the default', () {
    expect(ValidRoundsShare.defaultShare, ValidRoundsShare.twoThirds);
    expect(ValidRoundsShare.parse(null), ValidRoundsShare.twoThirds);
    expect(ValidRoundsShare.parse('nonsense'), ValidRoundsShare.twoThirds);
  });

  test('a stored key reads back as the same share', () {
    for (final ValidRoundsShare s in ValidRoundsShare.values) {
      expect(ValidRoundsShare.parse(s.key), s);
    }
  });

  test('counts the share of rounds played, rounded up', () {
    expect(ValidRoundsShare.half.countFor(12), 6);
    expect(ValidRoundsShare.half.countFor(5), 3);
    expect(ValidRoundsShare.twoThirds.countFor(12), 8);
    expect(ValidRoundsShare.twoThirds.countFor(4), 3);
    expect(ValidRoundsShare.all.countFor(7), 7);
  });

  test('always counts at least one round', () {
    expect(ValidRoundsShare.half.countFor(0), 1);
    expect(ValidRoundsShare.half.countFor(1), 1);
    expect(ValidRoundsShare.twoThirds.countFor(-3), 1);
  });
}
