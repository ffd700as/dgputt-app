import 'package:dgputt/components/filter_dropdown.dart';
import 'package:dgputt/theme/theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  const List<FilterOption<String?>> options = [
    FilterOption(value: null, label: 'All seasons'),
    FilterOption(value: 's1', label: '2025/2026'),
    FilterOption(value: 's2', label: '2026/2027'),
  ];

  Future<List<String?>> pump(
    WidgetTester tester, {
    required String? selected,
    List<FilterOption<String?>> options = options,
    double width = 390,
  }) async {
    final List<String?> picked = [];
    await tester.pumpWidget(
      MaterialApp(
        theme: theme(tester.view),
        home: Scaffold(
          body: SizedBox(
            width: width,
            child: Wrap(
              children: [
                FilterDropdown<String?>(
                  semanticLabel: 'Season',
                  options: options,
                  selected: selected,
                  onChanged: picked.add,
                ),
              ],
            ),
          ),
        ),
      ),
    );
    return picked;
  }

  testWidgets('shows only the current choice, without a title', (t) async {
    await pump(t, selected: 's2');
    expect(find.text('2026/2027'), findsOneWidget);
    expect(find.text('Season'), findsNothing);
    expect(find.bySemanticsLabel('Season: 2026/2027'), findsOneWidget);
  });

  testWidgets('picking an option reports its value', (t) async {
    final picked = await pump(t, selected: 's2');
    await t.tap(find.text('2026/2027'));
    await t.pumpAndSettle();
    await t.tap(find.text('2025/2026'));
    await t.pumpAndSettle();
    expect(picked, ['s1']);
  });

  testWidgets('the null option can be picked', (t) async {
    final picked = await pump(t, selected: 's2');
    await t.tap(find.text('2026/2027'));
    await t.pumpAndSettle();
    await t.tap(find.text('All seasons'));
    await t.pumpAndSettle();
    expect(picked, [null]);
  });

  testWidgets('dismissing the menu changes nothing', (t) async {
    final picked = await pump(t, selected: 's2');
    await t.tap(find.text('2026/2027'));
    await t.pumpAndSettle();
    await t.tapAt(const Offset(780, 580));
    await t.pumpAndSettle();
    expect(find.text('All seasons'), findsNothing);
    expect(picked, isEmpty);
  });

  testWidgets('a long name is cut off rather than overflowing', (t) async {
    await pump(
      t,
      selected: 'long',
      width: 200,
      options: const [
        FilterOption(
          value: 'long',
          label: 'Winter season with a very long name 2026/2027',
        ),
      ],
    );
    expect(t.takeException(), isNull);
    expect(
      t.getSize(find.byType(FilterDropdown<String?>)).width,
      lessThanOrEqualTo(200),
    );
  });
}
