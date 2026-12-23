import 'package:dgputt/screens/league/views/league/views/leaderboard/components/leaderboard_table.dart';
import 'package:dgputt/theme/theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  Future<void> pump(
    WidgetTester t, {
    required int players,
    int? me,
    double textScale = 1,
  }) async {
    t.view.physicalSize = const Size(320, 600);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      MaterialApp(
        theme: theme(t.view),
        home: MediaQuery(
          data: MediaQueryData(textScaler: TextScaler.linear(textScale)),
          child: Scaffold(
            body: LeaderboardTable(
              column: LeaderboardColumn.points,
              rows: [
                for (int i = 0; i < players; i++)
                  LeaderboardRow.fromData(
                    {
                      'uid': 'p$i',
                      'player': i == me
                          ? 'Kari'
                          : 'Player 🥏 💀 平 $i with a very long name',
                      'points': 12345,
                      'events': 1,
                      'hitPct': i == 0 ? null : 100.0,
                    },
                    column: LeaderboardColumn.points,
                    index: i,
                    currentUid: me == null ? null : 'p$me',
                  ),
              ],
            ),
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
  }

  final Finder me = find.text('Kari');

  testWidgets('own row stays at the bottom until scrolled to', (t) async {
    await pump(t, players: 40, me: 20);
    expect(me, findsOneWidget);
    expect(t.getBottomLeft(me).dy, greaterThan(540));

    // In view: only the row itself.
    await t.drag(find.byType(ListView), const Offset(0, -900));
    await t.pumpAndSettle();
    expect(me, findsOneWidget);
    expect(t.getTopLeft(me).dy, inInclusiveRange(60, 540));

    // Past it: scrolled away like any other row.
    await t.drag(find.byType(ListView), const Offset(0, -3000));
    await t.pumpAndSettle();
    expect(me, findsNothing);
  });

  testWidgets('nothing is pinned when the own row fits or is absent', (
    t,
  ) async {
    await pump(t, players: 3, me: 2);
    expect(me, findsOneWidget);
    expect(find.text('1 event'), findsNWidgets(3));
    expect(find.text('–'), findsOneWidget);

    await pump(t, players: 3);
    expect(me, findsNothing);
  });

  testWidgets('large text fits a narrow phone', (t) async {
    await pump(t, players: 20, me: 15, textScale: 2);
    expect(t.takeException(), isNull);
  });
}
