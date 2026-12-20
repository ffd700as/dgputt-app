import 'package:dgputt/screens/league/views/event/views/register_score/components/station_drawing.dart';
import 'package:dgputt/services/league/stations/station_guide_service.dart';
import 'package:dgputt/theme/theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  Future<void> pump(
    WidgetTester tester, {
    String? distance,
    bool elevated = false,
    StationGround ground = StationGround.flat,
    bool obstacle = false,
    WinConditionSign? sign,
  }) => tester.pumpWidget(
    MaterialApp(
      theme: theme(tester.view),
      home: Scaffold(
        body: Center(
          child: SizedBox(
            width: 300,
            child: StationDrawing(
              distance: distance,
              elevatedBasket: elevated,
              ground: ground,
              obstacle: obstacle,
              sign: sign,
            ),
          ),
        ),
      ),
    ),
  );

  testWidgets('shows the distance inside the drawing', (tester) async {
    await pump(tester, distance: '7 m');
    final Rect drawing = tester.getRect(find.byType(StationDrawing)).inflate(1);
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

  testWidgets('every combination keeps the distance inside', (tester) async {
    for (final StationGround ground in StationGround.values) {
      for (final bool elevated in [false, true]) {
        for (final bool obstacle in [false, true]) {
          await pump(
            tester,
            distance: '7 m',
            ground: ground,
            elevated: elevated,
            obstacle: obstacle,
          );
          expect(tester.takeException(), isNull);
          final Rect drawing = tester
              .getRect(find.byType(StationDrawing))
              .inflate(1);
          final Rect label = tester.getRect(find.byType(FittedBox));
          expect(drawing.contains(label.topLeft), isTrue);
          expect(drawing.contains(label.bottomRight), isTrue);
        }
      }
    }
  });

  testWidgets('every symbol fits above the player', (tester) async {
    for (final WinConditionSymbol symbol in WinConditionSymbol.values) {
      for (final StationGround ground in StationGround.values) {
        await pump(
          tester,
          ground: ground,
          elevated: true,
          obstacle: true,
          sign: WinConditionSign(symbol, 'DISCGOLFER'),
        );
        expect(tester.takeException(), isNull);
        expect(
          find.text('DISCGOLFER'),
          symbol == WinConditionSymbol.word ? findsNothing : findsOneWidget,
        );
      }
    }
    // One tile per letter.
    await pump(
      tester,
      sign: const WinConditionSign(WinConditionSymbol.word, 'HORSE'),
    );
    for (final String letter in 'HORSE'.split('')) {
      expect(find.text(letter), findsOneWidget);
    }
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
