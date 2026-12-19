import 'package:dgputt/components/games/summary/cornhole_match_card.dart';
import 'package:dgputt/design_system/app_colors_theme.dart';
import 'package:dgputt/design_system/app_dimensions_theme.dart';
import 'package:dgputt/design_system/app_spacing_theme.dart';
import 'package:dgputt/design_system/app_text_theme.dart';
import 'package:dgputt/services/data/cornhole_match_service.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  CornholeMatchInsight insight({
    bool won = true,
    double winProbability = 0.68,
    OpponentForm form = OpponentForm.steady,
  }) => CornholeMatchInsight(
    won: won,
    playerScore: won ? 11 : 6,
    opponentScore: won ? 6 : 11,
    opponentName: 'Sam',
    winProbability: winProbability,
    baselineMeasured: true,
    playerRate: 0.68,
    opponentSkillRate: 0.62,
    opponentMatchRate: 0.78,
    opponentForm: form,
  );

  Future<void> pumpCard(
    WidgetTester tester,
    CornholeMatchInsight matchInsight,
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
            child: CornholeMatchCard(insight: matchInsight),
          ),
        ),
      ),
    );
    await tester.pump();
  }

  testWidgets('leads with the verdict and states the odds both ways', (
    tester,
  ) async {
    await pumpCard(tester, insight());

    expect(find.byIcon(Icons.emoji_events), findsOneWidget);
    expect(find.text('Never in doubt'), findsOneWidget);
    expect(find.text('YOU 68%'), findsOneWidget);
    expect(find.text('SAM 32%'), findsOneWidget);
    expect(find.text('You win this matchup 68 of 100 times'), findsOneWidget);
  });

  testWidgets('a loss trades the trophy for the verdict colour language', (
    tester,
  ) async {
    await pumpCard(tester, insight(won: false, winProbability: 0.3));

    expect(find.byIcon(Icons.emoji_events), findsNothing);
    expect(find.text('Sam is at another level. For now'), findsOneWidget);
  });

  testWidgets('opponent form gets a line only when it strayed', (tester) async {
    await pumpCard(tester, insight());
    expect(find.textContaining('ran hot'), findsNothing);

    await pumpCard(tester, insight(form: OpponentForm.hot));
    expect(find.byIcon(Icons.local_fire_department), findsOneWidget);
    expect(find.textContaining('ran hot'), findsOneWidget);
  });

  testWidgets('makes its claim without explaining itself', (tester) async {
    // How to read the card lives under the app bar's info button, not on the
    // card - see SummaryGuide.
    await pumpCard(tester, insight());
    expect(find.textContaining('Progress'), findsNothing);
  });
}
