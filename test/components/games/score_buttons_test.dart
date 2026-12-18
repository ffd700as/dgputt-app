import 'package:dgputt/components/games/score_buttons.dart';
import 'package:dgputt/design_system/app_colors_theme.dart';
import 'package:dgputt/design_system/app_dimensions_theme.dart';
import 'package:dgputt/design_system/app_spacing_theme.dart';
import 'package:dgputt/design_system/app_text_theme.dart';
import 'package:dgputt/providers/setting_provider.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    // The buttons await haptic feedback before reporting a tap.
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (_) async => null);
  });

  /// Pumps the buttons the way register score sets them up for [putts].
  Future<List<int>> pump(
    WidgetTester tester,
    int putts, {
    bool? madeFirst,
    bool? madeLast,
    VoidCallback? onToggleFirst,
  }) async {
    final List<int> scores = <int>[];
    final base = ThemeData(brightness: Brightness.light);
    final theme = base.copyWith(
      extensions: <ThemeExtension<dynamic>>[
        AppColorsTheme.light(),
        AppTextTheme.fromTextTheme(base.textTheme),
        AppSpacingTheme.standard(),
        AppDimensionsTheme.main(tester.view),
      ],
    );
    final int cross = putts > 1 ? putts - 1 : 1;
    await tester.pumpWidget(
      ChangeNotifierProvider<SettingsProvider>(
        create: (_) => SettingsProvider(),
        child: MaterialApp(
          theme: theme,
          home: Scaffold(
            body: Align(
              alignment: Alignment.bottomCenter,
              child: ScoreButtons(
                gameInit: 1,
                finishedInit: 2,
                setScore: scores.add,
                goBack: () {},
                finishGame: () {},
                updateTags: () {},
                crossAxisCount: cross,
                childAspectRatio: 6 / cross,
                itemCount: putts > 1 ? putts - 1 : 0,
                maxHits: putts > 1 ? '$putts' : 'HIT',
                isLoading: false,
                madeFirst: madeFirst,
                madeLast: madeLast,
                onToggleFirst: onToggleFirst,
                onToggleLast: () {},
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return scores;
  }

  Size sizeOf(WidgetTester tester, String label) => tester.getSize(
    find.ancestor(of: find.text(label), matching: find.byType(FilledButton)),
  );

  Offset topOf(WidgetTester tester, String label) => tester.getTopLeft(
    find.ancestor(of: find.text(label), matching: find.byType(FilledButton)),
  );

  testWidgets('6 putts keeps one row of 1-5 and a full-width max button', (
    tester,
  ) async {
    await pump(tester, 6);
    expect(
      sizeOf(tester, '6').width,
      greaterThan(sizeOf(tester, '1').width * 4),
    );
    expect(topOf(tester, '6').dy, greaterThan(topOf(tester, '1').dy));
  });

  testWidgets('7 putts: 6 sits under 1 at the same size, max fills the rest', (
    tester,
  ) async {
    final scores = await pump(tester, 7);
    final Size one = sizeOf(tester, '1');
    expect(sizeOf(tester, '6'), one);
    expect(topOf(tester, '6').dx, topOf(tester, '1').dx);
    expect(sizeOf(tester, '7').width, greaterThan(one.width * 3));
    expect(sizeOf(tester, '7').height, one.height);

    await tester.tap(find.text('6'));
    await tester.tap(find.text('7'));
    await tester.pumpAndSettle();
    expect(scores, [6, 7]);
  });

  testWidgets('10 putts: max is the same size as every other number', (
    tester,
  ) async {
    final scores = await pump(tester, 10);
    final Size one = sizeOf(tester, '1');
    for (final label in ['6', '7', '8', '9']) {
      expect(sizeOf(tester, label), one, reason: label);
    }
    expect(sizeOf(tester, '10').width, closeTo(one.width, 0.01));
    expect(sizeOf(tester, '10').height, one.height);
    // 10 lines up under 5.
    expect(topOf(tester, '10').dx, closeTo(topOf(tester, '5').dx, 0.01));

    await tester.tap(find.text('9'));
    await tester.tap(find.text('10'));
    await tester.pumpAndSettle();
    expect(scores, [9, 10]);
  });

  Size toggleSize(WidgetTester tester, String label) =>
      tester.getSize(find.widgetWithText(MadePuttToggle, label));

  testWidgets('no bonus toggles: 0 and backspace keep the original row', (
    tester,
  ) async {
    await pump(tester, 6);
    expect(find.byType(MadePuttToggle), findsNothing);
  });

  testWidgets('bonus toggles: as wide as a 1-5 button, as tall as 0, and 0 '
      'and backspace share the rest equally', (tester) async {
    int toggled = 0;
    await pump(
      tester,
      6,
      madeFirst: false,
      madeLast: true,
      onToggleFirst: () => toggled++,
    );
    final Size number = sizeOf(tester, '1');
    final Size zero = sizeOf(tester, '0');
    final Size first = toggleSize(tester, 'Made\nfirst');
    final Size last = toggleSize(tester, 'Made\nlast');
    final Size back = tester.getSize(
      find.ancestor(
        of: find.byIcon(Icons.backspace),
        matching: find.byType(FilledButton),
      ),
    );

    // The toggle's cell includes the same padding a number button sits in.
    expect(first.width, closeTo(number.width + 4, 0.5));
    expect(last.width, first.width);
    expect(first.height, closeTo(zero.height + 4, 0.5));
    expect(back.width, closeTo(zero.width, 0.01));
    expect(
      tester.getTopLeft(find.widgetWithText(MadePuttToggle, 'Made\nfirst')).dx,
      lessThan(tester.getTopLeft(find.text('0')).dx),
    );
    expect(
      tester.getTopLeft(find.widgetWithText(MadePuttToggle, 'Made\nlast')).dx,
      lessThan(tester.getTopLeft(find.text('0')).dx),
    );

    await tester.tap(find.text('Made\nfirst'));
    await tester.pumpAndSettle();
    expect(toggled, 1);
    expect(find.byIcon(Icons.check_circle), findsNWidgets(2));
  });
}
