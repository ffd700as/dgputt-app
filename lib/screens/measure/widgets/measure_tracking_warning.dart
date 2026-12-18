import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/screens/measure/widgets/measure_overlay_card.dart';
import 'package:material_ui/material_ui.dart';

/// Which trust problem the warning describes.
enum MeasureWarningKind {
  /// ARKit tracking dropped below `normal`, so rings may have drifted
  /// until it recovers.
  trackingLimited,

  /// The app was backgrounded while calibrated and ARKit resumed from its
  /// last state - if the phone moved, the rings are misaligned and the
  /// user should recalibrate.
  interrupted,

  /// The phone's height above the origin ground plane at Confirm was
  /// implausible for a standing user - the ground plane is probably wrong.
  originHeight,
}

/// Warns that the drawn rings may no longer be trustworthy.
class MeasureTrackingWarning extends StatelessWidget {
  const MeasureTrackingWarning({
    super.key,
    this.kind = MeasureWarningKind.trackingLimited,
  });

  final MeasureWarningKind kind;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final message = switch (kind) {
      MeasureWarningKind.interrupted =>
        'The app was interrupted - the rings may have shifted. Recalibrate '
            'to be sure of your measurements.',
      MeasureWarningKind.trackingLimited =>
        'Tracking is limited - measurements may be off until it recovers. '
            'Keep the basket and ground in view, or Recalibrate.',
      MeasureWarningKind.originHeight =>
        'The phone height above the origin looks off - the ground may have '
            'been detected wrong. Recalibrate if the rings look misplaced.',
    };
    return MeasureOverlayCard(
      child: AppText.bodySmall(
        message,
        context: context,
        color: colors.warning,
        fontWeight: FontWeight.w600,
      ),
    );
  }
}
