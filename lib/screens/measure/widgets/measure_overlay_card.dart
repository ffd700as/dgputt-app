import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:material_ui/material_ui.dart';

/// Translucent card scaffold shared by the Measure overlay widgets (banner,
/// warnings, distance readout, surface control) - one home for the
/// surface/padding/radius styling instead of a copy per widget.
class MeasureOverlayCard extends StatelessWidget {
  const MeasureOverlayCard({
    super.key,
    required this.child,
    this.fullWidth = true,
  });

  final Widget child;

  /// The distance readout hugs its content; everything else spans the page.
  final bool fullWidth;

  @override
  Widget build(BuildContext context) {
    final dimensions = context.appDimensions;
    return Container(
      width: fullWidth ? double.infinity : null,
      padding: dimensions.paddingCard,
      decoration: BoxDecoration(
        color: context.appColors.surfaceMutedStrong,
        borderRadius: BorderRadius.circular(dimensions.radiusCard),
      ),
      child: child,
    );
  }
}
