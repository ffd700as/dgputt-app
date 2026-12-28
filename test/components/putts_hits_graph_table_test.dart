import 'package:dgputt/components/progress/putts_hits_graph_table.dart';
import 'package:dgputt/models/hit_putt_data.dart';
import 'package:dgputt/theme/theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// One entry per metre from [from]; 0 putts is a distance not putted from.
List<HitPuttData> data(int from, List<int> putts) => [
  for (int i = 0; i < putts.length; i++)
    HitPuttData(
      dst: '${from + i}m',
      putts: putts[i],
      hitPercentage: putts[i] > 0 ? 50 : null,
    ),
];

void main() {
  Future<void> pump(
    WidgetTester tester,
    List<HitPuttData> d, {
    int first = 0,
    bool few = true,
    List<HitPuttData>? compare,
  }) => tester.pumpWidget(
    MaterialApp(
      theme: theme(tester.view),
      home: Scaffold(
        body: SingleChildScrollView(
          child: PuttsHitsComparisonGraph(
            data: d,
            compareData: compare,
            compareLineSeriesName: 'Ada',
            primaryColor: const Color(0xFF000000),
            lineSeriesName: 'hit%',
            firstDistance: first,
            tableForFewDistances: few,
          ),
        ),
      ),
    ),
  );
  final table = find.byType(DataTable);

  testWidgets('one or two distances are only a table of just those', (t) async {
    await pump(t, data(5, [10, 0, 0, 12]), first: 1);
    expect(table, findsOneWidget);
    expect(find.text('5m'), findsOneWidget);
    expect(find.text('8m'), findsOneWidget);
    expect(find.text('6m'), findsNothing);
    expect(find.text('Graph'), findsNothing);
  });

  testWidgets('three distances open as a graph, as does Progress', (t) async {
    await pump(t, data(5, [10, 10, 10]), first: 1);
    expect(table, findsNothing);
    await pump(t, data(5, [10]), first: 1, few: false);
    expect(table, findsNothing);
  });

  testWidgets('the table has the compared player too', (t) async {
    await pump(t, data(5, [10, 0]), first: 1, compare: data(5, [0, 8]));
    expect(find.text('Ada'), findsOneWidget);
    expect(find.text('6m'), findsOneWidget);
  });

  testWidgets('the table with a comparison fits a narrow phone', (t) async {
    t.view.physicalSize = const Size(320, 700);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await pump(t, data(5, [1000, 1000]), first: 1, compare: data(5, [9, 9]));
    expect(t.takeException(), isNull);
    expect(t.getRect(find.text('Ada')).right, lessThan(320));
  });

  testWidgets('C1 and C2 split at 10 m when the data starts at 5 m', (t) async {
    await pump(t, data(5, List.filled(8, 10)), first: 1);
    await t.tap(find.text('Table'));
    await t.pump();
    expect(find.text('10m'), findsOneWidget);
    expect(find.text('11m'), findsNothing);
    await t.tap(find.text('C2'));
    await t.pump();
    expect(find.text('9m'), findsNothing);
    expect(find.text('12m'), findsOneWidget);
  });
}
