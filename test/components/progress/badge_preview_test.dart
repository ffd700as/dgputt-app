import 'dart:io' show File, Platform;

import 'package:dgputt/components/games/share/badge_share_card.dart';
import 'package:dgputt/components/games/summary/summary_section.dart';
import 'package:dgputt/components/progress/badge_detail_dialog.dart';
import 'package:dgputt/components/progress/badge_tile.dart';
import 'package:dgputt/design_system/app_colors_theme.dart';
import 'package:dgputt/design_system/app_dimensions_theme.dart';
import 'package:dgputt/design_system/app_spacing_theme.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_text_theme.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/models/badge_progress.dart';
import 'package:dgputt/models/game_identity.dart';
import 'package:dgputt/services/data/badge_service.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart' show FontLoader, rootBundle;
import 'package:flutter_test/flutter_test.dart';

/// Rendered looks at the badges page and its detail dialog, for reviewing the
/// design without a device.
///
/// Skipped in the ordinary run: these are pictures to look at, not assertions
/// to defend, and they render differently on other machines. Regenerate with
///
///   BADGE_PREVIEW=1 flutter test --update-goldens \
///     test/components/progress/badge_preview_test.dart
///
/// then open the four PNGs beside this file.
final bool _enabled = Platform.environment['BADGE_PREVIEW'] == '1';

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    // Real glyphs instead of the test binding's boxes: the bundled Roboto for
    // text, Flutter's own icon font for the game glyphs.
    await (FontLoader('Roboto')
          ..addFont(rootBundle.load('assets/fonts/Roboto-Regular.ttf'))
          ..addFont(rootBundle.load('assets/fonts/Roboto-Bold.ttf')))
        .load();
    await (FontLoader(
      'MaterialIcons',
    )..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'))).load();
    // The Mac's own emojis; elsewhere the flag is drawn as a box.
    final emoji = File('/System/Library/Fonts/Apple Color Emoji.ttc');
    if (_enabled && emoji.existsSync()) {
      await (FontLoader('Emoji')..addFont(
            emoji.readAsBytes().then((bytes) => bytes.buffer.asByteData()),
          ))
          .load();
    }
  });

  const rounds = [
    ('Stormputt', GameIdentity.stormputt, 68),
    ('Twenty', GameIdentity.twenty, 640),
    ('Fifty', GameIdentity.fifty, 22),
    ('Hundred', GameIdentity.hundred, 9),
    ('Survival', GameIdentity.survival, 0),
    ('Runsjø', GameIdentity.runsjo, 0),
    ('Frøysa', GameIdentity.froysa, 18),
    ('Shuffle', GameIdentity.shuffle, 6),
    ('Jyly', GameIdentity.jyly, 25000),
  ];

  // Bundled font: google_fonts cannot fetch in a test, and its fallback draws
  // every glyph as a box.
  const family = 'Roboto';
  const text = AppTextTheme(
    heading1: TextStyle(
      fontFamily: family,
      fontSize: 26,
      fontWeight: FontWeight.w700,
    ),
    heading2: TextStyle(
      fontFamily: family,
      fontSize: 20,
      fontWeight: FontWeight.w600,
    ),
    body: TextStyle(
      fontFamily: family,
      fontSize: 16,
      fontWeight: FontWeight.w500,
    ),
    bodySmall: TextStyle(
      fontFamily: family,
      fontSize: 13,
      fontWeight: FontWeight.w500,
    ),
    label: TextStyle(
      fontFamily: family,
      fontSize: 12,
      fontWeight: FontWeight.w500,
    ),
  );

  PlayerBadge career() => PlayerBadge(
    label: 'Total putts',
    unit: BadgeUnit.putts,
    progress: BadgeProgress.on(BadgeService.puttThresholds, 24180),
  );

  Future<void> pumpPage(WidgetTester tester, Brightness brightness) async {
    tester.view.physicalSize = const Size(1170, 2100);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    final colors = brightness == Brightness.dark
        ? AppColorsTheme.dark()
        : AppColorsTheme.light();
    final base = ThemeData(brightness: brightness);
    final theme = base.copyWith(
      scaffoldBackgroundColor: colors.background,
      textTheme: base.textTheme.apply(
        fontFamily: family,
        bodyColor: colors.textPrimary,
        displayColor: colors.textPrimary,
      ),
      extensions: <ThemeExtension<dynamic>>[
        colors,
        AppTextTheme(
          heading1: text.heading1.copyWith(color: colors.textPrimary),
          heading2: text.heading2.copyWith(color: colors.textPrimary),
          body: text.body.copyWith(color: colors.textPrimary),
          bodySmall: text.bodySmall.copyWith(color: colors.textPrimary),
          label: text.label.copyWith(color: colors.textPrimary),
        ),
        AppSpacingTheme.standard(),
        AppDimensionsTheme.main(tester.view),
      ],
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: theme,
        home: Scaffold(
          appBar: AppBar(title: AppText.heading2('Badges')),
          body: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AppText.body('Every putt counts toward something.'),
                const VerticalGap.large(),
                SummarySection(
                  title: 'Career',
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: BadgeTile(badge: career(), size: 128),
                    ),
                  ),
                ),
                const VerticalGap.large(),
                SummarySection(
                  title: 'Games',
                  child: Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: BadgeGrid(
                      badges: [
                        for (final (label, game, played) in rounds)
                          PlayerBadge(
                            label: label,
                            unit: BadgeUnit.rounds,
                            game: game,
                            progress: BadgeProgress.on(const [
                              10,
                              50,
                              100,
                              200,
                              500,
                              1000,
                              2000,
                              5000,
                              10000,
                              25000,
                            ], played),
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('badges page, light', (tester) async {
    await pumpPage(tester, Brightness.light);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('preview_badges_light.png'),
    );
  }, skip: !_enabled);

  testWidgets('badges page, dark', (tester) async {
    await pumpPage(tester, Brightness.dark);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('preview_badges_dark.png'),
    );
  }, skip: !_enabled);

  testWidgets('badge share card', (tester) async {
    tester.view.physicalSize = const Size(1170, 2100);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    final base = ThemeData(brightness: Brightness.light);
    await tester.pumpWidget(
      MaterialApp(
        theme: base.copyWith(
          textTheme: base.textTheme.apply(fontFamily: family),
          extensions: <ThemeExtension<dynamic>>[
            AppColorsTheme.light(),
            AppTextTheme(
              heading1: text.heading1,
              heading2: text.heading2,
              body: text.body,
              bodySmall: text.bodySmall,
              label: text.label,
            ),
            AppSpacingTheme.standard(),
            AppDimensionsTheme.main(tester.view),
          ],
        ),
        home: Scaffold(
          body: DefaultTextStyle(
            // The emoji font is only reachable as a fallback here; the app gets
            // it from the platform.
            style: const TextStyle(fontFamilyFallback: ['Emoji']),
            child: Center(
              child: BadgeShareCard(
                badge: career(),
                date: DateTime(2026, 8, 12),
                flag: '🇳🇴',
              ),
            ),
          ),
        ),
      ),
    );
    await tester.runAsync(
      () => precacheImage(
        const AssetImage('assets/images/dgp_logo.png'),
        tester.element(find.byType(BadgeShareCard)),
      ),
    );
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('preview_badge_share_card.png'),
    );
  }, skip: !_enabled);

  testWidgets('badge detail, in progress and mastered', (tester) async {
    await pumpPage(tester, Brightness.light);
    final context = tester.element(find.byType(BadgeGrid));

    BadgeDetailDialog.show(context, career());
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('preview_badge_detail.png'),
    );
    Navigator.of(context).pop();
    await tester.pumpAndSettle();

    // Jyly, at the top of its ladder.
    BadgeDetailDialog.show(
      context,
      PlayerBadge(
        label: 'Jyly',
        unit: BadgeUnit.rounds,
        game: GameIdentity.jyly,
        progress: BadgeProgress.on(const [
          10,
          50,
          100,
          200,
          500,
          1000,
          2000,
          5000,
          10000,
          25000,
        ], 25000),
      ),
    );
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('preview_badge_mastered.png'),
    );
  }, skip: !_enabled);
}
