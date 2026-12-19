import 'package:dgputt/components/games/game_summary_panel.dart';
import 'package:dgputt/design_system/app_colors_theme.dart';
import 'package:dgputt/design_system/app_dimensions_theme.dart';
import 'package:dgputt/design_system/app_spacing_theme.dart';
import 'package:dgputt/design_system/app_text_theme.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  /// Pump a [GameSummaryPanel] with the design-system theme extensions it
  /// depends on. A plain (non-GoogleFonts) text theme keeps the test hermetic.
  Future<void> pumpPanel(
    WidgetTester tester, {
    VoidCallback? onSaveAndShare,
    VoidCallback? onSaveAndPlayAgain,
    bool isLoading = false,
    VoidCallback? onSave,
    VoidCallback? onGoBack,
    Widget? header,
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
          body: GameSummaryPanel(
            isLoading: isLoading,
            onSave: onSave ?? () {},
            onGoBack: onGoBack ?? () {},
            onSaveAndShare: onSaveAndShare,
            onSaveAndPlayAgain: onSaveAndPlayAgain,
            header: header,
            summaryContent: const Text('summary'),
          ),
        ),
      ),
    );
    await tester.pump();
  }

  testWidgets('hides the optional actions when no callback is given', (
    tester,
  ) async {
    await pumpPanel(tester);
    expect(find.text('Save & Finish'), findsOneWidget);
    expect(find.text('Go Back'), findsOneWidget);
    expect(find.text('Save & Share'), findsNothing);
    expect(find.text('Save & Play Again'), findsNothing);
  });

  testWidgets('shows Save & Play Again and reports taps', (tester) async {
    var played = 0;
    await pumpPanel(tester, onSaveAndPlayAgain: () => played++);
    await tester.tap(find.text('Save & Play Again'));
    await tester.pump();
    expect(played, 1);
  });

  testWidgets('Save & Play Again is inert while a save is in progress', (
    tester,
  ) async {
    var played = 0;
    await pumpPanel(
      tester,
      isLoading: true,
      onSaveAndPlayAgain: () => played++,
    );
    await tester.tap(find.text('Save & Play Again'));
    await tester.pump();
    expect(played, 0);
  });

  testWidgets('leads with play again, then finish, then share', (tester) async {
    await pumpPanel(tester, onSaveAndShare: () {}, onSaveAndPlayAgain: () {});
    final playAgain = tester.getRect(find.text('Save & Play Again')).top;
    final finish = tester.getRect(find.text('Save & Finish')).top;
    final share = tester.getRect(find.text('Save & Share')).top;
    final goBack = tester.getRect(find.text('Go Back')).top;
    expect(playAgain, lessThan(finish));
    expect(finish, lessThan(share));
    expect(share, lessThan(goBack));
  });

  testWidgets('omits the header entirely when none is given', (tester) async {
    await pumpPanel(tester);
    expect(find.text('header'), findsNothing);
  });

  testWidgets('pins the header above the scrollable summary content', (
    tester,
  ) async {
    await pumpPanel(
      tester,
      header: Container(color: Colors.blue, child: const Text('header')),
    );

    expect(find.text('header'), findsOneWidget);
    final headerTop = tester.getTopLeft(find.text('header')).dy;
    final summaryTop = tester.getTopLeft(find.text('summary')).dy;
    expect(headerTop, lessThan(summaryTop));
  });

  testWidgets(
    'trims the gap below a header instead of reopening the page padding',
    (tester) async {
      await pumpPanel(
        tester,
        header: const SizedBox(height: 40, child: Text('header')),
      );
      final headerBottom = tester.getBottomLeft(find.text('header')).dy;
      final summaryTopWithHeader = tester.getTopLeft(find.text('summary')).dy;
      final gapWithHeader = summaryTopWithHeader - headerBottom;

      await pumpPanel(tester);
      final summaryTopWithoutHeader = tester
          .getTopLeft(find.text('summary'))
          .dy;

      // A header closes the top page-padding gap down to a token-sized
      // minimum rather than leaving the full page inset underneath it.
      expect(gapWithHeader, lessThan(summaryTopWithoutHeader));
    },
  );
}
