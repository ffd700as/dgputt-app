import 'dart:math' as math;
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:screenshot/screenshot.dart';

/// Separate background + sticker PNG layers for the Story deep links. Both are
/// the full 1080x1920 canvas; the sticker is transparent apart from the card.
class ShareLayers {
  const ShareLayers({required this.background, required this.sticker});

  final Uint8List background;
  final Uint8List sticker;
}

/// Renders share images on-device from Flutter widgets (a real render, not a
/// screenshot of the screen):
///  - a flattened 1080x1920 composite (background + card), and
///  - separate 1080x1920 background / sticker layers for the Story deep links.
class ShareComposer {
  ShareComposer();

  /// Output canvas - 9:16 at Instagram Story resolution.
  static const Size canvas = Size(1080, 1920);

  /// Card width as a fraction of the canvas width, sized for balanced margins
  /// on the 9:16 background.
  static const double defaultCardWidthFactor = 0.74;

  /// Card aspect ratio (width : height) - 4:5 portrait.
  static const double cardAspectRatio = 4 / 5;

  /// Where the card sits on the story canvas.
  static const Alignment defaultCardAlignment = Alignment.center;

  /// How much of the canvas Instagram leaves a sticker once it has fitted it
  /// into its own sticker area, which is inset from the story frame.
  ///
  /// The sheet handed over is canvas-sized and canvas-shaped, so Instagram
  /// cannot change its aspect - only its scale, by this factor. That makes the
  /// shrink correctable: draw the card at [stickerCardWidthFactor] and it lands
  /// back at the width it was designed for, still draggable.
  ///
  /// Empirical, and Instagram's to change. If a shared card starts coming out
  /// too small or too large, this is the one number to re-measure: post a card
  /// to a story, compare its width against the screen, and divide the design
  /// factor by what you get.
  static const double stickerFit = 0.8;

  /// The width factor to draw the card at on a *sticker* sheet, so that after
  /// Instagram's [stickerFit] scale-down it reads at [cardWidthFactor].
  ///
  /// Clamped at the full canvas: the card can never be drawn wider than the
  /// sheet carrying it, so a very wide design simply gets as close as the sheet
  /// allows rather than being cropped.
  static double stickerCardWidthFactor(double cardWidthFactor) =>
      math.min(1.0, cardWidthFactor / stickerFit);

  final ScreenshotController _controller = ScreenshotController();

  /// Wrap a subtree so it renders off-screen with the app's theme/media at a
  /// fixed [size].
  Widget _wrap(BuildContext context, Size size, Widget child) {
    return MediaQuery(
      data: MediaQuery.of(context),
      child: Directionality(
        textDirection: Directionality.of(context),
        child: Theme(
          data: Theme.of(context),
          child: SizedBox(width: size.width, height: size.height, child: child),
        ),
      ),
    );
  }

  /// The card laid over an optional [background], filling the story canvas.
  ///
  /// With [background] omitted the result is the Story *sticker* layer: a
  /// transparent 9:16 sheet with the card at its designed size and position.
  /// Instagram and Facebook each scale a sticker by their own rules - and
  /// differently per platform, which is why a bare card-sized sticker came out
  /// small on one and full-width on another. A sticker that matches the story
  /// canvas' own aspect ratio has no such freedom: fit-width and fit-height
  /// land on the same result, so the card renders at the designed fraction of
  /// the screen on every device and in both apps.
  static Widget storyLayer({
    required Widget card,
    Widget? background,
    double cardWidthFactor = defaultCardWidthFactor,
    Alignment cardAlignment = defaultCardAlignment,
  }) {
    return Stack(
      fit: StackFit.expand,
      children: [
        if (background != null) Positioned.fill(child: background),
        Align(
          alignment: cardAlignment,
          child: FractionallySizedBox(
            widthFactor: cardWidthFactor,
            child: AspectRatio(aspectRatio: cardAspectRatio, child: card),
          ),
        ),
      ],
    );
  }

  /// Flattened 1080x1920 PNG for Save + the native OS share sheet.
  Future<Uint8List> renderComposite(
    BuildContext context, {
    required Widget background,
    required Widget card,
    double cardWidthFactor = defaultCardWidthFactor,
    Alignment cardAlignment = defaultCardAlignment,
  }) {
    // _wrap captures the app theme/media synchronously, so the capture itself
    // doesn't need the BuildContext (avoids using it across async gaps).
    return _controller.captureFromWidget(
      _wrap(
        context,
        canvas,
        storyLayer(
          background: background,
          card: card,
          cardWidthFactor: cardWidthFactor,
          cardAlignment: cardAlignment,
        ),
      ),
      pixelRatio: 1.0,
      targetSize: canvas,
      delay: const Duration(milliseconds: 100),
    );
  }

  /// Separate layers for the IG Story deep link: a full-canvas background and a
  /// full-canvas transparent sticker carrying the card (see [storyLayer] for
  /// why the sticker is canvas-sized rather than card-sized, and [stickerFit]
  /// for why the card on it is drawn larger than on the composite).
  Future<ShareLayers> renderLayers(
    BuildContext context, {
    required Widget background,
    required Widget card,
    double cardWidthFactor = defaultCardWidthFactor,
    Alignment cardAlignment = defaultCardAlignment,
  }) async {
    // Build both wrapped subtrees up front (synchronous context reads), then
    // capture - so the BuildContext isn't used across the await gaps.
    final backgroundTree = _wrap(context, canvas, background);
    final stickerTree = _wrap(
      context,
      canvas,
      storyLayer(
        card: card,
        cardWidthFactor: stickerCardWidthFactor(cardWidthFactor),
        cardAlignment: cardAlignment,
      ),
    );
    final bg = await _controller.captureFromWidget(
      backgroundTree,
      pixelRatio: 1.0,
      targetSize: canvas,
      delay: const Duration(milliseconds: 100),
    );
    final sticker = await _controller.captureFromWidget(
      stickerTree,
      pixelRatio: 1.0,
      targetSize: canvas,
      delay: const Duration(milliseconds: 100),
    );
    return ShareLayers(background: bg, sticker: sticker);
  }
}
