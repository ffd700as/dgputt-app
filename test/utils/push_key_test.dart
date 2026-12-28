import 'package:dgputt/utils/push_key.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('encodes the time in 8 base-64 characters', () {
    expect(pushKeyAt(DateTime.fromMillisecondsSinceEpoch(0)), '--------');
    expect(pushKeyAt(DateTime.fromMillisecondsSinceEpoch(65)), '------00');
    expect(pushKeyAt(DateTime(2026, 12, 23)), hasLength(8));
  });

  test('sorts by time', () {
    final day = DateTime(2026, 12, 23);
    final keys = [
      for (var hour = 0; hour < 48; hour++)
        pushKeyAt(day.add(Duration(hours: hour))),
    ];
    expect([...keys]..sort(), keys);
  });
}
