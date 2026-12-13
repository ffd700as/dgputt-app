# Release Process

All releases are managed through a single script. Run it from the **project root** (`dgputt/`).

```bash
./scripts/release.sh [tf|prod|android]
```

For quick test builds outside the release flow, see [Manual fastlane lanes](#manual-fastlane-lanes) below.

## Release Types

### `tf` - TestFlight (iOS only)

Ships an iOS build to TestFlight for testing. Does **not** build Android.

```bash
./scripts/release.sh tf
```

**What it does:**

1. Prompts for fastlane lane (`prod` or `dev`)
2. Runs `cd ios && bundle exec fastlane <lane>` (builds & uploads to TestFlight)
3. Syncs `pubspec.yaml` version with the new iOS version
4. Commits and creates a tag: `tf-<version>-b<build>` (e.g. `tf-5.5.10-b236`)
5. Pushes `develop` branch and tags to origin

### `prod` - Production (iOS + Android)

Full production release for both platforms.

```bash
./scripts/release.sh prod
```

**What it does:**

1. Runs `cd ios && bundle exec fastlane prod` (builds & uploads iOS to App Store Connect)
2. Syncs `pubspec.yaml` and builds the Android app bundle
3. Uploads the `.aab` to Google Play as a **draft release on the production track** (`cd android && bundle exec fastlane prod skip_build:true`)
4. Commits and creates a tag: `v<version>` (e.g. `v5.5.10`)
5. Pushes `develop` branch and tags to origin
6. Merges `develop` into `main` and pushes

After completion, finish the release in each store console:

- **App Store Connect**: create the new version, write "What's new", pick the build, submit
- **Play Console → Production**: open the draft release, write release notes, **Review & roll out**

### `android` - Android only

Use this when iOS was already released via `tf` or `prod` and you only need the Android build.

```bash
./scripts/release.sh android
```

**What it does:**

1. Bumps `pubspec.yaml` build number (with optional version override)
2. Runs `flutter build appbundle --flavor prod --target lib/main_prod.dart --no-tree-shake-icons`
3. Uploads the `.aab` to Google Play as a **draft release on the production track**
4. Commits and creates a tag: `v<version>`
5. Pushes `develop` branch and tags to origin
6. Merges `develop` into `main` and pushes

As with `prod`: open the draft in Play Console → Production, write release notes and roll out.

## Manual fastlane lanes

For test builds outside the release script. All lanes build, bump the version and upload in one command.

### iOS → TestFlight

```bash
cd ios
bundle exec fastlane prod   # com.erlendjohnsen.dgputt (incl. watch app)
bundle exec fastlane dev    # com.erlendjohnsen.dgputt.dev
```

Both lanes bump the **patch** version in `Info.plist` (`increment_version_number`) before building. Change `bump_type` in `ios/fastlane/Fastfile` for minor/major.

### Android → Google Play internal testing

```bash
cd android
bundle exec fastlane internal
```

Builds the prod flavor, validates the bundle (libflutter.so/libapp.so, flutter/flutter#186810), uploads to the **internal testing** track and publishes immediately to the tester list. The build shows up in Play Store on enrolled test devices within minutes.

Version bumping mirrors iOS: by default the lane bumps the **patch** version in `pubspec.yaml` and always increments the build number (Google Play rejects reused versionCodes). Override with:

```bash
bundle exec fastlane internal bump:minor   # x.Y.0
bundle exec fastlane internal bump:major   # Y.0.0
bundle exec fastlane internal bump:none    # keep version, only bump build number
```

The same options work for `bundle exec fastlane prod` (production draft). When invoked from `release.sh` (`skip_build:true`), bumping and building are skipped - the script owns versioning there.

Note: the bump edits `pubspec.yaml` but does not commit - commit it (or let the next `release.sh` run pick it up).

## Prerequisites

- Must be on the `develop` branch (release script only)
- No uncommitted changes (warns if there are any)
- iOS fastlane setup: `cd ios && bundle install` (one-time)
- Android fastlane setup: `cd android && bundle install` (one-time)
- Android signing configured in `android/key.properties`
- Google Play service account key at `~/development/keystores/dgputt-play-service-account.json` (override with `PLAY_JSON_KEY_FILE`); validate with:
  ```bash
  cd android && bundle exec fastlane run validate_play_store_json_key json_key:~/development/keystores/dgputt-play-service-account.json
  ```

## Tag Format

| Release type | Tag format              | Example          |
| ------------ | ----------------------- | ---------------- |
| TestFlight   | `tf-<version>-b<build>` | `tf-5.5.10-b236` |
| Production   | `v<version>`            | `v5.5.10`        |
| Android-only | `v<version>`            | `v5.5.10`        |
