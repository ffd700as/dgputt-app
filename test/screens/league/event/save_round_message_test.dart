import 'package:dgputt/screens/league/views/event/components/td_tools/save_round_message.dart';
import 'package:dgputt/theme/theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  Future<void> pump(WidgetTester tester, List<String> names) =>
      tester.pumpWidget(
        MaterialApp(
          theme: theme(tester.view),
          home: Scaffold(body: SaveRoundMessage(namesWithoutScores: names)),
        ),
      );

  testWidgets('names the players who will be marked as DNS', (tester) async {
    await pump(tester, ['Ada', 'Bo']);
    expect(find.textContaining('2 players have no scores'), findsOneWidget);
    expect(find.text('Ada, Bo'), findsOneWidget);
  });

  testWidgets('says nothing about DNS when everyone has scores', (
    tester,
  ) async {
    await pump(tester, []);
    expect(find.textContaining('DNS'), findsNothing);
    expect(find.textContaining('be undone'), findsOneWidget);
  });
}
