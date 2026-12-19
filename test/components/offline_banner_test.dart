import 'dart:async';

import 'package:dgputt/components/offline_banner.dart';
import 'package:dgputt/theme/theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  final Finder message = find.textContaining('Offline');

  Future<StreamController<bool>> pumpBanner(WidgetTester tester) async {
    final connected = StreamController<bool>();
    addTearDown(connected.close);
    await tester.pumpWidget(
      MaterialApp(
        theme: theme(tester.view),
        home: Scaffold(body: OfflineBanner(connected: connected.stream)),
      ),
    );
    return connected;
  }

  testWidgets('shows after the delay and hides once back online', (t) async {
    final connected = await pumpBanner(t);
    connected.add(false);
    await t.pump(const Duration(seconds: 4));
    expect(message, findsNothing);
    await t.pump(const Duration(seconds: 2));
    expect(message, findsOneWidget);
    connected.add(true);
    await t.pumpAndSettle();
    expect(message, findsNothing);
  });

  testWidgets('a short drop shows nothing', (t) async {
    final connected = await pumpBanner(t);
    connected.add(false);
    await t.pump(const Duration(seconds: 2));
    connected.add(true);
    await t.pump(const Duration(seconds: 10));
    expect(message, findsNothing);
  });
}
