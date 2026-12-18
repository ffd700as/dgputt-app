import 'dart:io';

import 'package:material_ui/material_ui.dart';

/// The 9:16 background layer that sits behind the square [ShareCard].
///
/// When [image] is provided it's filled to cover (auto-filled to 9:16, no
/// manual cropping). Otherwise [asset] is shown, so a shareable card is zero
/// taps away - surfaces with their own artwork (the monthly recap) pass it, the
/// rest get the standard dgputt background.
class ShareBackground extends StatelessWidget {
  const ShareBackground({super.key, this.image, this.asset = defaultAsset});

  /// The standard dgputt share background.
  static const String defaultAsset = 'assets/images/share_background.jpg';

  final File? image;
  final String asset;

  @override
  Widget build(BuildContext context) {
    if (image != null) {
      return Image.file(
        image!,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => _DefaultBackground(asset: asset),
      );
    }
    return _DefaultBackground(asset: asset);
  }
}

/// Branded background image, with a rendered gradient fallback if the asset
/// ever fails to load.
class _DefaultBackground extends StatelessWidget {
  const _DefaultBackground({required this.asset});

  final String asset;

  @override
  Widget build(BuildContext context) {
    return Image.asset(
      asset,
      fit: BoxFit.cover,
      errorBuilder: (_, __, ___) => const _RenderedBackground(),
    );
  }
}

/// Code-drawn fallback so a background always renders even without the asset.
class _RenderedBackground extends StatelessWidget {
  const _RenderedBackground();

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF1B1B1B), Color(0xFF2E2A16), Color(0xFF121109)],
          stops: [0.0, 0.55, 1.0],
        ),
      ),
      child: Opacity(
        opacity: 0.05,
        child: Image.asset(
          'assets/images/dgp_only_logo.png',
          repeat: ImageRepeat.repeat,
          scale: 5.0,
          alignment: Alignment.topLeft,
        ),
      ),
    );
  }
}
