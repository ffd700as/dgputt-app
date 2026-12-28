import 'package:dgputt/screens/putt/components/about_dgputt.dart';
import 'package:dgputt/theme/theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';

void main() {
  testWidgets('shows the installed version and build', (tester) async {
    PackageInfo.setMockInitialValues(
      appName: 'dgputt',
      packageName: 'dgputt',
      version: '5.13.0',
      buildNumber: '325',
      buildSignature: '',
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(Brightness.light, tester.view),
        home: const Scaffold(body: AppVersionText()),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Version 5.13.0 (325)'), findsOneWidget);
  });
}
