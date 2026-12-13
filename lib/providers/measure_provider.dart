import 'package:dgputt/services/measure_ar_types.dart';
import 'package:dgputt/services/measure_geometry.dart';
import 'package:flutter/foundation.dart';

/// Calibration lifecycle of the Measure AR session.
enum MeasureCalibration {
  /// No origin yet - the surface-locked reticle follows the ground and the
  /// user aims it at the pole base.
  uncalibrated,

  /// A coarse origin was dropped; the user nudges it until the vertical
  /// line overlays the pole.
  adjusting,

  /// Confirm was tapped; the origin is being averaged over a short window
  /// of still frames.
  confirming,

  /// Origin locked - rings are drawn and the user is measuring.
  calibrated,
}

/// Camera tracking quality, mapped from ARKit's `ARTrackingState`.
enum MeasureTracking { initializing, normal, limited, notAvailable }

/// Session state for the Measure AR tool.
///
/// Session-local only: nothing here is persisted - all state is discarded
/// when the screen is closed. There is intentionally no marker collection;
/// the user places physical markers on the grass, the app only draws rings.
class MeasureProvider extends ChangeNotifier {
  MeasureCalibration _calibration = MeasureCalibration.uncalibrated;
  MeasureTracking _tracking = MeasureTracking.initializing;
  bool _hasGroundPlane = false;
  bool _hasAdequatePlane = false;
  bool _reticleLocked = false;
  bool _deviceSteady = false;
  bool _sessionFailed = false;
  MeasureArFailureReason _sessionFailure =
      MeasureArFailureReason.cameraPermission;
  bool _interrupted = false;
  bool _originHeightWarning = false;
  final ValueNotifier<double?> _userDistance = ValueNotifier(null);
  bool _useMeters = true;
  int _measuredCells = 0;
  int _sampleAttempts = 0;
  int _sampleHits = 0;
  double _groundDrift = 0;
  int _planeHitsSeen = 0;
  int _depthHitsSeen = 0;
  int _pointHitsSeen = 0;
  bool _fieldTestView = false;
  bool _lidarSupported = false;
  bool _lidarEnabled = true;

  MeasureCalibration get calibration => _calibration;
  MeasureTracking get tracking => _tracking;
  bool get hasGroundPlane => _hasGroundPlane;

  /// True once ground evidence is strong enough to calibrate against: a
  /// sizeable detected plane, or a stable cluster of observed depth hits.
  bool get hasAdequatePlane => _hasAdequatePlane;

  /// True while the aiming reticle is locked onto an observed ground
  /// surface (detected plane geometry or ARCore depth, not an infinite
  /// plane extension or feature estimate), so a dropped origin sits on real
  /// geometry.
  bool get reticleLocked => _reticleLocked;

  /// True while the device is (near) still. Confirm is gated on this:
  /// confirming mid-movement is the biggest single accuracy killer.
  bool get deviceSteady => _deviceSteady;

  /// True when the camera's height above the origin ground plane at
  /// Confirm was implausible for a standing user - the ground plane is
  /// probably wrong and the user should recalibrate.
  bool get originHeightWarning => _originHeightWarning;

  /// True when the AR session failed to start - most commonly because
  /// camera permission was denied.
  bool get sessionFailed => _sessionFailed;

  /// Why the session failed, meaningful only while [sessionFailed] - picks
  /// the failure explainer's copy.
  MeasureArFailureReason get sessionFailure => _sessionFailure;

  /// True after the app was backgrounded (a call, app switch, or Control
  /// Center) while calibrated. ARKit resumes from its last known state, but
  /// if the phone moved during the interruption the world anchors - and so
  /// the rings - can be silently misaligned. For a measurement tool that's
  /// the worst failure mode, so we surface a blocking warning until the user
  /// recalibrates. Stays true until [reset].
  bool get sessionInterrupted => _interrupted;

  /// Live line-of-sight distance from the base of the basket to the marked
  /// ground point straight below the phone, or null while uncalibrated.
  double? get userDistanceMeters => _userDistance.value;

  /// The same distance as its own listenable, so the readout can follow it
  /// at tick rate without rebuilding the rest of the Measure overlay.
  /// Listeners of the provider itself only hear about it when the distance
  /// appears or disappears.
  ValueListenable<double?> get userDistance => _userDistance;

  bool get useMeters => _useMeters;

  /// Trusted 1 m grid cells behind the interpolated surface, shown in the
  /// coverage indicator.
  int get measuredCells => _measuredCells;

  /// Field-test counters: ground samples attempted while measuring, and how
  /// many returned a usable hit.
  int get sampleAttempts => _sampleAttempts;
  int get sampleHits => _sampleHits;

  /// How far the modelled ground has lifted away from the real ground since
  /// Confirm, in metres. Positive means the marks now sit above the grass.
  double get groundDrift => _groundDrift;

  /// Hit kinds the runtime has returned while sampling, counted whether or
  /// not they won selection. Zero depth and point hits over a whole session
  /// means this device is not producing them on this terrain at all.
  int get planeHitsSeen => _planeHitsSeen;
  int get depthHitsSeen => _depthHitsSeen;
  int get pointHitsSeen => _pointHitsSeen;

  /// Share of attempted samples the runtime could not read at all, 0–1.
  /// High means the phone is looking at ground it cannot resolve.
  double get sampleRejectionRate => _sampleAttempts == 0
      ? 0
      : (_sampleAttempts - _sampleHits) / _sampleAttempts;

  /// Whether the scene renders the field-test presentation: full-size
  /// observation dots captioned with their spread, plus the sampling
  /// diagnostics card. Off for everyone but the super admins, who see the
  /// standard view by default and opt in.
  bool get fieldTestView => _fieldTestView;

  /// Whether this device has a LiDAR scanner. False on every non-Pro
  /// iPhone and on Android, where the switch has nothing to toggle.
  bool get lidarSupported => _lidarSupported;

  /// Whether LiDAR is switched on. Defaults to on: where the hardware
  /// exists it is the better ground source, and the switch exists to turn
  /// it off for comparison rather than to opt into it.
  bool get lidarEnabled => _lidarEnabled;

  /// Whether LiDAR is actually feeding the surface - hardware present and
  /// not switched off.
  bool get lidarActive => _lidarSupported && _lidarEnabled;

  /// The coarse origin may only drop once the reticle sits on real observed
  /// ground and a detected plane is big enough, with normal tracking.
  bool get canSetOrigin =>
      _hasGroundPlane &&
      _hasAdequatePlane &&
      _reticleLocked &&
      _deviceSteady &&
      _tracking == MeasureTracking.normal;

  /// Confirm locks the nudged origin - only meaningful while adjusting,
  /// with normal tracking and a still device (the averaging window rejects
  /// motion anyway; this keeps the button honest).
  bool get canConfirm =>
      _calibration == MeasureCalibration.adjusting &&
      _deviceSteady &&
      _tracking == MeasureTracking.normal;

  bool get isAdjusting =>
      _calibration == MeasureCalibration.adjusting ||
      _calibration == MeasureCalibration.confirming;

  bool get isCalibrated => _calibration == MeasureCalibration.calibrated;

  bool get showTrackingWarning =>
      _tracking == MeasureTracking.limited ||
      _tracking == MeasureTracking.notAvailable;

  void setUseMeters(bool useMeters) {
    if (_useMeters == useMeters) return;
    _useMeters = useMeters;
    notifyListeners();
  }

  void setTracking(MeasureTracking tracking) {
    if (_tracking == tracking) return;
    _tracking = tracking;
    notifyListeners();
  }

  void setGroundPlaneDetected({required bool adequate}) {
    if (_hasGroundPlane && _hasAdequatePlane == adequate) return;
    _hasGroundPlane = true;
    _hasAdequatePlane = adequate;
    notifyListeners();
  }

  void setReticleLock(bool locked) {
    if (_reticleLocked == locked) return;
    _reticleLocked = locked;
    notifyListeners();
  }

  void setDeviceSteady(bool steady) {
    if (_deviceSteady == steady) return;
    _deviceSteady = steady;
    notifyListeners();
  }

  void setGroundDrift(double meters) {
    if (_groundDrift == meters) return;
    _groundDrift = meters;
    notifyListeners();
  }

  void setOriginHeightWarning(bool warning) {
    if (_originHeightWarning == warning) return;
    _originHeightWarning = warning;
    notifyListeners();
  }

  void setLidarSupported(bool supported) {
    if (_lidarSupported == supported) return;
    _lidarSupported = supported;
    notifyListeners();
  }

  void toggleLidar() {
    _lidarEnabled = !_lidarEnabled;
    notifyListeners();
  }

  void toggleFieldTestView() {
    _fieldTestView = !_fieldTestView;
    notifyListeners();
  }

  /// Coverage and sampling result from the session's periodic surface
  /// update.
  void setSurfaceState({
    required int measuredCells,
    required int sampleAttempts,
    required int sampleHits,
    required int planeHitsSeen,
    required int depthHitsSeen,
    required int pointHitsSeen,
  }) {
    if (_measuredCells == measuredCells &&
        _sampleAttempts == sampleAttempts &&
        _sampleHits == sampleHits &&
        _planeHitsSeen == planeHitsSeen &&
        _depthHitsSeen == depthHitsSeen &&
        _pointHitsSeen == pointHitsSeen) {
      return;
    }
    _measuredCells = measuredCells;
    _sampleAttempts = sampleAttempts;
    _sampleHits = sampleHits;
    _planeHitsSeen = planeHitsSeen;
    _depthHitsSeen = depthHitsSeen;
    _pointHitsSeen = pointHitsSeen;
    notifyListeners();
  }

  /// Coarse origin dropped - fine-tune (nudge + vertical line) begins.
  void startAdjusting() {
    _calibration = MeasureCalibration.adjusting;
    notifyListeners();
  }

  /// Confirm tapped; the averaging window is in flight.
  void startConfirming() {
    _calibration = MeasureCalibration.confirming;
    notifyListeners();
  }

  /// The averaging window failed (phone moved) - back to adjusting so the
  /// user can hold still and confirm again.
  void confirmFailed() {
    _calibration = MeasureCalibration.adjusting;
    notifyListeners();
  }

  /// Origin locked - rings are drawn and measuring begins. The origin's
  /// world coordinates stay in the session; the UI only needs the stage.
  void setCalibrated() {
    _calibration = MeasureCalibration.calibrated;
    notifyListeners();
  }

  void setSessionFailed(MeasureArFailureReason reason) {
    if (_sessionFailed) return;
    _sessionFailed = true;
    _sessionFailure = reason;
    notifyListeners();
  }

  /// Flag that the session was interrupted while calibrated. No-op before
  /// calibration - there are no rings to distrust yet.
  void flagInterruption() {
    if (_interrupted || !isCalibrated) return;
    _interrupted = true;
    notifyListeners();
  }

  void setUserDistance(double? meters) {
    final current = _userDistance.value;
    if (current == meters) return;
    // Only changes the readout would actually show are worth a rebuild:
    // the tick runs far faster than the displayed digits change.
    if (current != null &&
        meters != null &&
        MeasureGeometry.formatLiveDistance(current, useMeters: _useMeters) ==
            MeasureGeometry.formatLiveDistance(meters, useMeters: _useMeters)) {
      return;
    }
    _userDistance.value = meters;
    if ((current == null) != (meters == null)) notifyListeners();
  }

  /// Recalibrate / start over: drop the origin, rings and learned surface,
  /// clear any interruption flag, keep plane/tracking state.
  void reset() {
    _calibration = MeasureCalibration.uncalibrated;
    _interrupted = false;
    _originHeightWarning = false;
    _userDistance.value = null;
    _reticleLocked = false;
    _measuredCells = 0;
    _sampleAttempts = 0;
    _sampleHits = 0;
    _groundDrift = 0;
    _planeHitsSeen = 0;
    _depthHitsSeen = 0;
    _pointHitsSeen = 0;
    notifyListeners();
  }

  @override
  void dispose() {
    _userDistance.dispose();
    super.dispose();
  }
}
