import 'dart:io';

import 'package:dgputt/design_system/app_button.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/services/measure_ar_support.dart';
import 'package:dgputt/services/measure_ar_types.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

/// Replaces the AR view when the session cannot start. Android can report
/// three distinct reasons ([MeasureArFailureReason]) - camera permission
/// denied, Google Play Services for AR missing/declined (installable), or
/// the device's hardware failing ARCore's compatibility check outright
/// (not installable) - each with its own explainer so a genuinely
/// incapable phone is never told to wait for an install prompt that will
/// never come. iOS only ever reports camera permission.
class MeasureCameraPermissionView extends StatelessWidget {
  const MeasureCameraPermissionView({
    super.key,
    this.reason = MeasureArFailureReason.cameraPermission,
  });

  final MeasureArFailureReason reason;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final dimensions = context.appDimensions;
    return Center(
      child: Padding(
        padding: dimensions.paddingPage,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(_iconFor(reason), color: colors.textMuted),
            const VerticalGap.medium(),
            AppText.heading2(
              _headingFor(reason),
              context: context,
              textAlign: TextAlign.center,
            ),
            const VerticalGap.small(),
            AppText.body(
              _bodyFor(reason),
              context: context,
              textAlign: TextAlign.center,
            ),
            const VerticalGap.large(),
            if (reason == MeasureArFailureReason.cameraPermission)
              AppButton.primary(
                label: 'Open Settings',
                // iOS deep-links straight to the app's settings page; on
                // Android that scheme doesn't exist, so the native side
                // opens the app-details settings intent instead.
                onPressed: () => Platform.isAndroid
                    ? MeasureArSupport.openAppSettings()
                    : launchUrl(Uri.parse('app-settings:')),
              )
            else
              AppButton.primary(
                label: 'Go back',
                onPressed: () => Navigator.of(context).pop(),
              ),
          ],
        ),
      ),
    );
  }

  IconData _iconFor(MeasureArFailureReason reason) => switch (reason) {
    MeasureArFailureReason.cameraPermission => Icons.videocam_off_outlined,
    MeasureArFailureReason.arCoreUnavailable => Icons.view_in_ar_outlined,
    MeasureArFailureReason.deviceIncompatible => Icons.not_interested,
  };

  String _headingFor(MeasureArFailureReason reason) => switch (reason) {
    MeasureArFailureReason.cameraPermission => 'Camera access needed',
    MeasureArFailureReason.arCoreUnavailable => 'AR needs an update',
    MeasureArFailureReason.deviceIncompatible => 'AR not supported',
  };

  String _bodyFor(MeasureArFailureReason reason) => switch (reason) {
    MeasureArFailureReason.cameraPermission =>
      'Measure uses the camera to draw distance rings on the green around '
          'your basket. Allow camera access in Settings to use it.',
    MeasureArFailureReason.arCoreUnavailable =>
      'Measure needs Google Play Services for AR. Install or update it '
          'when prompted, then open Measure again.',
    MeasureArFailureReason.deviceIncompatible =>
      "This phone's hardware doesn't support AR, so Measure can't run "
          'here.',
  };
}
