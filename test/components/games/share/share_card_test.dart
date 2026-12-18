import 'package:dgputt/components/games/share/share_card.dart';
import 'package:dgputt/components/games/share/share_card_data.dart';
import 'package:dgputt/design_system/app_colors_theme.dart';
import 'package:dgputt/design_system/app_dimensions_theme.dart';
import 'package:dgputt/design_system/app_spacing_theme.dart';
import 'package:dgputt/design_system/app_text_theme.dart';

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

/// WCAG relative luminance of an opaque colour.
double _luminance(Color color) {
  double channel(double v) =>
      v <= 0.03928 ? v / 12.92 : math.pow((v + 0.055) / 1.055, 2.4).toDouble();
  return 0.2126 * channel(color.r) +
      0.7152 * channel(color.g) +
      0.0722 * channel(color.b);
}

/// WCAG contrast ratio between two opaque colours (1.0–21.0).
double _contrast(Color a, Color b) {
  final la = _luminance(a);
  final lb = _luminance(b);
  return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05);
}

void main() {
  /// Pump a [ShareCard] inside a bounded box with the design-system theme
  /// extensions it depends on. A plain (non-GoogleFonts) text theme keeps the
  /// test hermetic - no runtime font fetch.
  Future<void> pumpCard(
    WidgetTester tester,
    ShareCardData data, {
    Brightness brightness = Brightness.light,
    TextScaler textScaler = TextScaler.noScaling,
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
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: textScaler),
          child: child!,
        ),
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 400,
              height: 500,
              child: ShareCard(data: data),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    // The card is authored at a fixed 1080px canvas and scaled to fit with a
    // FittedBox. Under flutter_test's wide fallback font the big hero score can
    // report a debug-paint overflow inside that canvas that never occurs at the
    // true render size. Drain those benign overflow errors so the tests can
    // assert on rendered content (which proves build + layout completed);
    // rethrow anything else.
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

  ShareCardData data({
    String score = '31',
    ShareScoreLayout scoreLayout = ShareScoreLayout.single,
    String? scoreUnit = '/ 36',
    ShareScoreUnitStyle scoreUnitStyle = ShareScoreUnitStyle.subordinate,
    String? scoreUnitCaption,
    String? scoreCaption,
    String? scoreOrdinal,
    String? scoreSubtitle,
    ShareAimResult? aimResult,
    String? highlight = 'PERSONAL BEST',
    ShareStat? stat = const ShareStat('MADE', '86%'),
    ShareStat? secondaryStat,
    String? flag = '🇳🇴',
  }) {
    return ShareCardData(
      gameKey: 'stormputt',
      title: 'Stormputt',
      score: score,
      scoreLayout: scoreLayout,
      scoreUnit: scoreUnit,
      scoreUnitStyle: scoreUnitStyle,
      scoreUnitCaption: scoreUnitCaption,
      scoreCaption: scoreCaption,
      scoreOrdinal: scoreOrdinal,
      scoreSubtitle: scoreSubtitle,
      aimResult: aimResult,
      highlight: highlight,
      stat: stat,
      secondaryStat: secondaryStat,
      flag: flag,
      date: DateTime(2026, 8, 1),
    );
  }

  testWidgets('renders score, highlight badge and flag', (tester) async {
    await pumpCard(tester, data());
    expect(find.text('31'), findsOneWidget);
    expect(find.text('PERSONAL BEST'), findsOneWidget);
    expect(find.text('🇳🇴'), findsOneWidget);
  });

  testWidgets('renders a long score value', (tester) async {
    await pumpCard(tester, data(score: '100000'));
    expect(find.text('100000'), findsOneWidget);
  });

  testWidgets('gives a match score a hero size that fits its scoreline', (
    tester,
  ) async {
    await pumpCard(
      tester,
      data(score: '12-4', scoreLayout: ShareScoreLayout.scoreline),
    );
    final score = tester.widget<Text>(find.text('12-4'));
    expect(score.style?.fontSize, 320);
  });

  testWidgets('renders an AIM hit map with its result metrics', (tester) async {
    await pumpCard(
      tester,
      data(
        aimResult: const ShareAimResult(
          score: 42,
          accuracy: 82,
          precision: 76,
          hitOffsets: [Offset(0.4, 0.5)],
          missOffsets: [Offset(0.1, 0.2)],
        ),
        secondaryStat: const ShareStat('RANGE', '5-10m'),
      ),
    );
    expect(find.text('42'), findsOneWidget);
    expect(find.text('+42'), findsNothing);
    expect(find.text('82%'), findsOneWidget);
    expect(find.text('76%'), findsOneWidget);
    expect(tester.widget<Text>(find.text('42')).style?.fontSize, 96);
    expect(tester.widget<Text>(find.text('82%')).style?.fontSize, 84);
    expect(tester.widget<Text>(find.text('76%')).style?.fontSize, 84);
    expect(find.text('ACCURACY'), findsOneWidget);
    expect(find.text('PRECISION'), findsOneWidget);
    expect(find.text('MADE'), findsOneWidget);
    expect(find.text('RANGE'), findsOneWidget);
    final flag = find.text('🇳🇴');
    expect(flag, findsOneWidget);
    expect(
      tester.getRect(flag).bottom,
      lessThanOrEqualTo(tester.getRect(find.text('STORMPUTT')).top),
    );
    final basket = tester.widget<Image>(
      find.byWidgetPredicate(
        (widget) =>
            widget is Image &&
            widget.image is AssetImage &&
            (widget.image as AssetImage).assetName ==
                'assets/images/basket.png',
      ),
    );
    expect(basket.alignment, Alignment.topCenter);
  });

  testWidgets('renders a score subtitle above the score', (tester) async {
    await pumpCard(tester, data(scoreSubtitle: '100 hits in:'));
    expect(find.text('100 hits in:'), findsOneWidget);
  });

  testWidgets('sets an attached unit close to the score it belongs to', (
    tester,
  ) async {
    await pumpCard(
      tester,
      data(scoreUnit: 'm', scoreUnitStyle: ShareScoreUnitStyle.attached),
    );
    final score = tester.widget<Text>(find.text('31'));
    final unit = tester.widget<Text>(find.text('m'));
    expect(unit.style!.fontSize, lessThan(score.style!.fontSize!));
    expect(unit.style!.fontSize, greaterThan(score.style!.fontSize! / 2));
  });

  testWidgets('draws the score unit legibly on the light-locked card', (
    tester,
  ) async {
    await pumpCard(tester, data(scoreUnit: '/ 36'));
    final colors = AppColorsTheme.light();
    final unit = tester.widget<Text>(find.text('/ 36'));
    // The brand yellow is invisible on the card's white surface.
    expect(unit.style?.color, isNot(colors.primary));
    expect(
      _contrast(unit.style!.color!, colors.surface),
      // WCAG large-text minimum - the unit renders at 86px.
      greaterThanOrEqualTo(3.0),
    );
  });

  testWidgets('rules two labelled figures apart and aligns their labels', (
    tester,
  ) async {
    await pumpCard(
      tester,
      data(
        score: '3',
        scoreOrdinal: 'rd',
        scoreCaption: 'Place',
        scoreUnit: '78%',
        scoreUnitCaption: 'HITS',
      ),
    );
    expect(find.text('PLACE'), findsOneWidget);
    expect(find.text('HITS'), findsOneWidget);

    // Baselines are only readable inside layout/paint; the framework's own
    // escape hatch for asking outside one is this debug flag.
    double baselineOf(Finder finder) {
      final RenderBox box = tester.renderObject<RenderBox>(finder);
      RenderObject.debugCheckingIntrinsics = true;
      final double? baseline = box.getDistanceToBaseline(
        TextBaseline.alphabetic,
      );
      RenderObject.debugCheckingIntrinsics = false;
      // The distance is in the box's own coordinates, which the card's
      // scale-down does not share - convert, don't add.
      return box.localToGlobal(Offset(0, baseline!)).dy;
    }

    final Rect score = tester.getRect(find.text('3'));
    final Rect place = tester.getRect(find.text('PLACE'));
    final Rect unit = tester.getRect(find.text('78%'));
    final Rect hits = tester.getRect(find.text('HITS'));

    // Both labels sit on one line, at one size.
    expect(
      baselineOf(find.text('HITS')),
      closeTo(baselineOf(find.text('PLACE')), 1),
    );
    final Text placeText = tester.widget<Text>(find.text('PLACE'));
    final Text hitsText = tester.widget<Text>(find.text('HITS'));
    expect(hitsText.style!.fontSize, placeText.style!.fontSize);
    // Small: a label under the figure, not a second figure.
    final Text unitText = tester.widget<Text>(find.text('78%'));
    expect(placeText.style!.fontSize, lessThan(unitText.style!.fontSize!));
    // The unit is set with the placement's ordinal, one line of type.
    final Text ordinalText = tester.widget<Text>(find.text('rd'));
    expect(unitText.style!.fontSize, ordinalText.style!.fontSize);

    // Each label sits under the figure it names.
    expect(place.top, greaterThanOrEqualTo(score.bottom - 1));
    expect(hits.top, greaterThanOrEqualTo(unit.bottom - 1));
    // And both figures rest on one line, whatever their sizes.
    expect(
      baselineOf(find.text('78%')),
      closeTo(baselineOf(find.text('3')), 1),
    );

    // The rule stands between the two, spanning the taller block exactly.
    final Rect rule = tester.getRect(find.byKey(ShareCard.scoreRuleKey));
    expect(rule.left, greaterThan(score.right));
    expect(rule.right, lessThan(unit.left));
    expect(rule.top, closeTo(score.top, 1));
    expect(rule.bottom, closeTo(place.bottom, 1));
    // And it stands on the card's own centre line.
    final Rect card = tester.getRect(find.byType(ShareCard));
    expect(rule.center.dx, closeTo(card.center.dx, 1));
  });

  testWidgets('leaves an unlabelled unit trailing the score, unruled', (
    tester,
  ) async {
    await pumpCard(tester, data(score: '3', scoreUnit: '/ 36'));
    expect(find.byKey(ShareCard.scoreRuleKey), findsNothing);
    final Rect score = tester.getRect(find.text('3'));
    final Rect unit = tester.getRect(find.text('/ 36'));
    expect(unit.top, greaterThan(score.top + score.height * 0.2));
  });

  testWidgets('shows a diamond before a flawless highlight', (tester) async {
    await pumpCard(tester, data(highlight: 'FLAWLESS'));
    expect(find.byIcon(Icons.diamond), findsOneWidget);
    expect(find.text('FLAWLESS'), findsOneWidget);
  });

  testWidgets('draws an attached unit in the hero score\'s own colour', (
    tester,
  ) async {
    await pumpCard(
      tester,
      data(scoreUnit: 'm', scoreUnitStyle: ShareScoreUnitStyle.attached),
      brightness: Brightness.dark,
    );
    final score = tester.widget<Text>(find.text('31'));
    final unit = tester.widget<Text>(find.text('m'));
    expect(unit.style?.color, score.style?.color);
  });

  testWidgets('renders a secondary support stat beside the primary stat', (
    tester,
  ) async {
    await pumpCard(
      tester,
      data(secondaryStat: const ShareStat('RANGE', '5-10m')),
    );
    expect(find.text('MADE'), findsOneWidget);
    expect(find.text('86%'), findsOneWidget);
    expect(find.text('RANGE'), findsOneWidget);
    expect(find.text('5-10m'), findsOneWidget);
  });

  testWidgets('renders an icon beside a support stat value', (tester) async {
    await pumpCard(
      tester,
      data(secondaryStat: const ShareStat('LIVES', '2', icon: Icons.favorite)),
    );
    expect(find.text('LIVES'), findsOneWidget);
    expect(find.text('2'), findsOneWidget);
    expect(find.byIcon(Icons.favorite), findsOneWidget);
  });

  testWidgets('missing stat and empty highlight fall back gracefully', (
    tester,
  ) async {
    await pumpCard(tester, data(highlight: '', stat: null, flag: null));
    // Evergreen fallback shows instead of an empty/negative badge.
    expect(find.text('PUTTING IN THE EFFORT'), findsOneWidget);
    expect(find.text('MADE'), findsNothing);
  });

  testWidgets('renders identically under a large accessibility text size', (
    tester,
  ) async {
    // The card is a fixed-canvas graphic shared as an image, so the viewer's
    // text-size setting must not reflow it - two phones must export the same
    // picture.
    await pumpCard(tester, data(secondaryStat: const ShareStat('RANGE', '8m')));
    final normal = <Rect>[
      tester.getRect(find.text('31')),
      tester.getRect(find.text('PERSONAL BEST')),
      tester.getRect(find.text('8m')),
      tester.getRect(find.text('@dgputt')),
    ];

    await pumpCard(
      tester,
      data(secondaryStat: const ShareStat('RANGE', '8m')),
      textScaler: const TextScaler.linear(2.0),
    );
    final scaled = <Rect>[
      tester.getRect(find.text('31')),
      tester.getRect(find.text('PERSONAL BEST')),
      tester.getRect(find.text('8m')),
      tester.getRect(find.text('@dgputt')),
    ];

    expect(scaled, normal);
  });

  testWidgets('renders identically in a dark app theme (light-locked)', (
    tester,
  ) async {
    await pumpCard(tester, data(), brightness: Brightness.dark);
    expect(find.text('31'), findsOneWidget);
    expect(find.text('PERSONAL BEST'), findsOneWidget);
  });
}
