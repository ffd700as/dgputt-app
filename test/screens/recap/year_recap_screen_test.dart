import 'dart:async';

import 'package:dgputt/components/games/share/year_recap_card.dart';
import 'package:dgputt/design_system/app_colors_theme.dart';
import 'package:dgputt/design_system/app_dimensions_theme.dart';
import 'package:dgputt/design_system/app_spacing_theme.dart';
import 'package:dgputt/design_system/app_text_theme.dart';
import 'package:dgputt/models/entitlement.dart';
import 'package:dgputt/models/league_season_recap.dart';
import 'package:dgputt/models/recap.dart';
import 'package:dgputt/providers/profile_provider.dart';
import 'package:dgputt/providers/revenuecat_provider.dart';
import 'package:dgputt/providers/setting_provider.dart';
import 'package:dgputt/screens/paywall/subscribe_body.dart';
import 'package:dgputt/screens/recap/year_recap_screen.dart';
import 'package:dgputt/services/data/recap_service.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

const _dst = [
  '4m', '5m', '6m', '7m', '8m', '9m', '10m', '11m', '12m', '13m', '14m', //
  '15m',
];

class _Settings extends ChangeNotifier implements SettingsProvider {
  @override
  List<String> get dst => _dst;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Profile extends ChangeNotifier implements ProfileProvider {
  @override
  String? get country => 'Norway';

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _RevenueCat extends ChangeNotifier implements RevenueCatProvider {
  _RevenueCat(this.entitlement);

  @override
  final Entitlement entitlement;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Totals for a full 2026, better than 2025 at 6m and worse at 9m.
Map<String, dynamic> fullTotals() {
  const monthly = [
    420,
    510,
    680,
    940,
    1120,
    860,
    740,
    1010,
    780,
    620,
    480,
    480,
  ];
  return {
    '2025': {
      'putts': 7430,
      'hits': 4900,
      'rounds': 100,
      'puttsPerDst': [0, 900, 900, 900, 900, 900, 900],
      'hitsPerDst': [0, 790, 657, 585, 549, 513, 405],
      'statsPerGame': {
        'jyly': {'rounds': 30, 'pb': 689},
        'hundred3': {'rounds': 9, 'pb': 131},
        'fifty2': {'rounds': 9, 'pb': 41},
      },
      '1': {
        'putts': 7430,
        for (var day = 1; day <= 31; day++) '$day': {'putts': 10},
      },
    },
    '2026': {
      'putts': 8640,
      'hits': 6134,
      'rounds': 128,
      'puttsPerDst': [400, 1840, 1720, 1650, 1290, 980, 760],
      'hitsPerDst': [380, 1619, 1359, 1155, 787, 510, 342],
      'statsPerGame': {
        'jyly': {'rounds': 41, 'pb': 742},
        'fifty2': {'rounds': 30, 'pb': 44},
        'hundred3': {'rounds': 22, 'pb': 121},
        'stormputt18': {'rounds': 20, 'pb': 60},
      },
      for (final (i, putts) in monthly.indexed)
        '${i + 1}': {
          'putts': putts,
          'hits': putts * (60 + i) ~/ 100,
          for (var day = 1 + i % 3; day <= 28; day += i == 4 ? 1 : 4)
            '$day': {'putts': i == 4 && day == 14 ? 310 : 30},
        },
    },
  };
}

Recap yearRecap(Map<String, dynamic> totals) => const RecapService().buildFor(
  totalUserData: totals,
  dst: _dst,
  date: DateTime(2026),
  period: RecapPeriod.year,
)!;

LeagueSeasonRecap leagueSeason({String league = 'Tuesday Putting League'}) =>
    LeagueSeasonRecap(
      league: league,
      season: '2025/2026',
      place: 3,
      players: 42,
      points: 214,
      events: [
        for (var i = 0; i < 30; i++)
          i % 5 == 3
              ? SeasonEventResult.missed
              : i == 14 || i == 27
              ? SeasonEventResult.won
              : SeasonEventResult.played,
      ],
    );

/// The app's sizes in the bundled font: its own come from google_fonts, which
/// can't load them in a test.
AppTextTheme _text(Color color) {
  TextStyle style(double size, FontWeight weight) => TextStyle(
    fontFamily: 'Roboto',
    fontSize: size,
    fontWeight: weight,
    color: color,
  );
  return AppTextTheme(
    heading1: style(26, FontWeight.w700),
    heading2: style(20, FontWeight.w600),
    body: style(16, FontWeight.w500),
    bodySmall: style(13, FontWeight.w500),
    label: style(12, FontWeight.w500),
  );
}

Widget app(
  WidgetTester tester,
  Widget home, {
  Entitlement entitlement = Entitlement.fullAccess,
  Brightness brightness = Brightness.light,
}) {
  final base = ThemeData(brightness: brightness, fontFamily: 'Roboto');
  final colors = brightness == Brightness.dark
      ? AppColorsTheme.dark()
      : AppColorsTheme.light();
  return MultiProvider(
    providers: [
      ChangeNotifierProvider<SettingsProvider>(create: (_) => _Settings()),
      ChangeNotifierProvider<ProfileProvider>(create: (_) => _Profile()),
      ChangeNotifierProvider<RevenueCatProvider>(
        create: (_) => _RevenueCat(entitlement),
      ),
    ],
    child: MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: base.copyWith(
        extensions: <ThemeExtension<dynamic>>[
          colors,
          _text(colors.textPrimary),
          AppSpacingTheme.standard(),
          AppDimensionsTheme.main(tester.view),
        ],
      ),
      home: home,
    ),
  );
}

/// Real glyphs: the test font's square ones are too wide to say anything about
/// what fits.
Future<void> loadFonts() async {
  TestWidgetsFlutterBinding.ensureInitialized();
  await (FontLoader('Roboto')
        ..addFont(rootBundle.load('assets/fonts/Roboto-Regular.ttf'))
        ..addFont(rootBundle.load('assets/fonts/Roboto-Bold.ttf')))
      .load();
  await (FontLoader(
    'MaterialIcons',
  )..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'))).load();
}

void main() {
  setUpAll(loadFonts);

  void phone(WidgetTester tester, {Size size = const Size(390, 844)}) {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  Future<void> swipe(WidgetTester tester) async {
    await tester.fling(find.byType(PageView), const Offset(-300, 0), 1000);
    await tester.pumpAndSettle();
  }

  testWidgets('swipes through all seven pages', (tester) async {
    phone(tester);
    await tester.pumpWidget(
      app(tester, YearRecapScreen(recap: yearRecap(fullTotals()))),
    );
    await tester.pumpAndSettle();
    expect(find.text('2026 recap'), findsOneWidget);
    expect(find.text('8\u00A0640'), findsOneWidget);
    expect(find.text('1\u00A0210 vs 2025'), findsOneWidget);
    expect(find.text('C1X'), findsOneWidget);
    expect(find.text('hits'), findsNothing);

    await swipe(tester);
    expect(find.text('Month by month'), findsOneWidget);
    expect(find.text('most putts, 1\u00A0120'), findsOneWidget);
    expect(find.text('Hit rate'), findsOneWidget);

    await swipe(tester);
    expect(find.text('Your putting days'), findsOneWidget);
    expect(find.text('biggest day, 14 May'), findsOneWidget);

    await swipe(tester);
    expect(find.text('Your circle 1'), findsOneWidget);
    expect(find.text('C1X'), findsOneWidget);
    expect(find.text('C1 core'), findsOneWidget);
    expect(find.text('C1 edge'), findsOneWidget);
    expect(find.text('90% distance'), findsOneWidget);

    await swipe(tester);
    expect(find.text('Your distances'), findsOneWidget);
    expect(find.text('2025'), findsOneWidget);
    expect(find.text('most improved'), findsOneWidget);
    expect(find.byIcon(Icons.arrow_downward), findsWidgets);

    await swipe(tester);
    expect(find.text('Your games'), findsOneWidget);
    expect(find.text('New personal bests'), findsOneWidget);
    expect(find.text('your top game, 41 rounds'), findsOneWidget);
    expect(find.text('Fifty 6m'), findsOneWidget);
    expect(find.text('Other'), findsOneWidget);

    await swipe(tester);
    expect(find.text('Share my 2026'), findsOneWidget);
    expect(find.text('Longest streak'), findsOneWidget);
    expect(find.byType(SubscribeBody), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('taps go on, or back from the left', (tester) async {
    phone(tester);
    await tester.pumpWidget(
      app(tester, YearRecapScreen(recap: yearRecap(fullTotals()))),
    );
    await tester.pumpAndSettle();
    await tester.tapAt(const Offset(350, 500));
    await tester.pumpAndSettle();
    expect(find.text('Month by month'), findsOneWidget);
    await tester.tapAt(const Offset(30, 500));
    await tester.pumpAndSettle();
    expect(find.text('days putted'), findsOneWidget);
    await tester.tapAt(const Offset(30, 500));
    await tester.pumpAndSettle();
    expect(find.text('days putted'), findsOneWidget);
  });

  testWidgets('status bar icons stand out in light and dark', (tester) async {
    phone(tester);
    for (final (brightness, style) in [
      (Brightness.light, SystemUiOverlayStyle.dark),
      (Brightness.dark, SystemUiOverlayStyle.light),
    ]) {
      await tester.pumpWidget(
        app(
          tester,
          YearRecapScreen(recap: yearRecap(fullTotals())),
          brightness: brightness,
        ),
      );
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<AnnotatedRegion<SystemUiOverlayStyle>>(
              find
                  .descendant(
                    of: find.byType(YearRecapScreen),
                    matching: find.byType(
                      AnnotatedRegion<SystemUiOverlayStyle>,
                    ),
                  )
                  .first,
            )
            .value,
        style,
      );
    }
  });

  group('league seasons', () {
    Future<void> open(
      WidgetTester tester,
      Future<List<LeagueSeasonRecap>> Function(int) load,
    ) async {
      phone(tester);
      await tester.pumpWidget(
        app(
          tester,
          YearRecapScreen(
            recap: yearRecap(fullTotals()),
            loadLeagueSeasons: load,
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('get a page before the last', (tester) async {
      int? asked;
      await open(tester, (year) async {
        asked = year;
        return [leagueSeason()];
      });
      expect(asked, 2026);
      for (var i = 0; i < 6; i++) {
        await swipe(tester);
      }
      expect(find.text('Your league season'), findsOneWidget);
      expect(find.text('3rd'), findsOneWidget);
      expect(find.text('of 42 players'), findsOneWidget);
      expect(find.text('event wins'), findsOneWidget);
      expect(find.text('24 of 30 events'), findsOneWidget);
      await swipe(tester);
      expect(find.text('Share my 2026'), findsOneWidget);
    });

    testWidgets('share the page when there are more', (tester) async {
      await open(
        tester,
        (_) async => [leagueSeason(), leagueSeason(league: 'Winter Series')],
      );
      for (var i = 0; i < 6; i++) {
        await swipe(tester);
      }
      expect(find.text('Your league seasons'), findsOneWidget);
      expect(find.text('Winter Series'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('arriving late leave the player on the last page', (
      tester,
    ) async {
      final loading = Completer<List<LeagueSeasonRecap>>();
      await open(tester, (_) => loading.future);
      for (var i = 0; i < 6; i++) {
        await swipe(tester);
      }
      expect(find.text('Share my 2026'), findsOneWidget);
      loading.complete([leagueSeason()]);
      await tester.pumpAndSettle();
      expect(find.text('Share my 2026'), findsOneWidget);
      expect(find.bySemanticsLabel('Page 8 of 8'), findsOneWidget);
    });

    testWidgets('that fail to load are left out', (tester) async {
      await open(tester, (_) async => throw Exception('offline'));
      expect(find.bySemanticsLabel('Page 1 of 7'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  testWidgets('leaves out pages with nothing to tell', (tester) async {
    phone(tester);
    await tester.pumpWidget(
      app(
        tester,
        YearRecapScreen(
          recap: yearRecap({
            '2026': {
              'putts': 600,
              'hits': 300,
              'rounds': 3,
              '5': {
                'putts': 600,
                'hits': 300,
                '2': {'putts': 600},
              },
            },
          }),
        ),
        entitlement: Entitlement.free,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('vs'), findsNothing);
    expect(find.text('hits'), findsOneWidget);
    await swipe(tester);
    expect(find.text('Your putting days'), findsOneWidget);
    await swipe(tester);
    expect(find.text('Share my 2026'), findsOneWidget);
    expect(find.byType(SubscribeBody), findsOneWidget);
  });

  testWidgets('fits a small phone with large text', (tester) async {
    phone(tester, size: const Size(320, 568));
    tester.platformDispatcher.textScaleFactorTestValue = 1.5;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpWidget(
      app(
        tester,
        YearRecapScreen(
          recap: yearRecap(fullTotals()),
          loadLeagueSeasons: (_) async => [leagueSeason()],
        ),
        brightness: Brightness.dark,
      ),
    );
    await tester.pumpAndSettle();
    for (var page = 1; page < 8; page++) {
      await swipe(tester);
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('the shared image carries gains only', (tester) async {
    phone(tester, size: const Size(800, 1000));
    final totals = fullTotals();
    // Better than 2026 at every distance but 6m.
    (totals['2025'] as Map)['hitsPerDst'] = [0, 880, 600, 880, 880, 880, 880];
    await tester.pumpWidget(
      app(tester, YearRecapCard(recap: yearRecap(totals), flag: '🇳🇴')),
    );
    await tester.pumpAndSettle();
    expect(find.text('C1X'), findsOneWidget);
    expect(find.text('Most improved'), findsOneWidget);
    expect(find.byIcon(Icons.arrow_downward), findsNothing);
  });
}
