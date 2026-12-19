import 'package:dgputt/components/games/summary/session_summary_view.dart';
import 'package:dgputt/design_system/app_colors_theme.dart';
import 'package:dgputt/design_system/app_dimensions_theme.dart';
import 'package:dgputt/design_system/app_spacing_theme.dart';
import 'package:dgputt/design_system/app_text_theme.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const gameColor = Color(0xFF778DA5);

  Future<void> pumpHero(
    WidgetTester tester, {
    int score = 27,
    int putts = 36,
  }) async {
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
          body: SessionSummaryHero(
            value: score,
            outOf: putts,
            hits: score,
            putts: putts,
            gameKey: 'stormputt',
            gameColor: gameColor,
          ),
        ),
      ),
    );
    await tester.pump();
  }

  testWidgets('leads with the game icon, the score and the hit rate', (
    tester,
  ) async {
    await pumpHero(tester);

    expect(find.byIcon(Icons.thunderstorm), findsOneWidget);
    expect(find.text('SESSION COMPLETE'), findsOneWidget);
    // "% made" is its own line below the score, not folded into it.
    expect(find.text('75% made'), findsOneWidget);
    final scoreTop = tester.getTopLeft(find.textContaining('27')).dy;
    final percentTop = tester.getTopLeft(find.text('75% made')).dy;
    expect(percentTop, greaterThan(scoreTop));
    // Redundant with the score itself.
    expect(find.textContaining('27 of 36 putts made'), findsNothing);
  });

  testWidgets('names the distance for the single-distance games', (
    tester,
  ) async {
    final base = ThemeData(brightness: Brightness.light);
    final theme = base.copyWith(
      extensions: <ThemeExtension<dynamic>>[
        AppColorsTheme.light(),
        AppTextTheme.fromTextTheme(base.textTheme),
        AppSpacingTheme.standard(),
        AppDimensionsTheme.main(tester.view),
      ],
    );
    Future<void> pump({String? distance, String? caption}) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: theme,
          home: Scaffold(
            body: SessionSummaryHero(
              value: 14,
              outOf: 20,
              hits: 14,
              putts: 20,
              distanceLabel: distance,
              valueCaption: caption,
              gameKey: 'stormputt',
              gameColor: gameColor,
            ),
          ),
        ),
      );
      await tester.pump();
    }

    await pump(distance: '5m');
    expect(find.text('70% made from 5m'), findsOneWidget);

    // Imperial units come through as-is.
    await pump(distance: '16ft');
    expect(find.text('70% made from 16ft'), findsOneWidget);

    // Hundred keeps its caption and gains the distance.
    await pump(distance: '7m', caption: 'putts for 100 hits');
    expect(find.text('putts for 100 hits · 70% made from 7m'), findsOneWidget);
  });

  testWidgets('leaves the distance off the multi-distance games', (
    tester,
  ) async {
    await pumpHero(tester);
    expect(find.text('75% made'), findsOneWidget);
    expect(find.textContaining('from'), findsNothing);
  });

  testWidgets('states the run, not the rate, for a streak', (tester) async {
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
        home: const Scaffold(
          body: SessionSummaryHero(
            value: 14,
            hits: 14,
            putts: 15,
            valueCaption: 'in a row',
            distanceLabel: '5m',
            showHitRate: false,
            gameKey: 'streak',
            gameColor: gameColor,
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('in a row from 5m'), findsOneWidget);
    // 14 of 15 is just "ended on the one miss", so it is not stated.
    expect(find.textContaining('% made'), findsNothing);
    // No denominator either - a streak is not out of anything.
    expect(find.textContaining('/'), findsNothing);
  });

  testWidgets('shows a distance as the score, with a counter icon', (
    tester,
  ) async {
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
        home: const Scaffold(
          body: SessionSummaryHero(
            value: 9,
            valueText: '13m',
            hits: 21,
            putts: 24,
            valueCaption: '4',
            captionIcon: Icons.circle,
            gameKey: 'survival',
            gameColor: gameColor,
          ),
        ),
      ),
    );
    await tester.pump();

    // The headline is the distance reached, not the index behind it.
    expect(find.text('13m'), findsOneWidget);
    expect(find.text('9'), findsNothing);
    // The counter is the icon plus the number - the mode is not repeated
    // here, the app bar already carries it.
    expect(find.byIcon(Icons.circle), findsOneWidget);
    expect(find.textContaining('4 · 88% made'), findsOneWidget);
    expect(find.textContaining('Survival'), findsNothing);
    expect(find.textContaining('discs'), findsNothing);
  });

  testWidgets('is a flat full-width block tinted like GameAppBar, not a card', (
    tester,
  ) async {
    await pumpHero(tester);

    final container = tester.widget<Container>(
      find.ancestor(
        of: find.byIcon(Icons.thunderstorm),
        matching: find.byType(Container),
      ),
    );

    // Same formula GameAppBar uses for its background - matching it exactly
    // is what makes the hero read as a continuation of the app bar.
    expect(container.color, gameColor.withAlpha(20));
    expect(container.decoration, isNull);

    final size = tester.getSize(find.byType(SessionSummaryHero));
    final screenWidth =
        tester.view.physicalSize.width / tester.view.devicePixelRatio;
    expect(size.width, screenWidth);
  });

  testWidgets('sits flush with the app bar when used as the panel header', (
    tester,
  ) async {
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
          appBar: AppBar(title: const Text('stormputt')),
          body: const Column(
            children: [
              SessionSummaryHero(
                value: 27,
                outOf: 36,
                hits: 27,
                putts: 36,
                gameKey: 'stormputt',
                gameColor: gameColor,
              ),
              Expanded(child: SizedBox()),
            ],
          ),
        ),
      ),
    );
    await tester.pump();

    final appBarBottom = tester.getBottomLeft(find.byType(AppBar)).dy;
    final heroTop = tester.getTopLeft(find.byType(SessionSummaryHero)).dy;
    final heroLeft = tester.getTopLeft(find.byType(SessionSummaryHero)).dx;

    expect(heroTop, appBarBottom);
    expect(heroLeft, 0);
  });
}
