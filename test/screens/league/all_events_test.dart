import 'package:dgputt/providers/league/active_league/your_rounds_provider.dart';
import 'package:dgputt/screens/league/views/league/views/your_rounds/components/all_events.dart';
import 'package:dgputt/theme/theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('shows place, my hits and the event average', (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: theme(tester.view),
        home: Scaffold(
          body: AllEvents(
            events: [
              PlayedEvent(
                title: 'A very long event title that does not fit on a line',
                format: 'Cornhole',
                date: DateTime(2026, 12, 3),
                place: 2,
                hitPercent: 81.6,
                averagePercent: 70.2,
              ),
              const PlayedEvent(
                title: 'Tonight',
                format: 'StormPutt',
                date: null,
                place: null,
                hitPercent: 60,
                averagePercent: 65,
              ),
            ],
          ),
        ),
      ),
    );
    for (final String text in [
      '2nd',
      '82%',
      'Avg 70%',
      '3 Dec 2026 · Cornhole',
      '-',
      '60%',
      'Avg 65%',
    ]) {
      expect(find.text(text), findsOneWidget, reason: text);
    }
  });
}
