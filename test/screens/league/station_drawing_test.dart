import 'package:dgputt/screens/league/views/event/views/register_score/components/station_drawing.dart';
import 'package:dgputt/theme/theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  Future<void> pump(
    WidgetTester tester, {
    String? distance,
    bool elevated = false,
  }) => tester.pumpWidget(
    MaterialApp(
      theme: theme(tester.view),
      home: Scaffold(
        body: Center(
          child: SizedBox(
            width: 300,
            child: StationDrawing(distance: distance, elevatedBasket: elevated),
          ),
        ),
      ),
    ),
  );

  testWidgets('shows the distance inside the drawing', (tester) async {
    await pump(tester, distance: '7 m');
    final Rect drawing = tester.getRect(find.byType(StationDrawing));
    final Rect label = tester.getRect(find.text('7 m'));
    expect(drawing.contains(label.topLeft), isTrue);
    expect(drawing.contains(label.bottomRight), isTrue);
  });

  testWidgets('a long custom distance stays inside', (tester) async {
    await pump(tester, distance: 'From the blue line behind the second tree');
    expect(tester.takeException(), isNull);
    final Rect box = tester.getRect(find.byType(FittedBox));
    expect(box.width, lessThan(200));
  });

  testWidgets('no distance: no label', (tester) async {
    await pump(tester);
    expect(find.byType(Text), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('an elevated basket makes the drawing taller', (tester) async {
    await pump(tester, distance: '7 m');
    final double flat = tester.getSize(find.byType(StationDrawing)).height;
    await pump(tester, distance: '7 m', elevated: true);
    expect(
      tester.getSize(find.byType(StationDrawing)).height,
      greaterThan(flat),
    );
  });
}
