import 'package:dgputt/models/format_config.dart';
import 'package:dgputt/providers/setting_provider.dart';
import 'package:dgputt/screens/league/views/event/components/stations_editor.dart';
import 'package:dgputt/theme/theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  Future<List<FormatConfig>> pump(WidgetTester tester, FormatConfig cfg) async {
    final List<FormatConfig> emitted = <FormatConfig>[];
    await tester.pumpWidget(
      ChangeNotifierProvider<SettingsProvider>(
        create: (_) => SettingsProvider(),
        child: MaterialApp(
          theme: buildAppTheme(Brightness.light, tester.view),
          home: Scaffold(
            body: SingleChildScrollView(
              child: StationsEditor(
                initialConfig: cfg,
                structureLocked: false,
                meterDistances: const ['4m', '5m', '6m'],
                feetDistances: const ['13ft', '16ft', '20ft'],
                availableTags: const [],
                existingNames: const {},
                onChanged: emitted.add,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    return emitted;
  }

  final Finder option = find.byKey(const ValueKey('save_to_stats'));

  FormatConfig cfg({int distance = 1, bool save = false}) =>
      FormatConfig.starter().copyWith(
        saveToStats: save,
        stations: [StationDef(key: 'S1', distanceIndex: distance, putts: 2)],
      );

  testWidgets('can be turned on with standard distances', (tester) async {
    final emitted = await pump(tester, cfg());
    await tester.ensureVisible(option);
    await tester.tap(option);
    await tester.pump();
    expect(emitted.last.savesToStats, isTrue);
  });

  testWidgets('cannot be turned on while a distance is missing', (
    tester,
  ) async {
    await pump(tester, cfg(distance: -1));
    expect(tester.widget<SwitchListTile>(option).onChanged, isNull);
    expect(
      find.text('Needs a standard distance on every station.'),
      findsOneWidget,
    );
  });

  testWidgets('can still be turned off when a distance went missing', (
    tester,
  ) async {
    await pump(tester, cfg(distance: -1, save: true));
    expect(tester.widget<SwitchListTile>(option).onChanged, isNotNull);
  });
}
