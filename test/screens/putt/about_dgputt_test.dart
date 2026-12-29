import 'package:dgputt/screens/putt/components/about_dgputt.dart';
import 'package:dgputt/theme/theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';

void main() {
  Future<void> pump(WidgetTester tester, String localVersion) async {
    PackageInfo.setMockInitialValues(
      appName: 'dgputt',
      packageName: 'dgputt',
      version: '5.10.0',
      buildNumber: '236',
      buildSignature: '',
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(Brightness.light, tester.view),
        home: Scaffold(body: AppVersionText(localVersion: localVersion)),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('shows the installed version without the build', (tester) async {
    await pump(tester, '');
    expect(find.text('Version 5.10.0'), findsOneWidget);
  });

  testWidgets('a local build shows the version in pubspec', (tester) async {
    await pump(tester, '5.14.0');
    expect(find.text('Version 5.14.0'), findsOneWidget);
  });
}
