import 'package:dgputt/components/games/share/badge_share_card.dart';
import 'package:dgputt/design_system/app_colors_theme.dart';
import 'package:dgputt/design_system/app_dimensions_theme.dart';
import 'package:dgputt/design_system/app_spacing_theme.dart';
import 'package:dgputt/design_system/app_text_theme.dart';
import 'package:dgputt/models/badge_progress.dart';
import 'package:dgputt/models/game_identity.dart';
import 'package:dgputt/services/data/badge_service.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  PlayerBadge badge({int value = 30}) => PlayerBadge(
    label: 'Twenty',
    unit: BadgeUnit.rounds,
    game: GameIdentity.twenty,
    progress: BadgeProgress.on(const [10, 50, 100, 200, 500], value),
  );

  Future<void> pumpCard(
    WidgetTester tester, {
    PlayerBadge? data,
    String? flag,
  }) async {
    final base = ThemeData(brightness: Brightness.dark);
    final theme = base.copyWith(
      extensions: <ThemeExtension<dynamic>>[
        AppColorsTheme.dark(),
        AppTextTheme.fromTextTheme(base.textTheme),
        AppSpacingTheme.standard(),
        AppDimensionsTheme.main(tester.view),
      ],
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: theme,
        home: Scaffold(
          body: BadgeShareCard(
            badge: data ?? badge(),
            date: DateTime(2026, 8, 12),
            flag: flag,
          ),
        ),
      ),
    );
    await tester.pump();
  }

  testWidgets('draws the badge over the shell every card wears', (
    tester,
  ) async {
    await pumpCard(tester, flag: '🇳🇴');

    expect(find.text('Twenty'), findsOneWidget);
    expect(find.text('level 1'), findsOneWidget);
    expect(find.text('30'), findsOneWidget);
    expect(find.text('ROUNDS'), findsOneWidget);

    // The generic border: brand mark, flag, handle and date.
    expect(find.text('@dgputt'), findsOneWidget);
    expect(find.text('12 Aug 2026'), findsOneWidget);
    expect(find.text('🇳🇴'), findsOneWidget);
    expect(
      find.image(const AssetImage('assets/images/dgp_logo.png')),
      findsOneWidget,
    );
  });

  testWidgets('drops the flag when the player has set no country', (
    tester,
  ) async {
    await pumpCard(tester);

    expect(find.text('@dgputt'), findsOneWidget);
    expect(find.text('🇳🇴'), findsNothing);
  });

  testWidgets('the card is fixed, so the viewer theme cannot reach it', (
    tester,
  ) async {
    // Pumped in dark, but the shell locks the palette: the card's own surface
    // stays the light one the export is designed against.
    await pumpCard(tester, data: badge(value: 500));

    expect(find.text('level 5 · mastered'), findsOneWidget);
    final texts = tester.widgetList<Text>(find.text('Twenty'));
    expect(texts.first.style!.color, AppColorsTheme.light().textPrimary);
  });
}
