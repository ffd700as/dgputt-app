import 'package:dgputt/models/putt_check.dart';
import 'package:dgputt/providers/putt_check_provider.dart';
import 'package:dgputt/providers/setting_provider.dart';
import 'package:dgputt/screens/putt_check/putt_check_screen.dart';
import 'package:dgputt/theme/theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../helpers/fake_putt_check.dart';

class _Settings extends ChangeNotifier implements SettingsProvider {
  @override
  String get units => 'Meter';

  @override
  List<String> get dst => [for (int m = 4; m <= 15; m++) '${m}m'];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  testWidgets('plays a putt check from the first putt to saved', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final techDisc = FakeTechDisc();
    final service = FakePuttCheckService();
    final check = PuttCheckProvider(
      tokens: FakeTokenStore('abc'),
      service: service,
      createApi: () => techDisc,
      retryDelay: Duration.zero,
    );
    await check.load();

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<SettingsProvider>(create: (_) => _Settings()),
          ChangeNotifierProvider.value(value: check),
        ],
        child: MaterialApp(
          theme: buildAppTheme(Brightness.light, tester.view),
          home: const PuttCheckBody(),
        ),
      ),
    );
    await tester.tap(find.text('7m'));
    await tester.pump();
    expect(find.text('Waiting for your putt'), findsOneWidget);

    for (int i = 0; i < PuttCheckSession.length; i++) {
      techDisc.arrive(putt(i + 1, speed: i.isEven ? 18 : 17));
      await tester.pump();
      await tester.pump();
      if (i == 0) {
        expect(find.text('29.0 km/h'), findsOneWidget);
        expect(find.text('300 rpm'), findsOneWidget);
      }
      await tester.tap(find.text(i.isEven ? 'Make' : 'Miss'));
      await tester.pump();
    }

    expect(find.text('10 of 20'), findsOneWidget);
    expect(find.text('29.0 km/h'), findsOneWidget);
    expect(find.text('27.4 km/h'), findsOneWidget);

    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(service.stored, hasLength(1));
    expect(find.text('New putt check'), findsOneWidget);
    check.dispose();
  });
}
