import 'package:dgputt/models/experiment.dart';
import 'package:dgputt/design_system/app_colors_theme.dart';
import 'package:dgputt/design_system/app_dimensions_theme.dart';
import 'package:dgputt/design_system/app_spacing_theme.dart';
import 'package:dgputt/design_system/app_text_theme.dart';
import 'package:dgputt/providers/home_screen_provider.dart';
import 'package:dgputt/providers/putting_lab/putting_lab_provider.dart';
import 'package:dgputt/providers/setting_provider.dart';
import 'package:dgputt/services/putting_lab/putting_lab_service.dart';
import 'package:dgputt/theme/widgets/toggle_buttons_theme.dart';
import 'package:flutter/services.dart'
    show FontLoader, SystemChannels, rootBundle;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'fake_event_database.dart';

// The app's own fonts can't be fetched in a test, and the fallback is far
// wider than any of them.
const AppTextTheme _text = AppTextTheme(
  heading1: TextStyle(
    fontFamily: 'Roboto',
    fontSize: 26,
    fontWeight: FontWeight.w700,
  ),
  heading2: TextStyle(
    fontFamily: 'Roboto',
    fontSize: 20,
    fontWeight: FontWeight.w600,
  ),
  body: TextStyle(fontFamily: 'Roboto', fontSize: 16),
  bodySmall: TextStyle(fontFamily: 'Roboto', fontSize: 13),
  label: TextStyle(fontFamily: 'Roboto', fontSize: 12),
);

Future<void> loadLabFonts() =>
    (FontLoader('Roboto')
          ..addFont(rootBundle.load('assets/fonts/Roboto-Regular.ttf'))
          ..addFont(rootBundle.load('assets/fonts/Roboto-Bold.ttf')))
        .load();

/// Shows [home] the way the app would, for the player `me` in [database].
Future<void> pumpLab(
  WidgetTester tester, {
  required FakeEventDatabase database,
  required Widget home,
  Size size = const Size(390, 844),
  double textScale = 1,
  bool dark = false,
}) async {
  tester.view
    ..physicalSize = size
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  // Score buttons wait for their vibration.
  tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
    SystemChannels.platform,
    (_) async => null,
  );
  final AppColorsTheme colors = dark
      ? AppColorsTheme.dark()
      : AppColorsTheme.light();
  final ThemeData base =
      ThemeData(
        brightness: dark ? Brightness.dark : Brightness.light,
        fontFamily: 'Roboto',
      ).copyWith(
        scaffoldBackgroundColor: colors.background,
        extensions: <ThemeExtension<dynamic>>[
          colors,
          _text,
          AppSpacingTheme.standard(),
          AppDimensionsTheme.main(tester.view),
        ],
      );
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => SettingsProvider()),
        ChangeNotifierProvider(create: (_) => HomeScreenProvider()),
        ChangeNotifierProvider(
          create: (_) => PuttingLabProvider(
            createService: () =>
                PuttingLabService(uid: 'me', root: database.ref),
            fetchStats: () async => database.read('_totalStats/user/me'),
          ),
        ),
      ],
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: base.copyWith(toggleButtonsTheme: toggleButtonsTheme(base)),
        builder: (BuildContext context, Widget? child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
        home: home,
      ),
    ),
  );
  await tester.pumpAndSettle();
}

/// Opens the menu of option [index] in the setup of an experiment.
Future<void> openOption(WidgetTester tester, int index) async {
  final Finder menu = find.byTooltip('Option ${labLetters[index]}');
  await tester.ensureVisible(menu);
  await tester.pumpAndSettle();
  await tester.tap(menu);
  await tester.pumpAndSettle();
}
