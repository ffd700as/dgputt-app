import 'package:dgputt/notifications/services/push_registration_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late DateTime now;
  late PushRegistrationStore store;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    now = DateTime(2026, 12, 18, 12);
    store = PushRegistrationStore(clock: () => now);
  });

  test('nothing saved is not fresh', () async {
    expect(await store.isFresh(fid: 'fid1', userId: 'u1'), isFalse);
  });

  test('fresh within 7 days, stale after', () async {
    await store.markSaved(fid: 'fid1', userId: 'u1');
    now = now.add(const Duration(days: 6, hours: 23));
    expect(await store.isFresh(fid: 'fid1', userId: 'u1'), isTrue);
    now = now.add(const Duration(hours: 1));
    expect(await store.isFresh(fid: 'fid1', userId: 'u1'), isFalse);
  });

  test('another FID or user is not fresh', () async {
    await store.markSaved(fid: 'fid1', userId: 'u1');
    expect(await store.isFresh(fid: 'fid2', userId: 'u1'), isFalse);
    expect(await store.isFresh(fid: 'fid1', userId: 'u2'), isFalse);
  });

  test('a clock set back is not fresh', () async {
    await store.markSaved(fid: 'fid1', userId: 'u1');
    now = now.subtract(const Duration(days: 1));
    expect(await store.isFresh(fid: 'fid1', userId: 'u1'), isFalse);
  });

  test('clearSaved forgets the FID', () async {
    await store.markSaved(fid: 'fid1', userId: 'u1');
    await store.clearSaved();
    expect(await store.savedFid(), isNull);
    expect(await store.isFresh(fid: 'fid1', userId: 'u1'), isFalse);
  });

  test('legacy token round trip', () async {
    expect(await store.legacyToken(), isNull);
    expect(await store.legacyTokenChecked(), isFalse);
    await store.setLegacyToken('old');
    await store.markLegacyTokenChecked();
    expect(await store.legacyToken(), 'old');
    expect(await store.legacyTokenChecked(), isTrue);
    await store.clearLegacyToken();
    expect(await store.legacyToken(), isNull);
  });
}
