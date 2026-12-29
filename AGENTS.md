# AGENTS.md - dgputt Flutter Project

This file is read by Claude, Codex, and other AI coding agents at the start of every session.
Follow these rules exactly. They are non-negotiable.

---

## Project Overview

- **Flutter** (Dart) app - iOS, Android, with a watchOS companion (`ios/dgputt Watch App`) and a Wear OS app (`wear/`)
- **Firebase** backend: Realtime Database (main database), Firestore (courses, push tokens, station templates), Auth, Analytics, Crashlytics, Messaging, Storage, Cloud Functions (Node.js, `functions/`)
- **State management:** Provider (`ChangeNotifier`)
- **Subscriptions:** RevenueCat
- **Environments:** `main_dev.dart` (dev) / `main_prod.dart` (prod)
- **11 game modes:** stormputt, twenty, fifty, hundred, jyly, jyly_long, froysa, shuffle, runsjø, survival, cornhole

---

## Non-Negotiable Rules

### Design System - always use tokens, never hardcode

| Need               | Use                                                                | Never use                                                     |
| ------------------ | ------------------------------------------------------------------ | ------------------------------------------------------------- |
| Colors             | `context.appColors.<token>`                                        | `Colors.white`, `Colors.black`, `Color(0xFF...)`, `kPrimaryC` |
| Per-game colors    | `context.gameColors.colorForKey(key)`                              | Hardcoded game hex values                                     |
| Typography         | `AppText.heading1/heading2/body/bodySmall/label(...)`              | `Text('...', style: TextStyle(...))`                          |
| Vertical spacing   | `VerticalGap.tiny/small/medium/large/xLarge()`                     | `SizedBox(height: 16)`, `k10Space`                            |
| Horizontal spacing | `HorizontalGap.tiny/small/medium/large/xLarge()`                   | `SizedBox(width: 8)`                                          |
| Padding / radius   | `context.appDimensions.paddingPage/paddingCard/radiusCard`         | Hardcoded padding or border radius                            |
| Buttons            | `AppButton.primary/secondary/ghost/outlined/text/destructive(...)` | `ElevatedButton`, `TextButton`, `DefaultSmallButton`          |
| Screen width       | `context.appView.logicalWidth`                                     | `MediaQuery.sizeOf(context).width`                            |
| Segmented choice   | `ToggleButtons` (full width: `FullWidthToggleButtons<T>` in `components/`) | `SegmentedButton` / `ButtonSegment` - never use these |

**Spacing scale:**

| Widget               | Value |
| -------------------- | ----- |
| `VerticalGap.tiny`   | 4px   |
| `VerticalGap.small`  | 8px   |
| `VerticalGap.medium` | 16px  |
| `VerticalGap.large`  | 24px  |
| `VerticalGap.xLarge` | 32px  |

**Key color tokens:** `primary`, `onPrimary`, `background`, `onBackground`, `surface`, `onSurface`, `textPrimary`, `textMuted`, `success`, `error`, `warning`, `info`, `ctaPrimary`, `onCtaPrimary`

Dark mode is automatic when you use tokens. Never test only in light mode.

---

## Backend: Rules and Cloud Functions

The app is not trusted: anyone with an account can call Firebase directly. Read [`docs/BACKEND.md`](docs/BACKEND.md) before touching data access. In short:

- **Rules live in the repo** (`database.rules.json`, `firestore.rules`, `storage.rules`) and are never edited in the Firebase console. A new node, collection or Storage path needs rules **and** a test in `rules-tests/`.
- **Never open a whole node.** Rules cascade: a parent `.write` cannot be taken back by a child.
- **Checks rules cannot do go in a callable Cloud Function** that verifies `context.auth`, the caller's role and every input.
- **Use the existing functions:**
  - PIN check → `verifyEventPin` (the app never reads or compares a PIN; admins use `EventPinService` / `_pinSecrets`)
  - Ratings → `applyMatchRating` / `applyFieldRating` via `PlayerRatingService` / `FieldRatingService` (never write `_competeMatches/ratings` from the app)
  - E-mail → `_usersPrivate/{uid}`, never `_users`
  - Display names → claimed in `_displayNames` together with `_users/{uid}/displayName` (`AuthService`, `DisplayNameService`)
  - User search → `searchUsers` (never read all of `_users`)
- **Players may not change event settings.** Registered players write scores, matches, groups, pairs and round times; everything else on an event (title, date, admins, PIN, format, rounds, finished …) is for admins.
- **Older app versions must keep working.** Breaking changes go in two steps: backend that accepts old and new apps first, stricter rules once old versions are gone (`_appConfig/minVersion` forces updates).
- **Rating maths exists in Dart and JS** and must match: change both, regenerate `test/fixtures/rating_vectors.json` and run `test/services/compete/rating_parity_test.dart`.
- **Deploy to `dev` first**, test, then `prod`.

---

## Folder Placement Rules

```
lib/
├── design_system/    → DS tokens & components - source of truth for styling
├── providers/        → ChangeNotifier state (UI-aware reactive layer)
├── screens/          → App screens, one subfolder per feature
│   └── <screen>/
│       ├── <screen>_screen.dart      ← screen widget
│       └── widgets/                  ← screen-specific widgets only
├── services/         → Business logic and data fetching (no UI, no notifyListeners)
├── models/           → Data classes with fromJson constructors
├── components/       → Shared UI widgets reused across multiple screens
├── theme/            → ThemeData & widget sub-themes
├── api/              → External API clients (PDGA, RevenueCat)
├── firebase/         → Firebase config and helpers
├── notifications/    → Push notification handling
├── utils/            → Pure utility functions
└── constants/        → ⚠️ DEPRECATED - do not add to this folder
```

**Providers vs Services - the rule:**

- `providers/` - reactive state layer; holds UI state, calls `notifyListeners()`, consumed by widgets
- `services/` - pure logic and data fetching; no `notifyListeners()`, no widget awareness; providers call services

**Where does new code go:**

- New screen → new subfolder in `screens/`
- Widget used in one screen only → `screens/<screen>/widgets/`
- Widget used across multiple screens → `components/`
- Firebase data operations → `services/`
- State that widgets watch → `providers/`
- New data model → `models/` with `fromJson` constructor

---

## Naming Conventions

| Type                     | Convention        | Example                            |
| ------------------------ | ----------------- | ---------------------------------- |
| Files                    | `snake_case.dart` | `league_provider.dart`             |
| Classes / Widgets        | `PascalCase`      | `LeagueScreen`, `AppButton`        |
| Functions / Methods      | `camelCase`       | `startRound()`, `fetchUserStats()` |
| Variables                | `camelCase`       | `isLoading`, `userProfile`         |
| Constants (use DS)       | via context       | `context.appColors.primary`        |
| Legacy constants (avoid) | `kNameC`          | `kPrimaryC` - migrate on sight     |

---

## State Management Pattern

```dart
// Provider definition (lib/providers/)
class LeagueProvider extends ChangeNotifier {
  List<League> _leagues = [];
  List<League> get leagues => _leagues;
  bool isLoading = false;

  Future<void> fetchLeagues() async {
    isLoading = true;
    notifyListeners();
    _leagues = await _leagueService.getLeagues();  // call service
    isLoading = false;
    notifyListeners();
  }
}

// Widget consumption
context.watch<LeagueProvider>().leagues
Provider.of<LeagueProvider>(context, listen: false).fetchLeagues()
```

Navigation uses Flutter's built-in Navigator - no go_router or auto_route.

---

## Firebase Data Paths

Realtime Database (main database):

| Path                                    | Purpose                                            |
| --------------------------------------- | -------------------------------------------------- |
| `_users/{uid}`                          | Public user profile (no e-mail)                    |
| `_usersPrivate/{uid}`                   | E-mail - only the user and admins                  |
| `_displayNames/{key}`                   | Unique display names → uid                         |
| `_dgputt2/{uid}`                        | User rounds (append-only)                          |
| `_totalStats/user/{uid}`                | Aggregated user stats (written by functions)       |
| `_totalStats/global`                    | Global leaderboards                                |
| `_leagues/`, `_leaguesData/`            | Leagues and their summaries                        |
| `_single_events/`, `_singleEventsData/` | Standalone events and their summaries              |
| `_pinSecrets/`                          | League/event PINs - admins only                    |
| `_competeMatches/`, `_matchChallenges/` | Head-to-head matches, ratings (ratings: functions) |
| `_putterCatalog`                        | Putter molds and plastics (Putting Lab)            |
| `_putters/{uid}`                        | Putters a player owns - only the user              |
| `_puttLab/{uid}/experiments`, `.../sessions/{experimentId}` | Experiments with two to ten options, and the hits of every set - only the user |
| `_puttLab/{uid}/battles`                | Finished battles, between putters or other options - only the user (those that count in Progress are also `puttinglab` rounds in `_dgputt2`) |
| `_appConfig`                            | Minimum app version and store links                |

Firestore: `courses`, `courseLayouts`, `fcm_tokens/{fid}` and `users/{uid}/fcm_tokens/{fid}` (push targets: the app saves `{ type: "fid", fid, userId, platform }`; older docs with `token` and no `type` are legacy and only deleted; send only via `functions/helpers/push.js`, see `docs/NOTIFICATIONS.md`), `_leaguestations`, `admins/{uid}`, `leagueAdmins/{leagueId}` (mirrored by a function for Storage rules).

---

## Distances

Always store and pass distances as a **`distanceIndex` (int)** - an index into `SettingsProvider.meterDstFull` / `feetDstFull`. Resolve the display label at read time based on the user's unit setting.

**Exception:** Jyly stores `distanceMeters` inside `player1` / `player2` match document nodes because the jyly game engine requires a raw float for per-round distance calculations. This is the only permitted use.

---

## Commit Message Format

```
type(scope): description

Types: feat, fix, refactor, style, docs, chore
Scope: affected area (e.g. league, putt, design-system, compete)

Examples:
  feat(league): add team registration flow
  fix(putt): correct stroke count on miss
  refactor(design-system): migrate constants to DS tokens
  chore(deps): bump firebase_core to 3.x
```

---

## Build Commands

```bash
# Run in dev
flutter run --flavor dev --target lib/main_dev.dart

# Analyze (must pass before committing)
flutter analyze --no-fatal-infos

# Format (must pass before committing)
dart format lib/ test/

# Test
flutter test

# Firebase rule tests (needs Java)
firebase emulators:exec --only database,firestore,storage --project demo-dgputt "npm --prefix rules-tests test"

# Deploy rules / one function to dev
firebase deploy --only database,firestore:rules,storage --project dev
firebase deploy --only functions:<name> --project dev

# Android production build (local check only)
flutter build appbundle --flavor prod --target lib/main_prod.dart --no-tree-shake-icons

# Releases and TestFlight/Play uploads run on GitHub Actions - see docs/RELEASE.md
```

---

## Migration Rules (apply when touching legacy code)

- `Text('...', style: TextStyle(...))` → `AppText.heading1/heading2/body/bodySmall/label(...)`
- `SizedBox(height: N)` → `VerticalGap.small/medium/large/xLarge()`
- `kPrimaryC`, `Colors.white`, `Color(0xFF...)` → `context.appColors.<token>`
- `ElevatedButton`, `DefaultSmallButton` → appropriate `AppButton` variant
- `MediaQuery.sizeOf(context).width` → `context.appView.logicalWidth`
- `SegmentedButton` → `ToggleButtons` (styled by `lib/theme/widgets/toggle_buttons_theme.dart`), or `FullWidthToggleButtons<T>` when it should fill the width
- Hardcoded radii/padding → `context.appDimensions.*`
- Do not add new code to `lib/constants/` - migrate existing references on sight

---

## Before Submitting Code

- [ ] DS tokens used everywhere (no hardcoded colors, spacing, text styles)
- [ ] Dark mode looks correct (it's automatic if tokens are used)
- [ ] `dart format lib/ test/` passes
- [ ] `flutter analyze --no-fatal-infos` passes
- [ ] No new references to `lib/constants/constants.dart`
- [ ] No hardcoded secrets or credentials
- [ ] Error handling in place
- [ ] New data access has rules and rule tests, and follows `docs/BACKEND.md`
- [ ] Older app versions still work against the new backend

---

## At Session Start - Read These Files (if you have them)

These live outside the repo, on the maintainers' machines. If they exist, read them before writing code:

| File                                                                        | Why                                                         |
| --------------------------------------------------------------------------- | ----------------------------------------------------------- |
| `~/Documents/AI/KnowledgeBase/Projects/dgputt/Technical/development-log.md` | Recent decisions, in-progress work, completed tasks         |
| `~/Documents/AI/KnowledgeBase/Projects/dgputt/Technical/bug-tracker.md`     | Active bugs - don't accidentally re-introduce a known issue |

These two change between sessions. Architecture, design system rules, and naming conventions are already in this file.

---

## Where to Find Deeper Context

- Full design system docs → `docs/DESIGN_SYSTEM.md`
- Git strategy → `docs/GIT_STRATEGY.md`
- Notification architecture → `docs/NOTIFICATIONS.md`
- Rules, Cloud Functions and data access → `docs/BACKEND.md`
- Releases → `docs/RELEASE.md`
- Architecture & tech stack (full) → `~/Documents/AI/KnowledgeBase/Projects/dgputt/Technical/architecture.md`
- Code standards (full) → `~/Documents/AI/KnowledgeBase/Projects/dgputt/Technical/code-standards.md`
