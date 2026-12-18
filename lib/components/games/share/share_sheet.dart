import 'dart:io';
import 'dart:typed_data';

import 'package:dgputt/components/error_snackbar.dart';
import 'package:dgputt/components/games/share/share_background.dart';
import 'package:dgputt/components/games/share/share_card.dart';
import 'package:dgputt/components/games/share/share_card_data.dart';
import 'package:dgputt/components/games/share/share_composer.dart';
import 'package:dgputt/components/success_snackbar.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/horizontal_gap.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/services/share/share_destinations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:image_picker/image_picker.dart';

/// The final share screen: edit the background (add your own photo) and pick a
/// share destination, together on one screen. Reusable across surfaces - open
/// it with [ShareSheet.forData] for the standard session card, or
/// [ShareSheet.forCard] for a surface that draws its own (the monthly recap).
class ShareSheet extends StatefulWidget {
  const ShareSheet({
    super.key,
    required this.card,
    this.backgroundAsset = ShareBackground.defaultAsset,
    this.cardWidthFactor = ShareComposer.defaultCardWidthFactor,
  });

  /// The sticker composited onto the background.
  final Widget card;

  /// Default background shown until the player picks their own photo.
  final String backgroundAsset;

  /// Card width as a fraction of the 9:16 canvas.
  final double cardWidthFactor;

  /// Diameter of a circular share-destination button.
  static const double _destinationDiameter = 64;

  /// Share a session as the standard [ShareCard]. Completes when the sheet is
  /// dismissed.
  static Future<void> forData(
    BuildContext context, {
    required ShareCardData data,
    String backgroundAsset = ShareBackground.defaultAsset,
    double cardWidthFactor = ShareComposer.defaultCardWidthFactor,
  }) {
    return _open(
      context,
      card: ShareCard(data: data),
      backgroundAsset: backgroundAsset,
      cardWidthFactor: cardWidthFactor,
    );
  }

  /// Share a surface that draws its own card (the monthly recap). Completes
  /// when the sheet is dismissed.
  static Future<void> forCard(
    BuildContext context, {
    required Widget card,
    String backgroundAsset = ShareBackground.defaultAsset,
    double cardWidthFactor = ShareComposer.defaultCardWidthFactor,
  }) {
    return _open(
      context,
      card: card,
      backgroundAsset: backgroundAsset,
      cardWidthFactor: cardWidthFactor,
    );
  }

  /// Present the share screen as a modal bottom sheet and complete when it's
  /// dismissed. Self-contained: the sheet owns its own chrome (rounded top,
  /// header, safe-area) and the [ShareSheet] body fills whatever height the
  /// sheet gives it via [Expanded] - it does not reach into any wrapper's
  /// geometry, so it stays correct across phones, tablets, desktop resizing and
  /// large accessibility text.
  static Future<void> _open(
    BuildContext context, {
    required Widget card,
    required String backgroundAsset,
    required double cardWidthFactor,
  }) {
    final sticker = card;
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        final colors = context.appColors;
        final dimensions = context.appDimensions;
        return FractionallySizedBox(
          heightFactor: 0.94,
          child: Container(
            decoration: BoxDecoration(
              color: colors.background,
              borderRadius: BorderRadius.vertical(
                top: Radius.circular(dimensions.radiusSheet),
              ),
            ),
            padding: dimensions.paddingCard,
            child: SafeArea(
              top: false,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(child: AppText.heading2('Share')),
                      IconButton(
                        onPressed: () => Navigator.of(context).pop(),
                        icon: const Icon(Icons.close_outlined),
                      ),
                    ],
                  ),
                  Expanded(
                    child: ShareSheet(
                      card: sticker,
                      backgroundAsset: backgroundAsset,
                      cardWidthFactor: cardWidthFactor,
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  @override
  State<ShareSheet> createState() => _ShareSheetState();
}

class _ShareSheetState extends State<ShareSheet> {
  final ShareComposer _composer = ShareComposer();
  final ShareDestinations _destinations = const ShareDestinations();
  final ImagePicker _picker = ImagePicker();

  File? _background;
  bool _sharing = false;

  Widget _bg() =>
      ShareBackground(image: _background, asset: widget.backgroundAsset);

  /// The flattened 1080x1920 PNG every destination but the Instagram Story
  /// hand-off works from.
  Future<Uint8List> _composite() => _composer.renderComposite(
    context,
    background: _bg(),
    card: widget.card,
    cardWidthFactor: widget.cardWidthFactor,
  );

  Rect? _origin() {
    final box = context.findRenderObject() as RenderBox?;
    if (box == null) return null;
    return box.localToGlobal(Offset.zero) & box.size;
  }

  Future<void> _pick(ImageSource source) async {
    try {
      final picked = await _picker.pickImage(source: source);
      if (picked != null && mounted) {
        setState(() => _background = File(picked.path));
      }
    } catch (_) {
      // User cancelled or permission denied - keep the current background.
    }
  }

  /// Run a share [action] behind the busy overlay, catching any rendering or
  /// native-share exception and surfacing it instead of letting it escape or be
  /// swallowed silently.
  Future<void> _run(Future<void> Function() action) async {
    if (_sharing) return;
    setState(() => _sharing = true);
    try {
      await action();
    } catch (e) {
      debugPrint('[dgputt share] action error: $e');
      if (mounted) {
        showErrorSnackbar(
          'Share failed',
          "Something went wrong while preparing your image.",
          context,
        );
      }
    } finally {
      if (mounted) setState(() => _sharing = false);
    }
  }

  /// Share to an Instagram Story as background + card sticker, so the card
  /// stays draggable in Instagram's editor. Falls back to the native share
  /// sheet when the direct hand-off doesn't complete.
  Future<void> _shareInstagram() => _run(() async {
    final layers = await _composer.renderLayers(
      context,
      background: _bg(),
      card: widget.card,
      cardWidthFactor: widget.cardWidthFactor,
    );
    final status = await _destinations.shareToInstagramStory(
      background: layers.background,
      sticker: layers.sticker,
    );
    if (!mounted) return;
    if (status != StoryShareStatus.shared) {
      await _shareToNative();
    }
  });

  /// Share to a Facebook Story. Facebook gets the flattened composite as the
  /// story background rather than background + sticker - see
  /// [ShareDestinations.shareToFacebookStory] for why - falling back to the
  /// native share sheet when the hand-off doesn't complete.
  Future<void> _shareFacebook() => _run(() async {
    final bytes = await _composite();
    final status = await _destinations.shareToFacebookStory(composite: bytes);
    if (!mounted) return;
    if (status != StoryShareStatus.shared) {
      await _shareToNative();
    }
  });

  /// Native OS share sheet (Save to Photos, Messages, other apps).
  Future<void> _shareToNative() async {
    final bytes = await _composite();
    if (!mounted) return;
    await _destinations.shareComposite(bytes, sharePositionOrigin: _origin());
  }

  /// Save the composite straight to the device photo library / gallery.
  Future<void> _save() => _run(() async {
    final bytes = await _composite();
    if (!mounted) return;
    final ok = await _destinations.saveToGallery(bytes);
    if (!mounted) return;
    ok
        ? showSuccessSnackbar('Saved', 'Image saved to your photos.', context)
        : showErrorSnackbar('Not saved', "Couldn't save the image.", context);
  });

  @override
  Widget build(BuildContext context) {
    final spacing = context.appSpacing;
    // Story deep links only work on Android/iOS; hide those destinations
    // elsewhere so we never show controls that can't succeed.
    final showStories = ShareDestinations.storySharingSupported;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Large preview with inline background editing, filling the space above
        // the destinations.
        Expanded(child: _preview()),
        const VerticalGap.large(),
        // Share destinations, pinned to the bottom of the sheet.
        AppText.label('SHARE TO', context: context),
        const VerticalGap.small(),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            if (showStories) ...[
              _destination(
                label: 'Instagram',
                gradient: const LinearGradient(
                  begin: Alignment.bottomLeft,
                  end: Alignment.topRight,
                  colors: [
                    Color(0xFFFEDA75),
                    Color(0xFFD62976),
                    Color(0xFF4F5BD5),
                  ],
                ),
                onTap: _shareInstagram,
                child: const FaIcon(
                  FontAwesomeIcons.instagram,
                  color: Colors.white,
                  size: 30,
                ),
              ),
              _destination(
                label: 'Facebook',
                color: const Color(0xFF1877F2),
                onTap: _shareFacebook,
                child: const FaIcon(
                  FontAwesomeIcons.facebookF,
                  color: Colors.white,
                  size: 28,
                ),
              ),
            ],
            _destination(
              label: 'Save',
              color: context.appColors.surfaceMutedStrong,
              onTap: _save,
              child: Icon(
                Icons.download_outlined,
                color: context.appColors.textPrimary,
                size: 28,
              ),
            ),
            _destination(
              label: 'More',
              color: context.appColors.surfaceMutedStrong,
              onTap: () => _run(_shareToNative),
              child: Icon(
                Icons.ios_share,
                color: context.appColors.textPrimary,
                size: 28,
              ),
            ),
          ],
        ),
        SizedBox(height: spacing.verticalMd),
      ],
    );
  }

  /// The 9:16 share preview: background layer, card sticker, and the inline
  /// photo controls. A faint overlay + spinner covers it while a share/render
  /// is in flight (so the layout below stays put).
  ///
  /// The card is laid out by [ShareComposer.storyLayer] - the same code that
  /// places it in the exported image - so what the player sees here cannot
  /// drift from what they post.
  Widget _preview() {
    final dimensions = context.appDimensions;
    final spacing = context.appSpacing;
    return Center(
      child: AspectRatio(
        aspectRatio: 9 / 16,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(dimensions.radiusSheet),
          child: Stack(
            fit: StackFit.expand,
            children: [
              ShareComposer.storyLayer(
                background: _bg(),
                card: widget.card,
                cardWidthFactor: widget.cardWidthFactor,
              ),
              Positioned(
                top: spacing.verticalSm,
                right: spacing.verticalSm,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _previewControl(
                      Icons.photo_library_outlined,
                      () => _pick(ImageSource.gallery),
                    ),
                    const HorizontalGap.small(),
                    _previewControl(
                      Icons.photo_camera_outlined,
                      () => _pick(ImageSource.camera),
                    ),
                    if (_background != null) ...[
                      const HorizontalGap.small(),
                      _previewControl(
                        Icons.close,
                        () => setState(() => _background = null),
                      ),
                    ],
                  ],
                ),
              ),
              if (_sharing)
                // Legibility scrim over an arbitrary user photo - a fixed dark
                // veil is intentional here (like the brand colours below), not
                // a themeable surface token.
                const Positioned.fill(
                  child: ColoredBox(
                    color: Colors.black38,
                    child: Center(child: CircularProgressIndicator.adaptive()),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  /// A circular share-destination icon button with a caption underneath.
  Widget _destination({
    required String label,
    required Widget child,
    required VoidCallback onTap,
    Gradient? gradient,
    Color? color,
  }) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        DecoratedBox(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: gradient,
            color: color,
          ),
          child: Material(
            color: Colors.transparent,
            shape: const CircleBorder(),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: _sharing ? null : onTap,
              child: SizedBox(
                width: ShareSheet._destinationDiameter,
                height: ShareSheet._destinationDiameter,
                child: Center(child: child),
              ),
            ),
          ),
        ),
        const VerticalGap.small(),
        AppText.bodySmall(label, context: context),
      ],
    );
  }

  /// Small circular control overlaid on the preview. The scrim + white icon are
  /// intentional fixed values for legibility over any background photo, not
  /// theme surface tokens.
  Widget _previewControl(IconData icon, VoidCallback onTap) {
    return Material(
      color: Colors.black54,
      shape: const CircleBorder(),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: context.appDimensions.paddingMedium,
          child: Icon(icon, size: 20, color: Colors.white),
        ),
      ),
    );
  }
}
