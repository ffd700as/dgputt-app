import 'package:dgputt/components/games/summary/aim_insight_card.dart';
import 'package:dgputt/design_system/app_colors_theme.dart';
import 'package:dgputt/design_system/app_dimensions_theme.dart';
import 'package:dgputt/design_system/app_spacing_theme.dart';
import 'package:dgputt/design_system/app_text_theme.dart';
import 'package:dgputt/services/data/aim_insight_service.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Future<void> pumpCard(WidgetTester tester, AimInsight insight) async {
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
          body: SingleChildScrollView(child: AimInsightCard(insight: insight)),
        ),
      ),
    );
    await tester.pump();
  }

  testWidgets('shows the claim and its reading, and nothing else', (
    tester,
  ) async {
    await pumpCard(
      tester,
      const AimInsight(
        type: AimInsightType.biasLeft,
        headline: 'Leaning left',
        detail: 'Your putts centred left of your aim point.',
      ),
    );

    expect(find.byIcon(Icons.arrow_back), findsOneWidget);
    expect(find.text('LEANING LEFT'), findsOneWidget);
    expect(
      find.text('Your putts centred left of your aim point.'),
      findsOneWidget,
    );
    // How to read the card lives under the app bar's info button, not on the
    // card - see SummaryGuide.
    expect(find.textContaining('Progress'), findsNothing);
  });

  testWidgets('each insight type carries its own glyph', (tester) async {
    const cases = {
      AimInsightType.biasHigh: Icons.arrow_upward,
      AimInsightType.spreadHorizontal: Icons.swap_horiz,
      AimInsightType.precisionUp: Icons.trending_up,
      AimInsightType.balanced: Icons.check_circle_outline,
    };
    for (final MapEntry(key: type, value: icon) in cases.entries) {
      await pumpCard(
        tester,
        AimInsight(type: type, headline: 'Headline', detail: 'Detail.'),
      );
      expect(find.byIcon(icon), findsOneWidget, reason: '$type');
    }
  });
}
