# dgputt Copilot Instructions

## Architecture Overview

dgputt is a **portrait-only Flutter mobile app** for disc golf putting practice. Backend is Firebase (Auth, Realtime Database, Firestore, Cloud Functions). State management uses **Provider** (ChangeNotifiers).

**Key entry points:**

- `lib/main.dart` – Provider setup, theming, quick actions
- `lib/root.dart` – Auth gating (login vs home)
- `lib/main_dev.dart` / `lib/main_prod.dart` – Flavor entry points

**Data flow:** Screens → Providers → Firebase → Models (data classes with `fromJson`)

## Design System (CRITICAL)

The project has a strict custom design system. **ALWAYS** use semantic tokens instead of hardcoded values.

### Colors

```dart
// ✅ Do
context.appColors.primary
context.appColors.surface
context.appColors.textMuted
context.gameColors.jyly  // for per-game accents

// ❌ Never
Colors.white
Color(0xFF...)
kPrimaryC  // legacy constant
```

### Typography

```dart
// ✅ Use AppText widget
AppText.heading2('Title', context: context);
AppText.body('Description', context: context);
AppText.label('Stats', context: context, color: context.appColors.textMuted);

// ❌ Avoid
Text('Title', style: TextStyle(...))
```

### Spacing

```dart
// ✅ Use gap widgets
const VerticalGap.small()   // 8px
const VerticalGap.medium()  // 16px
const HorizontalGap.large() // 24px

// ❌ Avoid
SizedBox(height: 16)
k10Space  // legacy constant
```

### Buttons

```dart
// ✅ Use AppButton variants
AppButton.primary(label: 'Start', onPressed: _start);
AppButton.secondary(label: 'Cancel', onPressed: _cancel);
AppButton.ghost(label: 'Skip', onPressed: _skip);
AppButton.destructive(label: 'Delete', onPressed: _delete);

// ❌ Avoid
ElevatedButton(...)
DefaultSmallButton  // legacy
```

### Dimensions

```dart
context.appDimensions.paddingPage  // outer page padding
context.appDimensions.paddingCard  // card inner padding
context.appDimensions.radiusCard   // corner radius
```

## Build & Run

```bash
# Development
flutter run --flavor dev --target lib/main_dev.dart

# Production build
flutter build appbundle --flavor prod --target lib/main_prod.dart --no-tree-shake-icons

# iOS release via Fastlane
cd ios && bundle exec fastlane dev   # TestFlight
cd ios && bundle exec fastlane prod  # Production
```

## State Management Patterns

**Providers** (`lib/providers/`) are `ChangeNotifier`s that:

- Listen to `FirebaseAuth.authStateChanges()` for session changes
- Fetch data from Firebase on init
- Call `notifyListeners()` after state updates

```dart
// Access in widgets
final profile = Provider.of<ProfileProvider>(context);
context.watch<SettingsProvider>().darkMode;
```

**Navigation** uses Flutter's built-in `Navigator`:

```dart
Navigator.push(context, MaterialPageRoute(builder: (_) => const ScreenName()));
Navigator.of(context).pop();
```

## Firebase Data Structure

- `_users/{uid}` – User profiles
- `_dgputt2/{uid}` – User rounds data
- `_totalStats/user/{uid}` – Aggregated user stats
- `_totalStats/global` – Global leaderboards

Models in `lib/models/` use `fromJson` constructors for deserialization.

## Key Conventions

1. **Dark mode support** is automatic when using `context.appColors.*`
2. **No manual MediaQuery** – use `context.appView.logicalWidth` instead
3. **Material widgets** (ToggleButtons, TextField) are already themed – don't override their colors
4. **Legacy code migration** – when editing old files, migrate to design system tokens
5. **Cloud Functions** are in `functions/` (Node.js), deployed separately

## File Organization

```
lib/
├── design_system/    # DS tokens & components (colors, text, buttons, gaps)
├── providers/        # ChangeNotifier state management
├── screens/          # App screens by feature
├── services/         # Business logic (auth, data, league)
├── models/           # Data classes
├── components/       # Shared UI widgets
├── theme/            # ThemeData & widget sub-themes
└── constants/        # ⚠️ Legacy - migrate away from this
```

## Testing

```bash
flutter test                           # run all tests
flutter test test/models/round_test.dart  # run a specific file
```

- Tests live in `test/` mirroring `lib/` structure (e.g., `test/models/`, `test/services/`)
- Use `flutter_test` (built-in) – similar to Jest/Vitest: `group()`, `test()`, `expect()`
- Pure logic (models, services) → unit tests; UI → widget tests with `testWidgets()`
- CI runs format check, analysis, and tests on PRs to develop/main and pushes to main (`.github/workflows/ci.yml`)

## Code Quality

```bash
dart format lib/ test/            # auto-format (like Prettier)
flutter analyze --no-fatal-infos  # static analysis (like ESLint)
./scripts/install-hooks.sh        # install pre-commit hook
```

- Pre-commit hook runs format check + analysis on staged `.dart` files
- CI enforces the same checks on PRs

## Things to Avoid

- Creating new color/TextStyle constants outside design_system/
- Using raw `Text` widget for user-facing copy (use `AppText`)
- Hardcoding spacing values (use `VerticalGap`/`HorizontalGap`)
- Referencing `lib/constants/constants.dart` for colors

## Commit Messages

When code changes are made, end your response with a ready-to-use commit message:

```
git commit -am "type(scope): description"
```

Types: `feat`, `fix`, `refactor`, `style`, `docs`, `chore`
Scope: affected area (e.g., `league`, `putt`, `design-system`)

Example: `git commit -am "feat(league): add team registration flow"`
