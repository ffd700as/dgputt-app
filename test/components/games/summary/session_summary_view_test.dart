import 'package:dgputt/components/games/summary/session_summary_view.dart';
import 'package:dgputt/design_system/app_colors_theme.dart';
import 'package:dgputt/design_system/app_dimensions_theme.dart';
import 'package:dgputt/design_system/app_spacing_theme.dart';
import 'package:dgputt/design_system/app_text_theme.dart';
import 'package:dgputt/services/data/normal_range_service.dart';
import 'package:dgputt/services/data/round_summary_service.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const range = NormalRange(low: 24, high: 30, expected: 27.1);

  RoundBox box(
    String label,
    int hits, {
    NormalRange? normal = const NormalRange(low: 3, high: 6, expected: 4.5),
  }) => RoundBox(
    label: label,
    hits: hits,
    putts: 6,
    normal: normal,
    judgedOnPutts: false,
  );

  RoundSummary summary({
    NormalRange? normal = range,
    DailyPuttGoal? dailyGoal = const DailyPuttGoal(putts: 142, goal: 150),
    int rounds = 23,
    int baselineRounds = 20,
    bool spreadUncalibrated = false,
    List<RoundBox>? boxes,
  }) => RoundSummary(
    normal: normal,
    baselineRounds: baselineRounds,
    spreadUncalibrated: spreadUncalibrated,
    stripTitle: 'By distance',
    lowerIsBetter: false,
    boxes:
        boxes ??
        [
          box('5m', 6),
          box('6m', 5),
          box('7m', 5),
          box('8m', 4),
          box('9m', 4),
          box('10m', 3),
        ],
    level: RoundSummaryService.levelFor(rounds),
    dailyGoal: dailyGoal,
  );

  Future<void> pumpSummary(
    WidgetTester tester,
    RoundSummary data, {
    String? highlight,
    String Function(int)? formatScore,
    AppColorsTheme? colors,
  }) async {
    final appColors = colors ?? AppColorsTheme.light();
    final base = ThemeData(brightness: Brightness.light);
    final theme = base.copyWith(
      extensions: <ThemeExtension<dynamic>>[
        appColors,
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
            child: SessionSummaryView(
              summary: data,
              score: 27,
              gameKey: 'stormputt',
              highlight: highlight,
              formatScore: formatScore,
            ),
          ),
        ),
      ),
    );
    await tester.pump();
  }

  testWidgets('names where the score sits in the range, as one plain row', (
    tester,
  ) async {
    // score=27 in [24, 30] sits in the middle third of the band.
    await pumpSummary(tester, summary());

    expect(
      find.text('In the middle of your usual range 24–30'),
      findsOneWidget,
    );
    // No title, no BEST/NORMAL boxes, no "best" figure at all.
    expect(find.text('COMPARED WITH THIS MONTH'), findsNothing);
    expect(find.text('BEST'), findsNothing);
    expect(find.text('NORMAL'), findsNothing);
    expect(find.text('31'), findsNothing);
    // The game name is in the app bar (and on the hero above this view), so
    // it's never repeated here - only the level row names the game.
    expect(find.text('Stormputt'), findsNothing);

    // A light tint of the same colour the text and icon use sits behind the
    // row - the same pairing the distance tiles below use.
    final rowContainer = tester.widget<Container>(
      find.ancestor(
        of: find.text('In the middle of your usual range 24–30'),
        matching: find.byType(Container),
      ),
    );
    final textColor = tester
        .widget<Text>(find.text('In the middle of your usual range 24–30'))
        .style!
        .color!;
    expect(
      (rowContainer.decoration as BoxDecoration).color,
      textColor.withValues(alpha: 0.12),
    );
  });

  testWidgets(
    'drops the strip entirely for a game with nothing to break down',
    (tester) async {
      await pumpSummary(tester, summary(boxes: const []));

      // No heading, no tiles - not an empty strip with a title over it.
      expect(find.text('BY DISTANCE'), findsNothing);
      expect(find.byType(AspectRatio), findsNothing);
      // The rest of the summary is untouched.
      expect(find.textContaining('your usual range'), findsOneWidget);
      expect(find.text('Stormputt level 1'), findsOneWidget);
    },
  );

  testWidgets('renders the band in the unit the game shows, not scores in', (
    tester,
  ) async {
    // Survival bands over ladder rungs but reads out distances.
    const ladder = ['4m', '5m', '6m', '7m', '8m', '9m', '10m', '11m'];
    await pumpSummary(
      tester,
      summary(normal: const NormalRange(low: 24, high: 30, expected: 27.1)),
      formatScore: (score) => score < ladder.length
          ? ladder[score]
          : '${ladder.last} + '
                '${score - ladder.length + 1}',
    );

    // 24 and 30 both run past the ladder, so both read as overflow.
    expect(
      find.text('In the middle of your usual range 11m + 17–11m + 23'),
      findsOneWidget,
    );
    // The raw rung numbers must not leak through.
    expect(find.textContaining('range 24–30'), findsNothing);
  });

  testWidgets('warns while the band is centred on very little', (tester) async {
    await pumpSummary(tester, summary(baselineRounds: 1));
    expect(
      find.text('Based on 1 earlier round - still settling'),
      findsOneWidget,
    );

    await pumpSummary(tester, summary(baselineRounds: 2));
    expect(
      find.text('Based on 2 earlier rounds - still settling'),
      findsOneWidget,
    );

    // The verdict is still shown - a thin centre is a caveat, not a blocker.
    expect(find.textContaining('your usual range'), findsOneWidget);
  });

  testWidgets('drops the warning once the baseline settles', (tester) async {
    await pumpSummary(tester, summary(baselineRounds: 3));
    expect(find.textContaining('still settling'), findsNothing);
  });

  testWidgets('names every position across and outside the range', (
    tester,
  ) async {
    // score=27, band width determines the third.
    await pumpSummary(
      tester,
      summary(normal: const NormalRange(low: 25, high: 26, expected: 25.5)),
    );
    expect(find.text('Above your usual range 25–26'), findsOneWidget);

    await pumpSummary(
      tester,
      summary(normal: const NormalRange(low: 28, high: 34, expected: 31.2)),
    );
    expect(find.text('Below your usual range 28–34'), findsOneWidget);

    await pumpSummary(
      tester,
      summary(normal: const NormalRange(low: 24, high: 36, expected: 27)),
    );
    expect(find.text('Lower end of your usual range 24–36'), findsOneWidget);

    await pumpSummary(
      tester,
      summary(normal: const NormalRange(low: 15, high: 27, expected: 21)),
    );
    expect(find.text('Upper end of your usual range 15–27'), findsOneWidget);
  });

  testWidgets(
    'a personal achievement replaces the range row with a black-on-yellow badge',
    (tester) async {
      await pumpSummary(tester, summary(), highlight: 'PERSONAL BEST');

      expect(find.text('PERSONAL BEST'), findsOneWidget);
      expect(
        find.text('In the middle of your usual range 24–30'),
        findsNothing,
      );

      final container = tester.widget<Container>(
        find.ancestor(
          of: find.text('PERSONAL BEST'),
          matching: find.byType(Container),
        ),
      );
      final colors = AppColorsTheme.light();
      expect((container.decoration as BoxDecoration).color, colors.primary);
      // `onPrimary`, not `textPrimary`: the two are the same colour in the
      // light theme, so asserting the latter would pass while the badge went
      // unreadable in dark mode. See the dark-theme case below.
      expect(
        tester.widget<Text>(find.text('PERSONAL BEST')).style!.color,
        colors.onPrimary,
      );
    },
  );

  testWidgets(
    'the achievement badge stays legible on the brand yellow in dark',
    (tester) async {
      final dark = AppColorsTheme.dark();
      await pumpSummary(
        tester,
        summary(),
        highlight: 'PERSONAL BEST',
        colors: dark,
      );

      final container = tester.widget<Container>(
        find.ancestor(
          of: find.text('PERSONAL BEST'),
          matching: find.byType(Container),
        ),
      );
      expect((container.decoration as BoxDecoration).color, dark.primary);
      // The badge is brand yellow in both themes, so its content has to be the
      // colour meant to sit on the brand - the theme's own text colour turns
      // near-white here and disappears.
      final textColor = tester
          .widget<Text>(find.text('PERSONAL BEST'))
          .style!
          .color;
      expect(textColor, dark.onPrimary);
      expect(textColor, isNot(dark.textPrimary));
    },
  );

  testWidgets(
    'an achievement badge outranks even the not-enough-history state',
    (tester) async {
      await pumpSummary(
        tester,
        summary(normal: null, rounds: 2),
        highlight: 'FLAWLESS',
      );

      expect(find.text('FLAWLESS'), findsOneWidget);
      // Distinct from the level-progress caption's own "more rounds" text.
      expect(
        find.textContaining('we can show how this one compares'),
        findsNothing,
      );
    },
  );

  testWidgets(
    'a non-achievement highlight (milestone, average, fallback) leaves the range row alone',
    (tester) async {
      for (final highlight in [
        'Stormputt ROUND #100',
        'ABOVE MY AVERAGE',
        'PUTTING IN THE EFFORT',
      ]) {
        await pumpSummary(tester, summary(), highlight: highlight);
        expect(find.text(highlight), findsNothing);
        expect(
          find.text('In the middle of your usual range 24–30'),
          findsOneWidget,
        );
      }
    },
  );

  testWidgets('asks for more rounds before it can compare', (tester) async {
    await pumpSummary(tester, summary(normal: null, rounds: 2));

    expect(
      find.text('Play a round or two and we can show how this one compares.'),
      findsOneWidget,
    );
    expect(find.text('BEST'), findsNothing);
  });

  testWidgets('does not promise a band the game will never have', (
    tester,
  ) async {
    await pumpSummary(tester, summary(normal: null, spreadUncalibrated: true));

    expect(
      find.text('This game does not have a normal range yet.'),
      findsOneWidget,
    );
    // Playing more will not produce one, so it must not say otherwise.
    expect(find.textContaining('Play a round or two'), findsNothing);
  });

  testWidgets('shows every distance and stars a perfect set', (tester) async {
    await pumpSummary(tester, summary());

    for (final label in ['5m', '6m', '7m', '8m', '9m', '10m']) {
      expect(find.text(label), findsOneWidget);
    }
    for (final percent in ['100%', '83%', '67%', '50%']) {
      expect(find.text(percent), findsWidgets);
    }
    expect(find.text('6/6'), findsOneWidget);
    expect(find.text('3/6'), findsOneWidget);
    expect(find.byIcon(Icons.star), findsOneWidget);

    // The distance label sits above its box, and the box is square with the
    // star stacked above the fraction rather than overlapping it.
    final labelTop = tester.getTopLeft(find.text('5m')).dy;
    final box = tester.getRect(
      find.ancestor(of: find.text('6/6'), matching: find.byType(AspectRatio)),
    );
    expect(labelTop, lessThan(box.top));
    expect(box.width, closeTo(box.height, 0.5));

    final starRect = tester.getRect(find.byIcon(Icons.star));
    final fractionRect = tester.getRect(find.text('6/6'));
    expect(starRect.bottom, lessThanOrEqualTo(fractionRect.top));

    // The fraction sits at the same spot inside its box whether or not the
    // set was perfect - the star floats above without shifting it down.
    final perfectBox = box; // 5m, "6/6", starred
    final perfectOffset = fractionRect.center.dy - perfectBox.top;
    final plainBox = tester.getRect(
      find.ancestor(of: find.text('3/6'), matching: find.byType(AspectRatio)),
    );
    final plainFraction = tester.getRect(find.text('3/6'));
    final plainOffset = plainFraction.center.dy - plainBox.top;
    expect(perfectOffset, closeTo(plainOffset, 0.5));
  });

  testWidgets('tracks the daily goal and the game level', (tester) async {
    await pumpSummary(tester, summary());

    expect(find.text('Putts today'), findsOneWidget);
    expect(find.text('142/150'), findsOneWidget);
    expect(find.text('Stormputt level 1'), findsOneWidget);
    expect(find.text('23/50'), findsOneWidget);
    expect(find.text('Progress towards next level'), findsOneWidget);
  });

  testWidgets(
    'golds the level bar and names the milestone on the exact round that levels up',
    (tester) async {
      // 50 rounds is level 2's threshold - this round is the one that hit it.
      await pumpSummary(tester, summary(rounds: 50, dailyGoal: null));

      expect(find.text('Stormputt level 2'), findsOneWidget);
      expect(find.text('50 rounds played'), findsOneWidget);
      expect(find.byIcon(Icons.emoji_events), findsOneWidget);

      final colors = AppColorsTheme.light();
      final bar = tester.widget<LinearProgressIndicator>(
        find.byType(LinearProgressIndicator),
      );
      expect(bar.value, 1);
      expect(bar.color, colors.primary);
    },
  );

  testWidgets(
    'the round after leveling up shows ordinary progress, not the gold bar',
    (tester) async {
      await pumpSummary(tester, summary(rounds: 51, dailyGoal: null));

      expect(find.text('Progress towards next level'), findsOneWidget);
      expect(find.text('51 rounds played'), findsNothing);
      expect(find.byIcon(Icons.emoji_events), findsNothing);

      final bar = tester.widget<LinearProgressIndicator>(
        find.byType(LinearProgressIndicator),
      );
      expect(bar.value, lessThan(1));
    },
  );

  testWidgets('drops the daily row when no goal is set', (tester) async {
    await pumpSummary(tester, summary(dailyGoal: null));

    expect(find.text('Putts today'), findsNothing);
    expect(find.text('Stormputt level 1'), findsOneWidget);
  });
}
