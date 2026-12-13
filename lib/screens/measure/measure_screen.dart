import 'dart:io';

import 'package:dgputt/design_system/app_button.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/horizontal_gap.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/providers/measure_provider.dart';
import 'package:dgputt/providers/setting_provider.dart';
import 'package:dgputt/screens/measure/backends/arcore_measure_backend.dart';
import 'package:dgputt/screens/measure/backends/arkit_native_measure_backend.dart';
import 'package:dgputt/screens/measure/backends/measure_ar_backend.dart';
import 'package:dgputt/screens/measure/measure_ar_session.dart';
import 'package:dgputt/screens/measure/widgets/measure_camera_permission_view.dart';
import 'package:dgputt/screens/measure/widgets/measure_distance_readout.dart';
import 'package:dgputt/screens/measure/widgets/measure_instruction_banner.dart';
import 'package:dgputt/screens/measure/widgets/measure_nudge_controls.dart';
import 'package:dgputt/screens/measure/widgets/measure_surface_control.dart';
import 'package:dgputt/screens/measure/widgets/measure_tracking_warning.dart';
import 'package:dgputt/utils/super_admin.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

/// Full-screen AR tool that draws distance rings (4–15 m) on the green
/// around a calibrated basket so the user can place physical markers for
/// putting stations. Session-local: all state is discarded on exit.
class MeasureScreen extends StatelessWidget {
  const MeasureScreen({super.key});

  @override
  Widget build(BuildContext context) {
    // The entry icon is already gated to platforms with AR support; this is
    // a last-resort guard so no AR code runs elsewhere.
    if (!Platform.isIOS && !Platform.isAndroid) {
      return Scaffold(
        appBar: AppBar(title: AppText.heading2('Measure', context: context)),
        body: Center(
          child: AppText.body(
            'Measure requires a phone with AR support.',
            context: context,
          ),
        ),
      );
    }
    return ChangeNotifierProvider<MeasureProvider>(
      create: (context) => MeasureProvider()
        ..setUseMeters(
          Provider.of<SettingsProvider>(context, listen: false).units ==
              'Meter',
        ),
      child: const _MeasureView(),
    );
  }
}

class _MeasureView extends StatefulWidget {
  const _MeasureView();

  @override
  State<_MeasureView> createState() => _MeasureViewState();
}

class _MeasureViewState extends State<_MeasureView>
    with WidgetsBindingObserver {
  MeasureArBackend? _backend;
  MeasureArSession? _session;

  /// Whether the post-calibration nudge pad is open (the "Adjust" toggle) -
  /// the re-nudge path when the walk-around check shows the vertical line
  /// sliding off the pole.
  bool _adjustAfterCalibration = false;

  /// Whether the surface indicator is expanded into its explanation.
  bool _surfacePanelOpen = false;

  @override
  void initState() {
    super.initState();
    // Keep the screen awake while measuring - the phone stays in hand for
    // minutes at a time.
    WakelockPlus.enable();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Neither backend surfaces a native interruption callback to Dart
    // (the native ARKit view does not forward sessionWasInterrupted;
    // the ARCore view pauses/resumes silently with the activity). We
    // instead watch the app lifecycle: backgrounding (calls, app switches,
    // Control Center / quick settings) is the dominant interruption cause
    // and delivers `paused`. On resume, the session continues from its last
    // known state - if the phone moved meanwhile the rings may be
    // misaligned, so we flag it and warn (no-op unless calibrated).
    if (state == AppLifecycleState.paused) {
      Provider.of<MeasureProvider>(context, listen: false).flagInterruption();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_session == null) {
      final backend = Platform.isIOS
          ? ArkitNativeMeasureBackend()
          : ArcoreMeasureBackend();
      _backend = backend;
      _session = MeasureArSession(
        provider: Provider.of<MeasureProvider>(context, listen: false),
        colors: MeasureSceneColors(
          circleOne: context.appColors.primary,
          ring: context.appColors.onCtaPrimary,
          // Printed on the dot, so it contrasts with the disc rather than
          // the grass - black in both themes.
          observationLabel: Colors.black,
          // Dot colours read as trustworthiness, which field testing showed
          // is the reverse of the evidence hierarchy that seemed obvious:
          // over tall grass a fitted plane sits on the canopy and is
          // confidently wrong, so it is the least trustworthy source, not
          // the most. Grey says "no real measurement reached here" rather
          // than grading it; green and gold mark readings that actually
          // touched something.
          observationMapped: context.appColors.textMuted,
          observationDepth: context.appColors.success,
          observationEstimated: context.appColors.primary,
        ),
        backend: backend,
      );
    }
  }

  @override
  void dispose() {
    // Wakelock stays enabled: the app turns it on app-wide from the Putt
    // landing screen, so only the AR session is torn down here.
    WidgetsBinding.instance.removeObserver(this);
    _session?.dispose();
    super.dispose();
  }

  void _onNudge(MeasureNudgeDirection direction) {
    switch (direction) {
      case MeasureNudgeDirection.away:
        _session?.nudgeOrigin(forwardSteps: 1);
      case MeasureNudgeDirection.toward:
        _session?.nudgeOrigin(forwardSteps: -1);
      case MeasureNudgeDirection.left:
        _session?.nudgeOrigin(rightSteps: -1);
      case MeasureNudgeDirection.right:
        _session?.nudgeOrigin(rightSteps: 1);
    }
  }

  void _recalibrate() {
    setState(() {
      _adjustAfterCalibration = false;
      _surfacePanelOpen = false;
    });
    _session?.recalibrate();
  }

  /// Only the super admins get the field-test/standard switch; everyone
  /// else is on the standard view with no way out of it.
  bool get _canSwitchView =>
      isSuperAdmin(FirebaseAuth.instance.currentUser?.uid);

  void _toggleLidar(MeasureProvider provider) {
    provider.toggleLidar();
    _session?.setLidarEnabled(provider.lidarEnabled);
  }

  void _toggleFieldTestView(MeasureProvider provider) {
    provider.toggleFieldTestView();
    // Dots carry their radius in their geometry and are only revisited when
    // a reading lands in their own cell, so the already-placed ones have to
    // be rebuilt for the switch to reach the whole scene at once.
    _session?.refreshObservationView();
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<MeasureProvider>();
    final colors = context.appColors;
    return Scaffold(
      backgroundColor: colors.background,
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: colors.surfaceMuted,
        elevation: 0,
        iconTheme: IconThemeData(color: colors.textPrimary),
        title: AppText.heading2('Measure', context: context),
        actions: [
          if (_canSwitchView)
            IconButton(
              tooltip: !provider.lidarSupported
                  ? 'No LiDAR scanner on this device'
                  : provider.lidarEnabled
                  ? 'LiDAR on - tap to measure without it'
                  : 'LiDAR off - tap to measure with it',
              icon: Icon(
                provider.lidarActive ? Icons.sensors : Icons.sensors_off,
                color: provider.lidarActive
                    ? colors.success
                    : colors.textPrimary,
              ),
              // Nothing to compare on a phone with no scanner, so the
              // control stays visible but inert rather than vanishing and
              // leaving an admin wondering where it went.
              onPressed: provider.lidarSupported
                  ? () => _toggleLidar(provider)
                  : null,
            ),
          if (_canSwitchView)
            IconButton(
              tooltip: provider.fieldTestView
                  ? 'Field-test view - tap for the standard view'
                  : 'Standard view - tap for the field-test view',
              icon: Icon(
                provider.fieldTestView ? Icons.science : Icons.science_outlined,
                color: provider.fieldTestView
                    ? colors.primary
                    : colors.textPrimary,
              ),
              onPressed: () => _toggleFieldTestView(provider),
            ),
        ],
      ),
      body: provider.sessionFailed
          ? MeasureCameraPermissionView(reason: provider.sessionFailure)
          : Stack(
              children: [
                Positioned.fill(child: _backend!.buildView()),
                // Screen-center aiming cue: the surface-locked reticle is
                // rendered natively at the ground hit under this point.
                if (provider.calibration == MeasureCalibration.uncalibrated)
                  Center(
                    child: Icon(
                      Icons.filter_center_focus,
                      color: colors.onCtaPrimary,
                    ),
                  ),
                SafeArea(
                  child: Padding(
                    padding: context.appDimensions.paddingPage,
                    child: Column(
                      children: [
                        _buildBanner(provider),
                        if (provider.isCalibrated &&
                            provider.sessionInterrupted) ...[
                          const VerticalGap.small(),
                          const MeasureTrackingWarning(
                            kind: MeasureWarningKind.interrupted,
                          ),
                        ] else if (provider.isCalibrated &&
                            !provider.fieldTestView &&
                            provider.showTrackingWarning) ...[
                          const VerticalGap.small(),
                          const MeasureTrackingWarning(),
                        ] else if (provider.isCalibrated &&
                            provider.originHeightWarning) ...[
                          const VerticalGap.small(),
                          const MeasureTrackingWarning(
                            kind: MeasureWarningKind.originHeight,
                          ),
                        ],
                        if (provider.isCalibrated &&
                            provider.fieldTestView) ...[
                          const VerticalGap.small(),
                          MeasureSurfaceControl(
                            measuredCells: provider.measuredCells,
                            sampleAttempts: provider.sampleAttempts,
                            sampleHits: provider.sampleHits,
                            rejectionRate: provider.sampleRejectionRate,
                            planeHitsSeen: provider.planeHitsSeen,
                            depthHitsSeen: provider.depthHitsSeen,
                            pointHitsSeen: provider.pointHitsSeen,
                            groundDrift: provider.groundDrift,
                            expanded: _surfacePanelOpen,
                            onToggle: () => setState(
                              () => _surfacePanelOpen = !_surfacePanelOpen,
                            ),
                          ),
                        ],
                        const Spacer(),
                        if (provider.isCalibrated &&
                            provider.userDistanceMeters != null) ...[
                          // Follows the distance on its own listenable, so
                          // the rest of the overlay is not rebuilt at
                          // tick rate.
                          ValueListenableBuilder<double?>(
                            valueListenable: provider.userDistance,
                            builder: (context, meters, _) => meters == null
                                ? const SizedBox.shrink()
                                : MeasureDistanceReadout(
                                    meters: meters,
                                    useMeters: provider.useMeters,
                                  ),
                          ),
                          const VerticalGap.small(),
                        ],
                        ..._buildControls(provider),
                      ],
                    ),
                  ),
                ),
              ],
            ),
    );
  }

  Widget _buildBanner(MeasureProvider provider) {
    final colors = context.appColors;
    if (provider.isCalibrated) {
      // The field-test view keeps the scene clear for gathering data.
      if (provider.fieldTestView) return const SizedBox.shrink();
      return const MeasureInstructionBanner(
        title: 'Walk the green and place a marker at each ring.',
        message: 'Gold line drifting off the pole? Tap Adjust or Recalibrate.',
      );
    }

    if (provider.isAdjusting) {
      final String status;
      final Color statusColor;
      if (provider.tracking != MeasureTracking.normal) {
        status = 'Tracking limited - hold steady…';
        statusColor = colors.warning;
      } else if (!provider.deviceSteady) {
        status = 'Hold the phone still to confirm…';
        statusColor = colors.warning;
      } else {
        status = 'Ready to confirm';
        statusColor = colors.success;
      }
      return MeasureInstructionBanner(
        title: 'Nudge until the gold line overlays the pole.',
        message:
            'Use the arrows to line the vertical line up with the center '
            'pole. Walk around the basket to check it stays on the pole '
            'from other angles, then tap Confirm.',
        status: status,
        statusColor: statusColor,
      );
    }

    final String status;
    final Color statusColor;
    if (!provider.hasGroundPlane) {
      status = 'Finding the ground - move the phone slowly…';
      statusColor = colors.warning;
    } else if (!provider.hasAdequatePlane) {
      status = 'Scan more of the ground around the basket…';
      statusColor = colors.warning;
    } else if (provider.tracking != MeasureTracking.normal) {
      status = 'Tracking limited - hold steady…';
      statusColor = colors.warning;
    } else if (!provider.reticleLocked) {
      status = 'Aim at the ground by the pole base…';
      statusColor = colors.warning;
    } else if (!provider.deviceSteady) {
      status = 'Hold the phone still to set the origin…';
      statusColor = colors.warning;
    } else {
      status = 'Ready';
      statusColor = colors.success;
    }
    return MeasureInstructionBanner(
      title: 'Stand close and aim at the base of the center pole.',
      message:
          'From about 1–1.5 m away, aim down at the pole base, then tap Set origin.',
      status: status,
      statusColor: statusColor,
    );
  }

  List<Widget> _buildControls(MeasureProvider provider) {
    if (provider.isCalibrated) {
      return [
        if (_adjustAfterCalibration) ...[
          MeasureNudgeControls(onNudge: _onNudge),
          const VerticalGap.small(),
        ],
        Row(
          children: [
            Expanded(
              child: AppButton.secondary(
                label: _adjustAfterCalibration ? 'Done' : 'Adjust',
                onPressed: () => setState(
                  () => _adjustAfterCalibration = !_adjustAfterCalibration,
                ),
              ),
            ),
            const HorizontalGap.small(),
            Expanded(
              child: AppButton.secondary(
                label: 'Recalibrate',
                onPressed: _recalibrate,
              ),
            ),
          ],
        ),
      ];
    }

    if (provider.isAdjusting) {
      final confirming = provider.calibration == MeasureCalibration.confirming;
      return [
        MeasureNudgeControls(onNudge: _onNudge),
        const VerticalGap.small(),
        AppButton.primary(
          label: 'Confirm',
          width: double.infinity,
          disabled: !provider.canConfirm,
          isLoading: confirming,
          onPressed: provider.canConfirm
              ? () => _session?.confirmOrigin()
              : null,
        ),
        AppButton.text(label: 'Start over', onPressed: _recalibrate),
      ];
    }

    return [
      AppButton.primary(
        label: 'Set origin',
        width: double.infinity,
        disabled: !provider.canSetOrigin,
        onPressed: provider.canSetOrigin ? () => _session?.dropOrigin() : null,
      ),
    ];
  }
}
