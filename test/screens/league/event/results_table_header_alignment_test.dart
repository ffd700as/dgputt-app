import 'package:dgputt/screens/league/views/event/views/results/components/results_row_tile.dart';
import 'package:dgputt/screens/league/views/event/views/results/components/results_table_header.dart';
import 'package:dgputt/theme/theme.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

/// Every event table pairs [ResultsTableHeader] with [ResultsRowTile] rows,
/// and the columns they label come out of `ListTile`'s layout. These pin the
/// two together: the hit percentage and the score have to land under their
/// headers, for a row that expands and for one that opens a sheet.
void main() {
  Widget harness({required bool compact, required Widget row}) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Column(
        children: [
          ResultsTableHeader(compact: compact),
          row,
        ],
      ),
    );
  }

  Future<void> expectAligned(WidgetTester tester, Widget body) async {
    tester.view.physicalSize = const Size(375, 812);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(Brightness.light, tester.view),
        home: Scaffold(body: body),
      ),
    );

    double left(Finder finder) => tester.getTopLeft(finder).dx;
    Finder headerCell(String label) => find
        .ancestor(of: find.text(label), matching: find.byType(SizedBox))
        .first;
    Finder rowCell(String value) => find
        .ancestor(of: find.text(value), matching: find.byType(SizedBox))
        .first;

    expect(left(headerCell('Hit%')), left(rowCell('67%')));
    expect(left(headerCell('Score')), left(rowCell('123')));
  }

  testWidgets('an expanding row sits under the header', (tester) async {
    await expectAligned(
      tester,
      harness(
        compact: false,
        row: const ResultsRowTile(
          position: 1,
          content: Text('Player name'),
          percentLabel: '67%',
          scoreLabel: '123',
          children: [SizedBox.shrink()],
        ),
      ),
    );
  });

  testWidgets('a tappable row sits under the header', (tester) async {
    await expectAligned(
      tester,
      harness(
        compact: false,
        row: ResultsRowTile(
          position: 1,
          content: const Text('Player name'),
          percentLabel: '67%',
          scoreLabel: '123',
          onTap: () {},
        ),
      ),
    );
  });

  testWidgets('a compact row sits under the compact header', (tester) async {
    await expectAligned(
      tester,
      harness(
        compact: true,
        row: ResultsRowTile(
          position: 1,
          compact: true,
          content: const Text('Member name'),
          percentLabel: '67%',
          scoreLabel: '123',
          onTap: () {},
        ),
      ),
    );
  });
}
