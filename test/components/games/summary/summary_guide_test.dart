import 'package:dgputt/components/games/summary/summary_guide.dart';
import 'package:dgputt/design_system/app_colors_theme.dart';
import 'package:dgputt/design_system/app_dimensions_theme.dart';
import 'package:dgputt/design_system/app_spacing_theme.dart';
import 'package:dgputt/design_system/app_text_theme.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('the guide content', () {
    test('every summary screen has one', () {
      for (final kind in SummaryGuideKind.values) {
        expect(
          SummaryGuide.entriesFor(kind),
          isNotEmpty,
          reason: kind.toString(),
        );
      }
    });

    test('each ends by pointing at Progress for the long view', () {
      for (final kind in SummaryGuideKind.values) {
        final last = SummaryGuide.entriesFor(kind).last;
        expect(last.body, contains('Progress'), reason: kind.toString());
      }
    });

    test('only the guide mentions Progress - once, at the end', () {
      for (final kind in SummaryGuideKind.values) {
        final entries = SummaryGuide.entriesFor(kind);
        final mentions = entries
            .where((e) => e.body.contains('Progress'))
            .length;
        expect(mentions, 1, reason: kind.toString());
      }
    });

    test('the range guide explains all three verdict colours', () {
      final bodies = SummaryGuide.entriesFor(SummaryGuideKind.range)
          .map((e) => '${e.title} ${e.body}')
          .join(' ');
      for (final colour in ['Green', 'Blue', 'Orange', 'Yellow']) {
        expect(bodies, contains(colour));
      }
    });

    test('cornhole explains the odds bar and the form symbols', () {
      final bodies = SummaryGuide.entriesFor(SummaryGuideKind.cornhole)
          .map((e) => '${e.title} ${e.body}')
          .join(' ');
      expect(bodies, contains('odds'));
      expect(bodies, contains('flame'));
      expect(bodies, contains('snowflake'));
    });

    test('aim explains accuracy, precision and the hit map', () {
      final bodies = SummaryGuide.entriesFor(SummaryGuideKind.aim)
          .map((e) => '${e.title} ${e.body}')
          .join(' ');
      expect(bodies, contains('Accuracy'));
      expect(bodies, contains('precision'));
      expect(bodies, contains('Green dots'));
      expect(bodies, contains('crosshair'));
    });
  });

  testWidgets('renders every entry with its own glyph', (tester) async {
    final base = ThemeData(brightness: Brightness.light);
    final theme = base.copyWith(
      extensions: <ThemeExtension<dynamic>>[
        AppColorsTheme.light(),
        AppTextTheme.fromTextTheme(base.textTheme),
        AppSpacingTheme.standard(),
        AppDimensionsTheme.main(tester.view),
      ],
    );
    final entries = SummaryGuide.entriesFor(SummaryGuideKind.cornhole);

    await tester.pumpWidget(
      MaterialApp(
        theme: theme,
        home: Scaffold(
          body: SingleChildScrollView(
            child: SummaryGuideContent(
              entries: entries,
              gameColor: const Color(0xFF778DA5),
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    for (final entry in entries) {
      expect(find.text(entry.title), findsOneWidget, reason: entry.title);
      final icon = entry.icon;
      if (icon != null) {
        expect(find.byIcon(icon), findsWidgets, reason: entry.title);
      }
    }
  });
}
