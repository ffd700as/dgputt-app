import 'package:dgputt/components/games/share/share_composer.dart';
import 'package:dgputt/design_system/app_colors_theme.dart';
import 'package:material_ui/material_ui.dart';

/// The shared rendering frame every share card is drawn in: a fixed 1080x1350
/// logical canvas, scaled to fit whatever box it's given, with the viewer's
/// theme and text-size settings held out.
///
/// A share card is a social image, not app UI. It must look identical for
/// everyone: the colour tokens are locked to the light palette so surfaces and
/// game accents don't flip in dark mode, and text scaling is pinned so two
/// phones showing the same session export the same picture. Cards author
/// themselves at [canvasWidth] x [canvasHeight] and read as designed in the
/// small preview and the 1080px render alike.
class ShareCardFrame extends StatelessWidget {
  const ShareCardFrame({super.key, required this.child});

  /// Card content, laid out against the logical canvas.
  final Widget child;

  /// Logical design canvas - 4:5 portrait (matches
  /// [ShareComposer.cardAspectRatio]).
  static const double canvasWidth = 1080;
  static const double canvasHeight = 1350;

  @override
  Widget build(BuildContext context) {
    final base = Theme.of(context);
    // Only the colour extension is swapped, so no FlutterView is needed (the
    // off-screen render tree has no View ancestor).
    final extensions =
        List<ThemeExtension<dynamic>>.from(base.extensions.values)
          ..removeWhere((e) => e is AppColorsTheme)
          ..add(AppColorsTheme.light());
    return Theme(
      data: base.copyWith(extensions: extensions),
      child: MediaQuery(
        data: MediaQuery.of(context).copyWith(textScaler: TextScaler.noScaling),
        child: Builder(
          builder: (context) => AspectRatio(
            aspectRatio: ShareComposer.cardAspectRatio,
            child: FittedBox(
              fit: BoxFit.contain,
              child: SizedBox(
                width: canvasWidth,
                height: canvasHeight,
                child: child,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
