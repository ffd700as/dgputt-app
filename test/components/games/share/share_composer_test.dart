import 'package:dgputt/components/games/share/share_composer.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  /// Pump a story layer at the real 1080x1920 canvas size.
  Future<void> pumpLayer(WidgetTester tester, Widget layer) async {
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Center(
          child: SizedBox(
            width: ShareComposer.canvas.width,
            height: ShareComposer.canvas.height,
            child: layer,
          ),
        ),
      ),
    );
  }

  final card = Container(
    key: const Key('card'),
    color: const Color(0xFF000000),
  );
  final background = Container(
    key: const Key('background'),
    color: const Color(0xFFFFFFFF),
  );

  testWidgets('the sticker layer fills the story canvas', (tester) async {
    tester.view.physicalSize = ShareComposer.canvas * 2;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await pumpLayer(tester, ShareComposer.storyLayer(card: card));

    // Instagram and Facebook size a sticker by its own aspect ratio, so the
    // sticker must match the canvas' 9:16 - that's what makes the card come out
    // the same size on every device and in both apps.
    final layer = tester.getSize(find.byType(Stack));
    expect(layer, ShareComposer.canvas);
    expect(
      layer.aspectRatio,
      moreOrLessEquals(
        ShareComposer.canvas.width / ShareComposer.canvas.height,
      ),
    );
  });

  testWidgets('the card keeps its designed fraction of the canvas', (
    tester,
  ) async {
    tester.view.physicalSize = ShareComposer.canvas * 2;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await pumpLayer(tester, ShareComposer.storyLayer(card: card));

    final cardSize = tester.getSize(find.byKey(const Key('card')));
    expect(
      cardSize.width,
      moreOrLessEquals(
        ShareComposer.canvas.width * ShareComposer.defaultCardWidthFactor,
      ),
    );
    expect(
      cardSize.width / cardSize.height,
      moreOrLessEquals(ShareComposer.cardAspectRatio, epsilon: 0.001),
    );
  });

  testWidgets('at one factor, sticker and composite place the card alike', (
    tester,
  ) async {
    tester.view.physicalSize = ShareComposer.canvas * 2;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await pumpLayer(tester, ShareComposer.storyLayer(card: card));
    final onSticker = tester.getRect(find.byKey(const Key('card')));

    await pumpLayer(
      tester,
      ShareComposer.storyLayer(card: card, background: background),
    );
    final onComposite = tester.getRect(find.byKey(const Key('card')));

    expect(onSticker, onComposite);
  });

  test('the sticker card is drawn larger, by exactly what Instagram takes', () {
    // Instagram scales the sticker sheet down by [stickerFit]; drawing the card
    // that much larger is what lands it back at its designed width.
    final compensated = ShareComposer.stickerCardWidthFactor(
      ShareComposer.defaultCardWidthFactor,
    );
    expect(compensated, greaterThan(ShareComposer.defaultCardWidthFactor));
    expect(
      compensated * ShareComposer.stickerFit,
      moreOrLessEquals(ShareComposer.defaultCardWidthFactor, epsilon: 0.001),
    );
  });

  test('a wide card is never drawn wider than the sheet carrying it', () {
    // Past the clamp the card would be cropped by its own sticker sheet, which
    // no amount of compensation is worth.
    expect(ShareComposer.stickerCardWidthFactor(0.95), 1.0);
    expect(ShareComposer.stickerCardWidthFactor(1.0), 1.0);
  });

  testWidgets('only the composite carries a background', (tester) async {
    tester.view.physicalSize = ShareComposer.canvas * 2;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await pumpLayer(tester, ShareComposer.storyLayer(card: card));
    expect(find.byKey(const Key('background')), findsNothing);

    await pumpLayer(
      tester,
      ShareComposer.storyLayer(card: card, background: background),
    );
    expect(find.byKey(const Key('background')), findsOneWidget);
  });
}
