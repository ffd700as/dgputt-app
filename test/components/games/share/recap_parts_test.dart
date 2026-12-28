import 'package:dgputt/components/games/share/recap_parts.dart';
import 'package:dgputt/design_system/app_colors_theme.dart';
import 'package:dgputt/design_system/app_dimensions_theme.dart';
import 'package:dgputt/design_system/app_spacing_theme.dart';
import 'package:dgputt/design_system/app_text_theme.dart';
import 'package:dgputt/models/recap.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

/// The recap headline is drawn once and used twice: at the share card's 1080px
/// canvas and, scaled down, in the in-app popup. These guard the thing that
/// makes one widget serve both - that a scaled part is the same part, in the
/// same proportions, and not a second layout that happens to agree today.
void main() {
  final recap = Recap(
    period: RecapPeriod.month,
    start: DateTime(2026, 7),
    putts: 1240,
    activity: 18,
    puttsDelta: 260,
    activityDelta: 4,
    rows: const [
      RecapRow(distance: '7m', putts: 320, hitPct: 62, hitPctDelta: 6),
    ],
  );

  Future<void> pump(WidgetTester tester, List<Widget> parts) async {
    final base = ThemeData(brightness: Brightness.light);
    await tester.pumpWidget(
      MaterialApp(
        theme: base.copyWith(
          extensions: <ThemeExtension<dynamic>>[
            AppColorsTheme.light(),
            AppTextTheme.fromTextTheme(base.textTheme),
            AppSpacingTheme.standard(),
            AppDimensionsTheme.main(tester.view),
          ],
        ),
        home: Scaffold(
          body: Center(
            child: FittedBox(
              child: Column(mainAxisSize: MainAxisSize.min, children: parts),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
  }

  double fontOf(WidgetTester tester, String text) =>
      tester.widget<Text>(find.text(text)).style!.fontSize!;

  testWidgets('says the same thing at either size', (tester) async {
    for (final scale in <double>[1, 24 / RecapType.title]) {
      await pump(tester, [
        RecapTitlePill(recap: recap, scale: scale),
        RecapHeadline(recap: recap, scale: scale),
        RecapActivityPill(recap: recap, scale: scale),
      ]);
      expect(find.text('July recap'), findsOneWidget, reason: 'scale $scale');
      expect(find.text('1240'), findsOneWidget, reason: 'scale $scale');
      expect(
        find.text('PUTTS IN JULY'),
        findsOneWidget,
        reason: 'scale $scale',
      );
      expect(
        find.text('18 days putted'),
        findsOneWidget,
        reason: 'scale $scale',
      );
      expect(find.text('260 vs June'), findsOneWidget, reason: 'scale $scale');
    }
  });

  testWidgets('holds the card\'s proportions when scaled down', (tester) async {
    await pump(tester, [
      RecapTitlePill(recap: recap),
      RecapHeadline(recap: recap),
      RecapActivityPill(recap: recap),
    ]);
    final cardTitle = fontOf(tester, 'July recap');
    final cardPutts = fontOf(tester, '1240');
    final cardLabel = fontOf(tester, 'PUTTS IN JULY');
    final cardDays = fontOf(tester, '18 days putted');
    expect(cardLabel, RecapType.puttsLabel);

    const scale = 24 / RecapType.title;
    await pump(tester, [
      RecapTitlePill(recap: recap, scale: scale),
      RecapHeadline(recap: recap, scale: scale),
      RecapActivityPill(recap: recap, scale: scale),
    ]);
    expect(fontOf(tester, 'July recap'), closeTo(cardTitle * scale, 0.01));
    expect(fontOf(tester, '1240'), closeTo(cardPutts * scale, 0.01));
    expect(fontOf(tester, 'PUTTS IN JULY'), closeTo(cardLabel * scale, 0.01));
    expect(fontOf(tester, '18 days putted'), closeTo(cardDays * scale, 0.01));
  });

  testWidgets('draws a gain up and a drop down, and nothing without a change', (
    tester,
  ) async {
    expect(RecapChange.forHitPct(null), isNull);
    expect(RecapChange.forHitPct(6), isNotNull);

    await pump(tester, [RecapChange.forHitPct(6.4)!]);
    expect(find.text('6%'), findsOneWidget);
    expect(find.byIcon(Icons.arrow_upward), findsOneWidget);

    await pump(tester, [RecapChange.forHitPct(-14.2)!]);
    expect(find.text('14%'), findsOneWidget);
    expect(find.byIcon(Icons.arrow_downward), findsOneWidget);
  });
}
