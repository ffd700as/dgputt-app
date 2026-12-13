# dgputt Design System (DS) Guide

## Overview

dgputt is a mobile-only Flutter app that runs in portrait mode. Its UI is powered by Flutter `ThemeData` plus a set of custom `ThemeExtension`s (colors, typography, spacing) and DS-driven components. Every new widget should lean on these semantic tokens so the app stays consistent across features, form factors, and color schemes (light + dark) without ad-hoc styling.

### Quick rules (TL;DR)

If you’re adding or editing UI in dgputt, always:

- Use `context.appColors` for colors (not hex values or `k*` constants).
- Use `AppText.*` for user-visible text where possible.
- Use `VerticalGap` / `HorizontalGap` for spacing instead of raw `SizedBox`.
- Use `context.appDimensions` for structural padding/radii (page shells, cards, buttons).
- Use `AppButton` (and other DS widgets) for primary actions.

## Accessing the design system in code

`lib/design_system/app_theme_extension.dart` adds the `AppTheme` extension to both `ThemeData` and `BuildContext`. That’s why you can call `context.appColors`, `context.appText`, and `context.appSpacing` anywhere inside a widget. If you only have a theme reference, the same getters exist on `context`. Prefer those semantic getters rather than reaching for `context.colorScheme` or introducing new globals.

## Core Principles

- **Consistency over ad-hoc styling.** Use the provided semantic tokens; do not reimplement local palettes or text styles.
- **Semantic colors.** Prefer `context.appColors` for every `Color` instead of raw hex values or legacy constants (kPrimaryC, kWhiteC, etc.).
- **Semantic typography.** Use `AppText` factories (or `context.appText` when you truly need a `TextStyle`) rather than creating new `Text` + `TextStyle` combos.
- **Measured spacing.** Use `VerticalGap` / `HorizontalGap` (or `context.appSpacing`) instead of arbitrary `SizedBox` values.
- **Accessibility & dark mode.** `AppText` clamps text scaling to 1.0–1.3× using `MediaQuery.textScalerOf(context)`, color tokens expose onX/contrast pairs, and `AppColorsTheme.dark()` mirrors the palette for dark mode. Always use semantic tokens so the app remains legible and high-contrast.

## Colors (`AppColorsTheme` / `context.appColors`)

`AppColorsTheme` (see `lib/design_system/app_colors_theme.dart`) exposes semantic tokens such as:

| Token                                                        | Purpose / Example Usage                   |
| ------------------------------------------------------------ | ----------------------------------------- |
| `primary`, `onPrimary`                                       | Brand CTA (primary FABs, accents)         |
| `secondary`, `onSecondary`                                   | Supporting actions, filters, toggles      |
| `background`, `onBackground`                                 | Scaffold backgrounds, scaffold text       |
| `surface`, `onSurface`                                       | Cards, sheets, dialogs                    |
| `surfaceMuted`, `surfaceMutedStrong`                         | Overlays, charts, skeletons               |
| `textPrimary`, `textMuted`                                   | Default copy + secondary labels           |
| `success`, `onSuccess`, `successMuted`, `successMutedStrong` | Positive states, pills, toast backgrounds |
| `error`, `onError`, `errorMuted`                             | Errors, destructive actions               |
| `warning`, `info`, `link`                                    | Status badges, inline links               |
| `ctaPrimary`, `onCtaPrimary`                                 | AppButton + chip CTAs                     |
| `roundHighlight`                                             | Active round chips, score highlights      |

Use them through `context.appColors`:

```dart
Scaffold(
  backgroundColor: context.appColors.background,
  body: Card(
    color: context.appColors.surface,
    child: AppButton.primary(
      label: 'Start session',
      onPressed: () {},
    ),
  ),
)
```

**Never introduce new references to legacy constants** (`kPrimaryC`, `kWhiteC`, …). If you see one while editing a widget, migrate it to `context.appColors` instead of copying it forward.

### Game colors

Per-game accents live in `context.gameColors` (see `lib/design_system/game_colors.dart`). These wrap the DS tokens for every game (stormputt, twenty, fifty, hundred, jyly, jyly long, froysa, shuffle, runsjø, survival, cornhole) with light/dark-aware values.

```dart
final Color jyly = context.gameColors.jyly;
final Color cornholeAccent = context.gameColors.cornholeAccent;
final Color selected =
    context.gameColors.colorForKey(round.gameKey ?? 'stormputt');
```

Use `gameTypeFromKey(String)` (from `lib/models/game.dart`) when you need to map database keys (e.g., `shuffle03`) to the correct enum before calling `context.gameColors.colorFor(type)`.
`context.gameColors` also surfaces semantic helpers like `cornholeAccent` and `roundHighlight` to keep cornhole layouts and scoreboard highlights on-brand without guessing colors.

## Typography (`AppTextTheme` / `AppText`)

Text tokens live in `AppTextTheme`:

- `heading1` – biggest title
- `heading2` – section titles
- `body` – default copy
- `bodySmall` – secondary copy, metadata
- `label` – tiny inline labels, stats

The preferred API is the `AppText` widget (`lib/design_system/app_text.dart`):

```dart
AppText.heading2(
  'Stormputt',
  context: context,
  textAlign: TextAlign.center,
);

AppText.body(
  'Practice focused short putting sessions.',
  context: context,
  maxLines: 2,
);

AppText.label(
  'Personal Best',
  context: context,
  color: context.appColors.textMuted,
);
```

`AppText` automatically:

- Pulls the right base `TextStyle` from `context.appText`
- Clamps text scaling to 1.0–1.3× using `MediaQuery.textScalerOf(context)`
- Accepts overrides (`color`, `fontWeight`, `textAlign`, `maxLines`, `overflow`)

Use raw `context.appText.heading2` only when you truly need a `TextStyle` (e.g., applying the style to widget APIs that require it).

## Spacing (`VerticalGap`, `HorizontalGap`, `AppSpacingTheme`)

Spacing tokens come from `AppSpacingTheme.standard()` (see `lib/design_system/app_spacing_theme.dart`). The extension exposes both gap widgets and raw numbers:

| Token               | Value (px) | Primary usage                          | Gap alias                                     |
| ------------------- | ---------- | -------------------------------------- | --------------------------------------------- |
| `verticalXs`        | 4          | Micro spacing                          | `VerticalGap.tiny` / `HorizontalGap.tiny`     |
| `verticalSm`        | 8          | Tight separation                       | `VerticalGap.small` / `HorizontalGap.small`   |
| `verticalMd`        | 16         | Default block spacing                  | `VerticalGap.medium` / `HorizontalGap.medium` |
| `verticalLg`        | 24         | Section spacing                        | `VerticalGap.large` / `HorizontalGap.large`   |
| `verticalXl`        | 32         | Page-level spacing                     | `VerticalGap.xLarge` / `HorizontalGap.xLarge` |
| `verticalXxl`       | 40         | Hero spacing / breathing room          | use `VerticalGap.custom(40)` or numeric       |
| `animationDuration` | 200 ms     | Standard enter/exit + micro animations | tie to `context.appSpacing.animationDuration` |

Prefer the const gap widgets so spacing stays semantic and tree-shakable. When a widget API requires a double (e.g., `SliverGridDelegate`), read the value from `context.appSpacing`.

```dart
Column(
  crossAxisAlignment: CrossAxisAlignment.start,
  children: [
    AppText.heading2('Stormputt', context: context),
    const VerticalGap.small(),
    AppText.body(
      'Practice focused short putting sessions.',
      context: context,
    ),
    const VerticalGap.large(),
    Row(
      children: const [
        Icon(Icons.schedule),
        HorizontalGap.small(),
        // ...
      ],
    ),
  ],
);
```

When you truly need a custom double, use `context.appSpacing.verticalMd` (or its siblings) or `VerticalGap.custom(value)` / `HorizontalGap.custom(value)` so the intent stays clear.

Legacy `SizedBox` constants (`k10Space`, etc.) are deprecated-replace them with gap widgets or `context.appSpacing`.

## Dimensions & Responsiveness (`AppDimensionsTheme` / `context.appDimensions`)

Spacing tokens cover general rhythm, while `AppDimensionsTheme` (see `lib/design_system/app_dimensions_theme.dart`) captures structural radii and paddings that repeat across the app. It reads the active `FlutterView` (via `View.of(context)`) so values can scale slightly on tablets without opt-in work.

| Token                      | Purpose / Example Usage                                 |
| -------------------------- | ------------------------------------------------------- |
| `radiusButton`             | Rounded corners for `AppButton`, chips, compact inputs  |
| `radiusCard`               | General card/container rounding                         |
| `radiusSheet`              | Modal/bottom-sheet top corners                          |
| `paddingPage`              | Outer page padding for scroll views & scaffolds         |
| `paddingCard`              | Default inner padding for cards and surfaced containers |
| `paddingButton`            | Filled/outlined button paddings                         |
| `paddingButtonCompact`     | Compact padding for dense rows of actions (toolbars)    |
| `paddingButtonText`        | Text-button padding                                     |
| `paddingButtonTextCompact` | Compact padding for text-style buttons                  |
| `buttonHeight`             | Minimum height for standard buttons                     |
| `buttonHeightCompact`      | Minimum height for compact buttons                      |

Reach them with `context.appDimensions` the same way you use colors/text:

```dart
Padding(
  padding: context.appDimensions.paddingPage,
  child: Card(
    shape: RoundedRectangleBorder(
      borderRadius:
          BorderRadius.circular(context.appDimensions.radiusCard),
    ),
    child: Padding(
      padding: context.appDimensions.paddingCard,
      child: const AppText.body('Hello dimens!'),
    ),
  ),
);
```

### FlutterView helpers

`lib/design_system/app_view_extensions.dart` adds a `FlutterView` extension with:

- `logicalWidth` / `logicalHeight` and safe-area variants (`logicalWidthSA`, `logicalHeightSA`)
- Breakpoints: `isSmallSmartphone`, `isRegularSmartphoneOrLess`, `isSmallTabletOrLess`, `isRegularTabletOrLess`

Use them through `View.of(context)` (or the shortcut `context.appView`) when building responsive layouts or deriving new tokens:

```dart
final view = context.appView;
final isWide = !view.isSmallTabletOrLess;
final inset = isWide ? context.appSpacing.verticalLg : context.appSpacing.verticalMd;
```

Prefer these helpers over `MediaQuery.sizeOf(context)` for sizing/breakpoints so safe-area math stays centralized. Example migration: change `MediaQuery.sizeOf(context).width * 0.8` to `context.appView.logicalWidth * 0.8` (or `logicalWidthSA` when you need safe-area width).

Prefer these helpers over ad-hoc `MediaQuery` math so breakpoint logic stays centralized.

## Buttons & Interactive Elements

- `AppButton` variants:
  - `primary` – canonical CTA (`ctaPrimary` background).
  - `secondary` – supportive filled action (`secondary` background).
  - `ghost` – low-emphasis filled button using `surfaceMuted`.
  - `outlined` – neutral/secondary actions using an outline.
  - `text` – low-emphasis inline actions.
  - `destructive` – dangerous actions (`error` background).
- Size:
  - Default buttons use `size: AppButtonSize.regular` (48 px min height).
  - Use `size: AppButtonSize.compact` for dense rows of actions (e.g., TD tools toolbars); it trims padding/height while keeping the same text style and radius.
- Button shape/padding flow through `context.appDimensions.radiusButton`, `paddingButton`, and `paddingButtonText`, so tuning those tokens updates every variant.
- All constructors accept `isLoading`, `disabled`, optional `icon`, and optional `width` if you need to clamp the button inside narrow layouts. Passing `disabled: true` or `onPressed: null` prevents taps, and `isLoading: true` both disables the button and swaps the label for a spinner.
- Example:
  ```dart
  SizedBox(
    width: double.infinity,
    child: AppButton.primary(
      label: 'Start round',
      onPressed: canStart ? _startRound : null,
      isLoading: isSaving,
      icon: Icons.play_arrow,
    ),
  );
  ```
- Legacy helpers like `DefaultSmallButton`/`DefaultSmallLoadingButton` are deprecated; migrate call sites to the appropriate `AppButton` variant instead.
- Other Flutter buttons (e.g., icon buttons, toggle buttons) inherit their styling from `lib/theme/widgets/*.dart`. These widgets already use `context.appColors` / `context.appText`. When customizing them, respect the color tokens in those files (e.g., input borders use `appColors.secondary` when focused).
- Inputs (see `theme/widgets/input_decoration.dart`) use `appColors.surface` for fill, `appColors.secondary` for focus outlines, and `appText` for label styles. Use `TextField`/`TextFormField` without overriding these colors unless there’s a business need.

### Material widgets with DS sub-themes

Many Material widgets ship with DS-aware sub-themes in `lib/theme/widgets` (e.g., `toggle_buttons_theme.dart`, `chip_theme.dart`, `input_decoration.dart`). Those themes already set text styles and state colors using DS tokens. When building the widget tree, don’t wrap the labels in `AppText` or override colors, because that will block the themed state colors (selected/disabled/hover). For example, use plain `Text` inside `ToggleButtons` so the `selectedColor` from the theme can apply:

```dart
ToggleButtons(
  isSelected: periods.map((p) => p['value'] == selectedPeriod).toList(),
  onPressed: (idx) => onChanged(periods[idx]['value']!),
  children: periods
      .map((p) => Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 18),
            child: Text(p['label']!),
          ))
      .toList(),
);
```

If you need a different weight/size for a themed Material widget, adjust the relevant sub-theme file found in theme/widgets instead of introducing `AppText` or other styling in the leaf widget.

## Theming & Dark Mode

- `buildAppTheme(Brightness brightness, FlutterView view)` (in `lib/theme/theme.dart`) wires:
  - Google Fonts typography
  - `AppColorsTheme.light()` / `.dark()`
  - `AppTextTheme.fromTextTheme(...)`
  - `AppSpacingTheme.standard()`
  - `AppDimensionsTheme.main(view)`
  - All widget sub-themes (`inputDecorationTheme`, `snackBarTheme`, etc.)
- main.dart wires both theme and darkTheme, and ThemeMode can be driven by the OS or user settings (via SettingsProvider).
- When you consume colors/typography/spacing semantically, dark mode “just works.” Avoid hardcoding white/black or other absolute colors that would break dark mode contrast.

## Usage Guidelines & Migration Rules

**Do**

- Use `context.appColors`, `context.appText`, and `context.appSpacing`.
- Use `AppText.*` instead of raw `Text` for standard copy.
- Use `VerticalGap` / `HorizontalGap` for layout spacing.
- Use `context.appDimensions` for page padding, card radii, and button padding.
- Use `AppButton` for primary CTAs; lean on themed widgets (`ToggleButtons`, `InputDecorationTheme`, etc.) when building new screens.
- Respect text scaling and accessibility-don’t block `MediaQuery.textScalerOf(context)` by wrapping text in `FittedBox` or similar unless necessary.

**Don’t**

- Introduce new usages of `lib/constants/constants.dart` for colors or `TextStyle`s.
- Hardcode hex colors or `Colors.white/black` in widgets (unless the DS explicitly demands it for brand-specific assets).
- Create one-off `TextStyle` instances for “typical” text. Use `AppText` or `context.appText`.
- Rely on arbitrary `SizedBox(height: 13)` for spacing-snap to the DS scale.

**Migration**

- New code MUST use the DS by default.
- When touching legacy screens, migrate them toward `context.appColors` / `AppText` instead of adding more legacy constants.
- Codemods are progressively removing old patterns (color constants, raw `TextStyle`, manual gaps); don’t reintroduce those smells.

## Feature Examples

- **Game dashboards (Stormputt, Jyly, Cornhole).** Use `AppText.heading2` for card titles, `AppText.body` for stats, `context.appColors.surface` for cards, and `success/error` tokens for hit/miss badges.
- **Auth/Onboarding.** Use `AppButton.primary` for actions, `VerticalGap.large()` to separate form sections, `AppText.bodySmall` for helper text, and rely on input theme defaults.
- **Admin / Settings.** Compose toggles and list tiles with DS colors (`context.appColors.surface` backgrounds, `textPrimary` copy) so dark mode stays readable.

## Working With AI (Codex / ChatGPT)

When prompting AI tools to generate or refactor dgputt UI, remind them:

- Use `context.appColors.<token>` instead of hard-coded colors.
- Render user-visible text with `AppText.*` unless there’s a compelling reason to use raw `Text`.
- Use `VerticalGap` / `HorizontalGap` for layout spacing and `AppSpacingTheme` values for animation timings.
- Prefer `AppButton` and other DS-driven widgets for actions/input.
- Avoid referencing legacy constants or creating new styling one-offs.

Following this guide keeps the app cohesive, accessible, and ready for future theming changes with minimal effort.

## Migration checklist

- Replace raw `Text` + manual `TextStyle` with the right `AppText.heading1/heading2/body/bodySmall/label` constructor (or `context.appText` only when an API needs a `TextStyle` instance).
- Replace `SizedBox` spacing (and helpers like `k10Space`) with `VerticalGap` / `HorizontalGap` or numeric tokens from `context.appSpacing`.
- Replace legacy color constants and direct `Colors.*` usage with the semantic tokens on `context.appColors` or `context.gameColors`.
- Replace ad-hoc buttons (`ElevatedButton`, legacy helpers) with the correct `AppButton` variant (`primary`, `secondary`, `ghost`, `outlined`, `text`, `destructive`) and remove hand-rolled styles.
- Replace `MediaQuery.sizeOf(context).width` calculations with `context.appView.logicalWidth` (or `logicalWidthSA`) so sizing uses DS view helpers.
- Swap hard-coded card/page paddings or corner radii for the semantic values on `context.appDimensions` (and lean on `View.of(context)` helpers if you need breakpoints).
- When finishing a refactor, confirm that everything on the screen now reads from `context.appColors`, `context.appText`, `context.appSpacing`, and `context.appDimensions` so dark mode, typography, spacing, and radii stay consistent.
