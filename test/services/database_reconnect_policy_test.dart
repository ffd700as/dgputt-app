import 'package:dgputt/services/database_reconnect_policy.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late DateTime now;
  late DatabaseReconnectPolicy policy;
  setUp(() {
    now = DateTime(2026);
    policy = DatabaseReconnectPolicy(now: () => now);
  });

  test('renews after a long trip away, once', () {
    policy.appLeft();
    now = now.add(const Duration(minutes: 2));
    expect(policy.appReturned(saving: false), true);
    expect(policy.appReturned(saving: false), false);
  });

  test('leaves the connection alone after a short trip', () {
    policy.appLeft();
    now = now.add(const Duration(seconds: 10));
    expect(policy.appReturned(saving: false), false);
  });

  test('never renews during a save', () {
    policy.appLeft();
    now = now.add(const Duration(minutes: 2));
    expect(policy.appReturned(saving: true), false);
  });
}
