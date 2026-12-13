# Integration Test Runbook (League)

This setup runs Flutter integration tests against the local Firebase emulators.

## 1) Install dependencies

```bash
flutter pub get
```

## 2) Start Firebase emulators

```bash
firebase emulators:start --only auth,database,firestore,storage
```

## 3) Reset and seed RTDB emulator

```bash
./scripts/testing/reset_rtdb.sh
./scripts/testing/seed_rtdb.sh test_fixtures/rtdb/league_smoke_seed.json
```

## 4) Run integration smoke test

```bash
flutter test integration_test/league_smoke_test.dart
```

## Notes

- Test app entrypoint is `lib/main_test.dart`.
- `main_test.dart` forces Firebase emulator usage:
  - Auth `9099`
  - Realtime Database `9000`
  - Firestore `8080`
  - Storage `9199`
- On Android emulators, host `10.0.2.2` is used automatically; other platforms use `127.0.0.1`.
