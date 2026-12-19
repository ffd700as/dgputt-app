import 'package:dgputt/components/progress/badge_disc.dart';
import 'package:dgputt/components/progress/badge_tile.dart';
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
  PlayerBadge badge({
    String label = 'Twenty',
    GameIdentity? game = GameIdentity.twenty,
    BadgeUnit unit = BadgeUnit.rounds,
    List<int>? thresholds,
    int value = 30,
  }) => PlayerBadge(
    label: label,
    unit: unit,
    game: game,
    progress: BadgeProgress.on(
      thresholds ?? const [10, 50, 100, 200, 500],
      value,
    ),
  );

  Future<void> pumpTile(WidgetTester tester, PlayerBadge data) async {
    final base = ThemeData(brightness: Brightness.light);
    final theme = base.copyWith(
      extensions: <ThemeExtension<dynamic>>[
        AppColorsTheme.light(),
        AppTextTheme.fromTextTheme(base.textTheme),
        AppSpacingTheme.standard(),
        AppDimensionsTheme.main(tester.view),
      ],
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: theme,
        home: Scaffold(
          body: Center(child: BadgeTile(badge: data)),
        ),
      ),
    );
    await tester.pump();
  }

  testWidgets('names the game and the level it stands at', (tester) async {
    await pumpTile(tester, badge());

    expect(find.text('Twenty'), findsOneWidget);
    expect(find.text('level 1'), findsOneWidget);
    expect(find.byType(BadgeDisc), findsOneWidget);
  });

  testWidgets('an untouched badge invites rather than reporting', (
    tester,
  ) async {
    await pumpTile(tester, badge(value: 0));

    expect(find.text('not started'), findsOneWidget);
    expect(find.text('level 0'), findsNothing);
  });

  testWidgets('tapping opens the detail, with progress to the next level', (
    tester,
  ) async {
    await pumpTile(tester, badge(value: 30));
    await tester.tap(find.byType(BadgeTile));
    await tester.pumpAndSettle();

    expect(find.text('20 rounds to level 2'), findsOneWidget);
    // The count and the ladder position, side by side.
    expect(find.text('30'), findsOneWidget);
    expect(find.text('ROUNDS'), findsOneWidget);
    expect(find.text(' / 5'), findsOneWidget);

    final bar = tester.widget<LinearProgressIndicator>(
      find.byType(LinearProgressIndicator),
    );
    expect(bar.value, closeTo(0.5, 1e-9));
  });

  testWidgets('the top level says so instead of promising another', (
    tester,
  ) async {
    await pumpTile(tester, badge(value: 500));
    await tester.tap(find.byType(BadgeTile));
    await tester.pumpAndSettle();

    // Once under the tile, once in the dialog it opened.
    expect(
      find.descendant(
        of: find.byType(Dialog),
        matching: find.text('level 5 · mastered'),
      ),
      findsOneWidget,
    );
    expect(find.text('Top level reached'), findsOneWidget);
    expect(find.byIcon(Icons.workspace_premium_rounded), findsOneWidget);

    // The mastered dialog rings itself in the brand colour.
    final dialog = tester.widget<Dialog>(find.byType(Dialog));
    final shape = dialog.shape as RoundedRectangleBorder;
    expect(shape.side.color, BadgeDisc.masteredRingColor);
  });

  testWidgets('an unearned badge cannot be shared', (tester) async {
    // Level 0 is a grey outline, not an achievement - there is nothing to post.
    await pumpTile(tester, badge(value: 4));
    await tester.tap(find.byType(BadgeTile));
    await tester.pumpAndSettle();

    expect(find.text('level 0'), findsWidgets);
    expect(find.byIcon(Icons.ios_share), findsNothing);
    expect(find.byIcon(Icons.close), findsOneWidget);
  });

  testWidgets('the detail offers the share flow, drawn as the badge card', (
    tester,
  ) async {
    await pumpTile(tester, badge(value: 30));
    await tester.tap(find.byType(BadgeTile));
    await tester.pumpAndSettle();

    // Share sits opposite close, at the top of the dialog.
    expect(find.byIcon(Icons.ios_share), findsOneWidget);
    expect(find.byIcon(Icons.close), findsOneWidget);
  });

  testWidgets('the career badge counts putts and carries no game glyph', (
    tester,
  ) async {
    await pumpTile(
      tester,
      badge(
        label: 'Total putts',
        game: null,
        unit: BadgeUnit.putts,
        thresholds: BadgeService.puttThresholds,
        value: 24180,
      ),
    );

    expect(find.text('Total putts'), findsOneWidget);
    expect(find.text('level 6'), findsOneWidget);

    await tester.tap(find.byType(BadgeTile));
    await tester.pumpAndSettle();

    // Grouped with a space, and quoted in putts rather than rounds.
    expect(find.text('24 180'), findsOneWidget);
    expect(find.text('PUTTS'), findsOneWidget);
    expect(find.text('820 putts to level 7'), findsOneWidget);
  });
}
