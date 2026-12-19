import 'package:dgputt/components/games/summary/cornhole_day_standings_card.dart';
import 'package:dgputt/design_system/app_colors_theme.dart';
import 'package:dgputt/design_system/app_dimensions_theme.dart';
import 'package:dgputt/design_system/app_spacing_theme.dart';
import 'package:dgputt/design_system/app_text_theme.dart';
import 'package:dgputt/services/data/cornhole_day_service.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Future<void> pumpCard(
    WidgetTester tester,
    List<CornholeStandingRow> rows,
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
          body: SingleChildScrollView(
            child: CornholeDayStandingsCard(rows: rows),
          ),
        ),
      ),
    );
    await tester.pump();
  }

  testWidgets('shows a line per opponent and totals the day', (tester) async {
    await pumpCard(tester, const [
      CornholeStandingRow(
        name: 'Casual Chris',
        record: CornholeDayRecord(wins: 2, losses: 1),
      ),
      CornholeStandingRow(
        name: 'Steady Sam',
        record: CornholeDayRecord(wins: 0, losses: 2),
        current: true,
      ),
    ]);

    expect(find.text('TODAY'), findsOneWidget);
    expect(find.text('Casual Chris'), findsOneWidget);
    expect(find.text('2–1'), findsOneWidget);
    expect(find.text('Steady Sam'), findsOneWidget);
    expect(find.text('0–2'), findsOneWidget);
    // 2-1 and 0-2 across the day.
    expect(find.text('ALL MATCHES'), findsOneWidget);
    expect(find.text('2–3'), findsOneWidget);
  });

  testWidgets('marks the opponent just played', (tester) async {
    await pumpCard(tester, const [
      CornholeStandingRow(
        name: 'Casual Chris',
        record: CornholeDayRecord(wins: 1, losses: 0),
      ),
      CornholeStandingRow(
        name: 'Steady Sam',
        record: CornholeDayRecord(wins: 1, losses: 1),
        current: true,
      ),
    ]);

    expect(find.byIcon(Icons.play_arrow), findsOneWidget);
    final marked = tester.widget<Text>(
      find.descendant(
        of: find.ancestor(
          of: find.text('Steady Sam'),
          matching: find.byType(Row),
        ),
        matching: find.text('Steady Sam'),
      ),
    );
    expect(marked.style?.fontWeight, FontWeight.bold);
  });

  testWidgets('drops an opponent not played today', (tester) async {
    await pumpCard(tester, const [
      CornholeStandingRow(
        name: 'Casual Chris',
        record: CornholeDayRecord(wins: 1, losses: 1),
      ),
      CornholeStandingRow(name: 'Touring Taylor', record: CornholeDayRecord()),
    ]);

    expect(find.text('Casual Chris'), findsOneWidget);
    expect(find.text('Touring Taylor'), findsNothing);
  });
}
