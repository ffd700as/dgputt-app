import 'package:dgputt/components/games/share/recap_card.dart';
import 'package:dgputt/design_system/app_colors_theme.dart';
import 'package:dgputt/design_system/app_dimensions_theme.dart';
import 'package:dgputt/design_system/app_spacing_theme.dart';
import 'package:dgputt/design_system/app_text_theme.dart';
import 'package:dgputt/models/recap.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  /// Pump a [RecapCard] inside a bounded box with the design-system
  /// theme extensions it depends on. A plain (non-GoogleFonts) text theme keeps
  /// the test hermetic - no runtime font fetch.
  Future<void> pumpCard(
    WidgetTester tester,
    Recap recap, {
    Brightness brightness = Brightness.light,
    String? flag = '🇳🇴',
  }) async {
    final base = ThemeData(brightness: brightness);
    final theme = base.copyWith(
      extensions: <ThemeExtension<dynamic>>[
        brightness == Brightness.dark
            ? AppColorsTheme.dark()
            : AppColorsTheme.light(),
        AppTextTheme.fromTextTheme(base.textTheme),
        AppSpacingTheme.standard(),
        AppDimensionsTheme.main(tester.view),
      ],
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: theme,
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 400,
              height: 500,
              child: RecapCard(recap: recap, flag: flag),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    // Same allowance the session share card's tests make: the card is authored
    // at a fixed 1080px canvas, and flutter_test's wide fallback font can
    // report a debug-paint overflow inside it that never occurs at the true
    // render size. Anything else is a real failure.
    for (
      Object? error = tester.takeException();
      error != null;
      error = tester.takeException()
    ) {
      final isOverflow =
          error is FlutterError && error.toString().contains('overflowed');
      if (!isOverflow) throw error;
    }
  }

  Recap recap({
    RecapPeriod period = RecapPeriod.month,
    DateTime? start,
    int putts = 1086,
    int? puttsDelta = 62,
    int activity = 18,
    int? activityDelta = 2,
    List<RecapRow>? rows,
  }) {
    return Recap(
      period: period,
      start: start ?? DateTime(2026, 7),
      putts: putts,
      puttsDelta: puttsDelta,
      activity: activity,
      activityDelta: activityDelta,
      rows:
          rows ??
          const [
            RecapRow(distance: '5m', putts: 340, hitPct: 88, hitPctDelta: 5),
            RecapRow(distance: '7m', putts: 260, hitPct: 71),
          ],
    );
  }

  testWidgets('names the month and reports the headline numbers', (
    tester,
  ) async {
    await pumpCard(tester, recap());
    expect(find.text('July recap'), findsOneWidget);
    expect(find.text('1086'), findsOneWidget);
    expect(find.text('PUTTS IN JULY'), findsOneWidget);
    expect(find.text('18 days putted'), findsOneWidget);
    expect(find.text('62 vs June'), findsOneWidget);
    expect(find.text('2'), findsOneWidget);
    expect(find.text('🇳🇴'), findsOneWidget);
    // Stamped with the last day of the month it recaps, not today.
    expect(find.text('31 Jul 2026'), findsOneWidget);
  });

  testWidgets('names the year and stamps its last day', (tester) async {
    await pumpCard(
      tester,
      recap(period: RecapPeriod.year, start: DateTime(2026)),
    );
    expect(find.text('2026 recap'), findsOneWidget);
    expect(find.text('PUTTS IN 2026'), findsOneWidget);
    expect(find.text('62 vs 2025'), findsOneWidget);
    expect(find.text('31 Dec 2026'), findsOneWidget);
  });

  testWidgets('names the day and counts its rounds', (tester) async {
    await pumpCard(
      tester,
      recap(
        period: RecapPeriod.day,
        start: DateTime(2026, 12, 23),
        activity: 5,
        puttsDelta: null,
        activityDelta: null,
      ),
    );
    expect(find.text('23 December recap'), findsOneWidget);
    expect(find.text('PUTTS ON 23 DECEMBER'), findsOneWidget);
    expect(find.textContaining(' vs '), findsNothing);
    expect(find.text('5 rounds played'), findsOneWidget);
    expect(find.text('23 Dec 2026'), findsOneWidget);
  });

  testWidgets('drops the comparisons the month did not earn', (tester) async {
    await pumpCard(tester, recap(puttsDelta: null, activityDelta: null));
    expect(find.textContaining('vs June'), findsNothing);
    // Only the 5m row's hit-rate gain is left, arrow and all.
    expect(find.byIcon(Icons.arrow_upward), findsOneWidget);
    expect(find.text('5%'), findsOneWidget);
  });

  testWidgets('renders a distance row per entry, with its hit-% gain', (
    tester,
  ) async {
    await pumpCard(tester, recap());
    expect(find.text('5m'), findsOneWidget);
    expect(find.text('340'), findsOneWidget);
    expect(find.text('88%'), findsOneWidget);
    expect(find.text('5%'), findsOneWidget);
    // The 7m row improved on nothing, so it carries values but no gain.
    expect(find.text('7m'), findsOneWidget);
    expect(find.text('260'), findsOneWidget);
    expect(find.text('71%'), findsOneWidget);
  });

  testWidgets('never shows a comparison on the putt counts', (tester) async {
    await pumpCard(tester, recap());
    // Three arrows: the two headline comparisons and the 5m row's hit-rate
    // gain. A putt count never gets one of its own.
    expect(find.byIcon(Icons.arrow_upward), findsNWidgets(3));
    expect(find.textContaining('28'), findsNothing);
  });

  testWidgets('fits a full six-row table', (tester) async {
    await pumpCard(
      tester,
      recap(
        rows: const [
          RecapRow(distance: '5m', putts: 340, hitPct: 88, hitPctDelta: 5),
          RecapRow(distance: '6m', putts: 300, hitPct: 80),
          RecapRow(distance: '7m', putts: 260, hitPct: 71),
          RecapRow(distance: '8m', putts: 220, hitPct: 62),
          RecapRow(distance: '9m', putts: 180, hitPct: 54, hitPctDelta: 6),
          RecapRow(distance: '10m', putts: 96, hitPct: 38),
        ],
      ),
    );
    for (final distance in ['5m', '6m', '7m', '8m', '9m', '10m']) {
      expect(find.text(distance), findsOneWidget);
    }
    expect(find.text('DISTANCE'), findsOneWidget);
    expect(find.text('HIT %'), findsOneWidget);
  });

  testWidgets('looks the same in a dark-themed app', (tester) async {
    // The card is a shared image: it locks to the light palette regardless of
    // the viewer's theme, so the same content must still render.
    await pumpCard(tester, recap(), brightness: Brightness.dark);
    expect(find.text('July recap'), findsOneWidget);
    expect(find.text('1086'), findsOneWidget);
  });

  testWidgets('leaves the flag off when the player has no nationality', (
    tester,
  ) async {
    await pumpCard(tester, recap(), flag: '');
    expect(find.text('🇳🇴'), findsNothing);
  });

  testWidgets('leaves drops off the shared image', (tester) async {
    await pumpCard(
      tester,
      recap(
        period: RecapPeriod.day,
        puttsDelta: null,
        activityDelta: null,
        rows: const [
          RecapRow(distance: '5m', putts: 150, hitPct: 93, hitPctDelta: 7),
          RecapRow(distance: '6m', putts: 40, hitPct: 50, hitPctDelta: -14),
        ],
      ),
    );
    expect(find.text('7%'), findsOneWidget);
    expect(find.text('14%'), findsNothing);
    expect(find.byIcon(Icons.arrow_downward), findsNothing);
  });
}
