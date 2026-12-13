# dgputt

[![CI](https://github.com/FFD700AS/dgputt-app/actions/workflows/ci.yml/badge.svg)](https://github.com/FFD700AS/dgputt-app/actions/workflows/ci.yml)
![prod](https://img.shields.io/github/v/tag/FFD700AS/dgputt-app?filter=v*&label=prod&color=green)

Disc golf putting practice: putting games, statistics, leagues and head-to-head matches.

[App Store](https://apps.apple.com/app/id1536711552) · [Google Play](https://play.google.com/store/apps/details?id=com.erlendjohnsen.dgputt)

## Features

- **Putting games** - Stormputt, JYLY, Twenty, Fifty, Hundred, Survival, Shuffle, Frøysa, Runsjø, Cornhole and more
- **Statistics** - round history, per-distance stats and progress over time
- **Leagues and events** - registration, check-in, groups, doubles, divisions, Swiss and round-robin pairing, TD tools and push notifications
- **Compete** - challenges and rated matches against other players
- **Courses** - courses and layouts shared by the community
- **Watch apps** - Apple Watch and Wear OS

## Tech

Flutter (Provider) · Firebase (Realtime Database, Firestore, Auth, Storage, Cloud Functions, FCM, Crashlytics, Analytics) · RevenueCat · fastlane

## Getting started

Create the local config that is not in the repo:

| File | Content | Template |
| ---- | ------- | -------- |
| `lib/config/secrets.dart` | Google Maps/Places API key | `lib/config/secrets.dart.example` |
| `android/local.properties` | add `googleMapsApiKey=...` | - |
| `functions/.env` | SMTP settings for Cloud Functions | `functions/.env.example` |

```bash
cp lib/config/secrets.dart.example lib/config/secrets.dart
flutter pub get
flutter run --flavor dev --target lib/main_dev.dart
```

The `dev` flavor uses the `dgputt-dev` Firebase project, `prod` uses production.

## Project layout

```
lib/          Flutter app (screens, providers, services, models, design_system)
functions/    Cloud Functions (Node.js)
rules-tests/  Tests for the Firebase rules
wear/         Wear OS app
ios/          iOS app, Apple Watch app and widget, fastlane
android/      Android app, fastlane
scripts/      Release and maintenance scripts
docs/         Documentation
```

## Backend

Firebase rules are in `database.rules.json`, `firestore.rules` and `storage.rules`, and are only changed here. Read [`docs/BACKEND.md`](docs/BACKEND.md) before changing data access or Cloud Functions.

```bash
# Rule tests (needs Java)
firebase emulators:exec --only database,firestore,storage --project demo-dgputt "npm --prefix rules-tests test"

# Deploy to dev first, then prod
firebase deploy --only database,firestore:rules,storage --project dev
firebase deploy --only functions --project dev
```

## Documentation

- [`AGENTS.md`](AGENTS.md) - coding rules (also for AI tools)
- [`docs/BACKEND.md`](docs/BACKEND.md) - rules, Cloud Functions and data access
- [`docs/DESIGN_SYSTEM.md`](docs/DESIGN_SYSTEM.md) - design system
- [`docs/RELEASE.md`](docs/RELEASE.md) - releases
- [`docs/GIT_STRATEGY.md`](docs/GIT_STRATEGY.md) - branches
- [`docs/NOTIFICATIONS.md`](docs/NOTIFICATIONS.md) - push notifications

## Contributing

Issues and pull requests are welcome. See [`CONTRIBUTING.md`](CONTRIBUTING.md).

## License

dgputt is source available under the [PolyForm Shield License 1.0.0](LICENSE). You may read, use and change the code, but not to provide a product that competes with dgputt. See the license for the details.

The name "dgputt" and the dgputt logo are trademarks of FFD700 AS. They are not covered by the license and may not be used for other apps or services.

Copyright © 2022–2026 FFD700 AS.
