import 'dart:async';
import 'dart:math';
import 'dart:ui' show Color;

import 'package:dgputt/providers/measure_provider.dart';
import 'package:dgputt/screens/measure/backends/measure_ar_backend.dart';
import 'package:dgputt/services/measure_ar_types.dart';
import 'package:dgputt/services/measure_geometry.dart';
import 'package:dgputt/services/measure_ground_hit_filter.dart';
import 'package:dgputt/services/measure_observation_grid.dart';
import 'package:dgputt/services/measure_surface_field.dart';
import 'package:vector_math/vector_math_64.dart';

/// Colors for the native AR nodes, resolved from DS tokens by the screen
/// so no colours are hardcoded in the Flutter layer.
class MeasureSceneColors {
  const MeasureSceneColors({
    required this.circleOne,
    required this.ring,
    required this.observationLabel,
    required this.observationMapped,
    required this.observationDepth,
    required this.observationEstimated,
  });

  /// Gold accent for the Circle 1 ring, its label, the reticle/base marker
  /// and the vertical pole line (`context.appColors.primary`).
  final Color circleOne;

  /// Neutral bright colour for the other rings and labels
  /// (`context.appColors.onCtaPrimary`).
  final Color ring;

  /// Caption colour for the observation dots, which sits ON the disc and so
  /// has to contrast against it rather than the grass.
  final Color observationLabel;

  /// Observation-dot colours by evidence class: a reading off a fitted
  /// surface, a depth reading, a tracked point.
  ///
  /// These are not a strength ramp. A fitted surface laid over tall grass is
  /// the *least* trustworthy source for measuring ground, so its colour
  /// should read as "nothing was really measured here" rather than as a
  /// grade.
  final Color observationMapped;
  final Color observationDepth;
  final Color observationEstimated;
}

/// Drives the AR session for the Measure tool: plane detection, the
/// surface-locked aiming reticle, origin fine-tuning, the learned ground
/// surface, and the ring/label/marker scene.
///
/// All AR runtime access goes through [MeasureArBackend], so this one
/// driver runs unchanged on ARKit (iOS) and ARCore (Android); the screen
/// picks the backend and renders overlay state from [MeasureProvider].
///
/// Calibration is aim-only: the user stands ~1–1.5 m from the basket, aims
/// the reticle at the pole base, drops a coarse origin, nudges it until the
/// vertical line overlays the pole, walks around to verify, then Confirms.
///
/// Surface note (field-test build): the green's ground is interpolated
/// point-by-point from the observation grid ([MeasureSurfaceField]) - no
/// shape family, no fit. Heights come straight from the ground samples
/// (observed screen-center raycasts) the user collects while walking, with
/// inverse-distance weighting between measured cells and flat extrapolation
/// beyond them, so terrain a parametric fit would have flattened or domed
/// now renders as measured. Ring radii and the distance readout are
/// **line-of-sight** distances: the straight 3D line from the base of the
/// basket to a ground point - for the readout, the marked spot straight
/// below the phone. The surface only decides where that ground point sits;
/// nothing is integrated along the terrain. On flat ground this reduces to
/// the plain horizontal distance. Every ring is
/// drawn as chord segments following that surface, present for every sector
/// from calibration on: sections sitting on interpolated ground render
/// bright, sections whose height is extrapolated render dim - one continuous
/// ring that only brightens as it's covered, no separate tube/arc geometry
/// and no height step at the walked/unwalked boundary. Gold dots mark
/// populated cells in a fixed 1 m square grid, each captioned with that
/// cell's observation spread in centimetres so field tests can see which
/// readings to trust. Their horizontal positions never move; accepted
/// observations only refine each cell's height, and unobserved cells remain
/// blank. LiDAR/depth-mesh draping is out of scope; everything here runs on
/// camera + motion.
///
/// Accuracy note: world tracking accumulates drift as the user walks the
/// green (a 15 m radius means ~30 m of walking) and degrades when the
/// ground is low-texture or the basket leaves frame. Drift over the 15 m
/// radius is the limiting factor - that is a platform/hardware limit, not
/// a bug. The tracking warning + vertical-line check + Recalibrate flow
/// exists precisely for this.
///
/// The whole scene hangs off a single `measure_root` node. Android follows a
/// dedicated ARCore world anchor at the basket, which adapts to world-map
/// corrections without inheriting a growing plane's moving center. ARKit's
/// plugin backend re-projects from the detected plane anchor instead.
///
/// Raycast note: both backends expose only a screen-center hit-test poll
/// that prefers real detected-plane hits over estimated ones;
/// [_updateReticle] is the seam where a native tracked raycast would plug
/// in. The same hit tests double as ground samples for the surface model
/// while measuring.
class MeasureArSession {
  MeasureArSession({
    required this.provider,
    required this.colors,
    required this.backend,
  }) {
    backend.onPlaneChanged = _onPlaneChanged;
    backend.onPlaneRemoved = _onPlaneRemoved;
    backend.onTrackingChanged = (state) {
      provider.setTracking(switch (state) {
        MeasureArTrackingState.normal => MeasureTracking.normal,
        MeasureArTrackingState.limited => MeasureTracking.limited,
        MeasureArTrackingState.notAvailable => MeasureTracking.notAvailable,
      });
    };
    // A failed session pauses permanently; the most common cause is denied
    // camera permission, so the screen swaps to the permission explainer.
    backend.onSessionFailed = provider.setSessionFailed;
    backend.onReady = () {
      // The runtime only knows whether it has a depth sensor once its
      // session is up, so capability reaches the UI here rather than at
      // construction, and the user's current choice is pushed back down.
      provider.setLidarSupported(backend.supportsBulkGroundSampling);
      backend.setBulkGroundSampling(provider.lidarEnabled);
      _tick ??= Timer.periodic(_tickInterval, (_) => _onTick());
    };
  }

  final MeasureProvider provider;
  final MeasureSceneColors colors;
  final MeasureArBackend backend;

  Timer? _tick;
  bool _updating = false;

  // ---- Scene node names ----

  static const String _rootName = 'measure_root';
  static const String _reticleName = 'measure_reticle';

  /// Stance marker pieces, all children of the root, so an origin
  /// correction carries them exactly as it carries the observation dots and
  /// `recalibrate` removes them with the rest of the subtree. The two gap
  /// fillers are radial-line stubs that close the ends of the span the
  /// circles occupy.
  static const String _stanceInnerCircleName = 'measure_stance_inner';
  static const String _stanceOuterCircleName = 'measure_stance_outer';
  static const String _stanceCrossAlongName = 'measure_stance_cross_along';
  static const String _stanceCrossAcrossName = 'measure_stance_cross_across';
  static const String _radialGapInnerName = 'measure_radial_gap_inner';
  static const String _radialGapOuterName = 'measure_radial_gap_outer';

  // ---- Tunable constants (adjust on-device, on real grass) ----

  /// Session tick. Fast enough that the reticle feels glued to the ground
  /// while aiming; each tick is 1–2 method-channel round trips.
  static const Duration _tickInterval = Duration(milliseconds: 80);

  /// Confirm origin averaging: samples × interval ≈ 0.4 s of stillness.
  static const int _confirmSampleCount = 8;
  static const Duration _confirmSampleInterval = Duration(milliseconds: 50);

  /// Max horizontal camera wobble across confirm samples before the attempt
  /// is rejected as "phone was moving".
  static const double _confirmMaxSpreadMeters = 0.03;

  /// A detected plane must be at least this big before Set origin unlocks -
  /// a freshly-detected sliver gives a poor ground height.
  static const double _minCalibrationPlaneExtentMeters = 0.5;

  /// Device speed below which the phone counts as "held still".
  static const double _maxSteadySpeedMetersPerSecond = 0.2;

  /// One nudge-button tap moves the origin this far in the ground plane.
  static const double _nudgeStepMeters = 0.01;

  /// Reticle / base marker: a small flat gold disc with a fine crosshair
  /// and center dot as the actual alignment target, wrapped in a thin
  /// faint ring for visibility at a distance. The disc stays translucent
  /// so the real pole base and grass show through while centering.
  static const double _markerDiscRadiusMeters = 0.05;
  static const double _markerDiscAlpha = 0.65;
  static const double _markerRingInnerRadiusMeters = 0.06;
  static const double _markerRingOuterRadiusMeters = 0.066;
  static const double _markerRingAlpha = 0.4;
  static const double _markerCrosshairLengthMeters = 0.08;
  static const double _markerCrosshairWidthMeters = 0.003;
  static const double _markerDotRadiusMeters = 0.006;
  static const double _markerDetailAlpha = 0.9;

  /// Ground correction applied to the origin at Confirm, and only there.
  ///
  /// The user lines the reticle up with the pole base through whatever grows
  /// around it, so the confirmed point tends to sit on top of the vegetation
  /// rather than on the soil. The aim hits gathered while they were lining
  /// it up already cover the ground around the basket, so the lowest
  /// corroborated level among them reads the ground the basket actually
  /// stands on far better than the single aimed point does.
  ///
  /// Read across a footprint wide enough to span a real basket base, and
  /// bounded: a correction larger than [_maxBasketGroundDropMeters] means
  /// the aim hits disagree with the aimed point badly enough that trusting
  /// them would be worse than ignoring them.
  static const double _basketBaseRadiusMeters = 0.5;
  static const int _minBasketGroundSamples = 5;
  static const double _maxBasketGroundDropMeters = 0.25;

  /// Thin vertical line rising from the origin - the primary centering
  /// check: the user nudges until it overlays the visible pole shaft.
  static const double _verticalLineHeightMeters = 1.5;
  static const double _verticalLineRadiusMeters = 0.0025;

  /// Ring band widths. Chords centre the band on the ring radius, so the
  /// band straddles the labelled distance by half its width (≤ 2 cm).
  static const double _circleOneRingWidthMeters = 0.04;
  static const double _ringWidthMeters = 0.02;

  /// Alpha for measured ring sectors / guide lines - translucent overlay,
  /// not paint. Provisional (prior-based) ring sectors are much dimmer so
  /// an estimated ring is clearly distinct from a measured one.
  static const double _ringAlpha = 0.65;
  static const double _provisionalRingAlpha = 0.25;
  static const double _lineAlpha = 0.6;

  /// Vertical extrusion of ground geometry. Kept tiny so rings and the
  /// base marker hug the ground instead of hovering above it.
  static const double _groundGeometryHeightMeters = 0.004;

  /// Observation-grid dots. Sized for the field-test view: large enough to
  /// read a quality figure off from standing height, which matters more
  /// there than keeping the ring segments beneath them unobscured.
  ///
  /// The standard view prints no caption, so the dot has nothing to carry
  /// and shrinks to a plain coverage mark that leaves the ring segments
  /// under it visible.
  static const double _observationDotRadiusMeters = 0.033;
  static const double _plainObservationDotRadiusMeters = 0.016;
  static const double _observationDotAlpha = 0.9;
  static const double _observationDotLiftMeters = 0.006;

  /// Cells still settling render faint: their height can still move either
  /// way, so they read as coverage-in-progress rather than a committed
  /// measurement. Once a cell locks it snaps to full opacity.
  static const double _provisionalObservationDotAlpha = 0.3;

  double get _observationDotRadius => provider.fieldTestView
      ? _observationDotRadiusMeters
      : _plainObservationDotRadiusMeters;

  /// Per-dot quality caption: the cell's observation spread in whole
  /// centimetres, printed inside the disc itself.
  ///
  /// The disc is a cylinder centred on its own lift, so it occupies half of
  /// [_groundGeometryHeightMeters] above that. The caption must clear the
  /// disc's top face, or it renders inside the solid and z-fights instead of
  /// reading cleanly from above.
  static const double _observationLabelLiftMeters =
      _observationDotLiftMeters + _groundGeometryHeightMeters / 2 + 0.002;

  /// The caption is scaled to fit across the disc. Sized for the longest
  /// caption expected ("12cm"); shorter ones simply sit with more margin, so
  /// every dot renders at the same text size.
  static const int _observationLabelMaxChars = 4;

  /// Fraction of the disc's diameter the caption may span, leaving a margin
  /// so glyphs do not touch the rim.
  static const double _observationLabelFitFraction = 0.82;

  /// Rendered cap height of the text geometry, in the local units its
  /// glyphs are authored at - used to centre the caption on the disc.
  static const double _textGlyphHeightUnits = 36;

  /// Caption scale that fits [_observationLabelMaxChars] across the disc.
  double get _observationLabelScale =>
      (_observationDotRadiusMeters * 2 * _observationLabelFitFraction) /
      (_observationLabelMaxChars * backend.textCharacterWidthUnits);

  /// Radial ground line from the basket through the phone position out to
  /// the outermost ring, split into chord segments that follow the fitted
  /// surface.
  static const double _radialLineLengthMeters = 15;
  static const double _radialLineWidthMeters = 0.012;
  static const int _radialSegmentCount = 5;

  /// Rings are drawn as chord segments on the fitted surface: 4 chords per
  /// 45° sector (11.25° each). Endpoint radii are inflated by half the
  /// chord sag so the polyline straddles the true circle (±0.24% of radius
  /// ≈ ±3.6 cm at 15 m).
  /// Target arc length for a ring chord out to Circle 1, matching the 1 m
  /// observation grid so a ring never cuts across terrain the surface knows
  /// about. A fixed count per ring made outer rings coarser than the data
  /// behind them - at 15 m a 32-chord ring sampled height every 2.9 m and
  /// skipped two out of every three cells.
  static const double _targetChordLengthMeters = 1.0;

  /// Surface learning: every Nth tick a screen-center hit test becomes a
  /// ground sample; refits are throttled and skipped when nothing new
  /// arrived. Raw hits populate the fixed observation grid; only its current
  /// one-point-per-cell snapshot reaches the fitted surface.
  static const int _sampleTickStride = 2;
  static const double _maxSampleHitDistanceMeters = 6;

  /// How far the user must move before ring occlusion is re-evaluated. What
  /// is hidden depends only on where the eye is, so it need only be redone
  /// when the eye actually moves.
  static const double _occlusionReviewDistanceMeters = 0.3;

  /// Sight-line buckets for occlusion. About 5.6 degrees each, so at ring
  /// distances a bucket spans roughly one chord - fine enough that unrelated
  /// chords do not hide each other, coarse enough that a chord and the
  /// ground in front of it land together.
  static const int _occlusionBearingBuckets = 64;

  /// Dead band on the elevation-angle test, so a chord sitting right on the
  /// horizon does not strobe as the user sways. Also biases toward drawing:
  /// the ground model is only metre-resolution, and wrongly hiding a chord
  /// the user can see is worse than drawing one they cannot.
  static const double _occlusionHysteresis = 0.02;

  /// How far the user must move before the flat ground captions are turned
  /// to face them again. Roughly a stride - small enough that the numbers
  /// never read sideways, large enough that standing still costs nothing.
  static const double _labelReaimDistanceMeters = 0.75;

  static const int _aimHitBufferSize = 40;
  // One second limits visible height lag to roughly one walking stride while
  // still batching the hundreds of ring-chord transform updates.
  static const Duration _surfaceRefitInterval = Duration(seconds: 1);

  /// Scene nodes are only re-transformed when they move at least this much,
  /// so late-session refits (tiny fit changes, many nodes) stay cheap.
  static const double _sceneUpdateEpsilonMeters = 0.008;

  /// Primary text scale, readable from across the green.
  static const double _labelScale = 0.012;

  /// Gap between a ring's line and the label baseline - small, so the ring
  /// line underlines the numbers.
  static const double _labelRingGapMeters = 0.05;

  /// The elevation sub-label renders smaller and sits to the right of the
  /// distance label on the same reading baseline.
  static const double _altitudeLabelScale = _labelScale * 0.35;
  static const double _altitudeLabelRightGapMeters = 0.002;

  /// Flip hysteresis margins (unchanged from v1.1); the flip is referenced
  /// to the circle boundary and triggers only outside the ring, so the
  /// label reads correctly while the user crouches AT the circle placing a
  /// marker and flips back only once they are clearly beyond it.
  static const double _labelFlipEnterMargin = 0.45;
  static const double _labelFlipExitMargin = 0.15;

  /// Lifts above the fitted surface to avoid z-fighting between coplanar
  /// geometry (ground < radial line < ring chords < crosshair/labels).
  static const double _ringLiftMeters = 0.002;
  static const double _arcLiftMeters = 0.003;
  static const double _markerDetailLiftMeters = 0.004;
  static const double _labelLiftMeters = 0.008;

  /// Below this distance from the basket the user's bearing is undefined
  /// (they are standing over the origin) - guide line and labels hold.
  static const double _minBearingDistanceMeters = 0.5;

  /// Stance marker: two circles lying flat on the ground along the radial
  /// line, tangent to each other exactly at the measured point, so the
  /// point is pinched between them instead of being covered by a disc. The
  /// smaller circle is the one between the point and the basket.
  static const double _stanceInnerCircleDiameterMeters = 0.10;
  static const double _stanceOuterCircleDiameterMeters = 0.22;

  /// Arm length of the small cross straddling the tangent point.
  static const double _stanceCrossLengthMeters = 0.04;

  /// Nominal box length the gap fillers are modelled at; each one is scaled
  /// to its real span by [_segmentTransform], the same way ring chords are.
  static const double _radialGapNominalLengthMeters = 1;

  /// How far the projected point must move before the stance marker is
  /// rebuilt. A hand never stops moving, so without a dead band the marker
  /// would spend channel calls every tick on sub-visible jitter. One
  /// centimetre matches the readout's own resolution.
  static const double _stanceMoveEpsilonMeters = 0.01;

  /// A plane only counts as "ground below" a point when its center sits at
  /// least this far under it, so the search never picks a coplanar or
  /// slightly-higher patch (e.g. the origin's own plane when re-attaching).
  static const double _groundPlaneMinDropMeters = 0.3;

  /// Anchor re-projection corrections up to this apply immediately (normal
  /// plane refinement). Larger deltas are single-frame noise until a second
  /// consecutive revision agrees - then it's a genuine relocalization.
  static const double _maxOriginCorrectionMeters = 0.25;
  static const double _originJumpConfirmMeters = 0.10;

  /// When the origin's anchor plane is merged away, only rebind to a plane
  /// whose height is plausibly the same ground; otherwise stay unanchored
  /// and hold the last world position rather than follow a wrong plane.
  static const double _maxRebindHeightDeltaMeters = 0.4;

  // ---- Session state ----

  /// World-space horizontal plane anchors, by anchor identifier.
  final Map<String, MeasureArPlane> _planes = {};

  /// Ring label nodes, laid flat and re-oriented toward the user each tick.
  final List<_RingLabel> _labels = [];

  /// Ring chord segments, keyed `ring|sector|chord` - every pair exists
  /// from calibration on; coverage only flips a chord's style. Never
  /// removed until recalibration.
  final Map<String, _ChordSegment> _chords = {};

  /// Fixed 1 m square observation grid, anchored with the basket at the
  /// centre of its origin cell. Only cells containing accepted real hits
  /// are rendered.
  final MeasureObservationGrid _observationGrid = MeasureObservationGrid();
  final Map<MeasureObservationCellId, String> _observationDots = {};

  /// Per-cell quality caption node names and the text each currently shows,
  /// so a settling cell only replaces its caption when the rounded value
  /// actually changes.
  final Map<MeasureObservationCellId, String> _observationLabels = {};
  final Map<MeasureObservationCellId, String> _observationLabelText = {};

  /// Evidence class and lock state each dot is currently drawn for, so its
  /// material is only rewritten when one of them actually changes.
  final Map<MeasureObservationCellId, (MeasureObservationSource, bool)>
  _observationDotStyle = {};

  /// Camera ground position when the captions were last aimed at the reader.
  Vector3? _lastLabelAimCamera;

  /// Camera position when ring occlusion was last evaluated.
  Vector3? _lastOcclusionCamera;

  /// Phone height above the ground at Confirm, and the last reported drift
  /// against it. The phone stays a roughly fixed height above the real grass
  /// as the user walks, so comparing that against the height the *model*
  /// puts under them measures how far the two have come apart - which is
  /// exactly the symptom of marks lifting off the ground.
  double? _calibrationCameraHeight;
  double _reportedGroundDrift = 0;

  /// Change in drift worth pushing to the UI, so a continuously moving
  /// camera does not notify on every tick.
  static const double _groundDriftReportStepMeters = 0.05;

  /// Radial guide line segment node names (chords following the surface).
  final List<String> _radialSegments = [];
  bool _radialLineVisible = false;
  bool _ringsDrawn = false;

  /// Ground surface interpolated from the observation grid.
  final MeasureSurfaceField _surface = MeasureSurfaceField();
  DateTime? _lastRefitAt;

  /// Field-test counters: how many screen-center samples were taken while
  /// measuring, and how many produced a usable ground hit. The gap is what
  /// the runtime could not read at all - the ratio says whether the sampling
  /// gates are earning their strictness.
  int _sampleAttempts = 0;
  int _sampleHits = 0;

  /// Every hit kind the runtime has returned while sampling, counted whether
  /// or not it won selection - the field-test view of what this device can
  /// actually see on this terrain.
  final Map<MeasureArHitKind, int> _hitKindsSeen = {};
  int _tickCount = 0;

  /// Close-range ground hits collected while aiming, used to seed the
  /// surface model at Confirm so the first rings aren't blind.
  final List<_AimHit> _aimHits = [];

  /// Origin placement needs several agreeing observed hits. This is stricter
  /// than surface learning because a bad origin biases every measurement.
  static const double _originMinSurfaceNormalUp = 0.9;
  final MeasureGroundHitFilter _originHitFilter = MeasureGroundHitFilter(
    minSurfaceNormalUp: _originMinSurfaceNormalUp,
  );

  /// Fallback for terrain the runtime will never fit a plane to (roots,
  /// needles, rocky dirt): bare observed points, admitted only as a tight,
  /// sustained cluster. Deliberately stricter than [_originHitFilter] -
  /// these hits carry no fitted surface, so temporal agreement is the only
  /// evidence that they describe stable ground and not a passing twig.
  final MeasureGroundHitFilter _observedPointFilter = MeasureGroundHitFilter(
    requiredSamples: 8,
    maxHorizontalSpreadMeters: 0.05,
    maxVerticalSpreadMeters: 0.03,
    accepts: (hit) => hit.onObservedPoint,
  );

  /// Whether the scene root at the basket ground center exists; the marker,
  /// vertical line, rings, labels, arcs and radial line are children
  /// positioned relative to it.
  bool _rootAdded = false;

  /// Stance marker state. [_stanceLocal] is the last applied tangent point
  /// in root-local coordinates, kept so an unmoved phone costs no channel
  /// call. [_radialSegmentHidden] mirrors which fixed radial segments the
  /// circles are currently blanking, so only real changes cross the
  /// channel and so the line can be restored intact.
  bool _stanceAdded = false;
  bool _stanceVisible = false;
  Vector3? _stanceLocal;
  final List<bool> _radialSegmentHidden = [];

  /// Surface-locked aiming reticle, moved to the screen-center ground hit
  /// every tick while uncalibrated.
  bool _reticleAdded = false;
  bool _reticleVisible = false;
  Vector3? _reticleWorld;
  String? _reticleAnchorId;
  bool _reticleOnRealGround = false;

  /// Current world-space origin and the ground-plane anchor it is
  /// expressed against (`origin = anchorTransform · originLocal`).
  Vector3? _originWorld;
  String? _originAnchorId;
  Vector3? _originLocal;

  /// Large re-projection target awaiting confirmation by a second
  /// consecutive plane revision before it moves the scene.
  Vector3? _pendingOriginJump;

  /// Last camera pose/sample, for nudge directions and the steadiness gate.
  Matrix4? _lastPose;
  Vector3? _lastTickCamera;
  DateTime? _lastTickTime;

  /// Last applied guide bearing, to skip no-op channel updates.
  double? _lastBearing;

  // ---- Scene update batching ----

  /// Node changes waiting to cross the platform channel as one batch.
  ///
  /// A surface refit restates hundreds of ring chords at once, and each one
  /// used to be its own channel message. Queued changes now go out together
  /// in a single `applyNodeUpdates` call at the end of the current
  /// synchronous run (a microtask), which is also before any awaited AR
  /// query in the tick resumes.
  final List<MeasureArNodeUpdate> _pendingNodeUpdates = [];
  bool _nodeFlushScheduled = false;

  void _queueNodeUpdate(MeasureArNodeUpdate update) {
    _pendingNodeUpdates.add(update);
    if (_nodeFlushScheduled) return;
    _nodeFlushScheduled = true;
    scheduleMicrotask(_flushNodeUpdates);
  }

  void _flushNodeUpdates() {
    _nodeFlushScheduled = false;
    if (_pendingNodeUpdates.isEmpty) return;
    final batch = List<MeasureArNodeUpdate>.of(_pendingNodeUpdates);
    _pendingNodeUpdates.clear();
    backend.applyNodeUpdates(batch);
  }

  // Positions are copied because callers may keep mutating the vector they
  // passed in before the batch is flushed. Transforms are always freshly
  // composed, so they are queued as-is.
  void _setPosition(String name, Vector3 position) => _queueNodeUpdate(
    MeasureArNodeUpdate(name: name, position: Vector3.copy(position)),
  );

  void _setTransform(String name, Matrix4 transform) =>
      _queueNodeUpdate(MeasureArNodeUpdate(name: name, transform: transform));

  void _setHidden(String name, bool hidden) =>
      _queueNodeUpdate(MeasureArNodeUpdate(name: name, hidden: hidden));

  void _setMaterial(String name, MeasureArMaterial material) =>
      _queueNodeUpdate(MeasureArNodeUpdate(name: name, material: material));

  /// Creating or removing a node flushes first, so it lands after every
  /// change queued before it - an update can never reach a node that does
  /// not exist yet, nor overwrite a node that was replaced since.
  void _addNode({
    required String name,
    MeasureArGeometry? geometry,
    String? parentName,
    Vector3? position,
    Matrix4? transform,
    bool hidden = false,
  }) {
    _flushNodeUpdates();
    backend.addNode(
      name: name,
      geometry: geometry,
      parentName: parentName,
      position: position,
      transform: transform,
      hidden: hidden,
    );
  }

  void _removeNode(String name) {
    _flushNodeUpdates();
    backend.removeNode(name);
  }

  void _onPlaneChanged(MeasureArPlane plane) {
    _planes[plane.id] = plane;
    provider.setGroundPlaneDetected(
      adequate: _planes.values.any(
        (p) => p.extentMeters >= _minCalibrationPlaneExtentMeters,
      ),
    );

    // Re-project the scene from the ARKit plane-anchored origin: when ARKit
    // refines or relocalizes the ground plane, the marker/line/rings follow
    // instead of keeping the stale placement-time position. Small
    // corrections apply immediately; a large jump must be confirmed by a
    // second consecutive revision landing in the same place, so one noisy
    // plane pose can't teleport the rings.
    if (backend.supportsPlaneOriginReprojection &&
        plane.id == _originAnchorId &&
        _originLocal != null) {
      final reprojected = plane.transform.transform3(
        Vector3.copy(_originLocal!),
      );
      _applyOriginCorrection(reprojected);
    }
  }

  /// Moves the origin toward [target], holding back anything large enough to
  /// be a relocalization rather than a refinement until a second consecutive
  /// reading agrees.
  ///
  /// Every observation dot, ring and label is a child of the scene root, so
  /// a correction here moves the entire measured scene at once. A single
  /// noisy pose must never be able to lift the whole green off the ground.
  void _applyOriginCorrection(Vector3 target) {
    final current = _originWorld;
    if (current == null ||
        (target - current).length <= _maxOriginCorrectionMeters) {
      _pendingOriginJump = null;
      _moveOriginTo(target);
      return;
    }
    final pending = _pendingOriginJump;
    if (pending != null &&
        (target - pending).length <= _originJumpConfirmMeters) {
      _pendingOriginJump = null;
      _moveOriginTo(target);
      return;
    }
    _pendingOriginJump = target;
  }

  /// The ground-plane anchor can be removed when the platform merges
  /// coplanar planes - routine as the user walks. Re-express the origin
  /// against the best surviving plane so re-projection keeps working.
  void _onPlaneRemoved(String planeId) {
    _planes.remove(planeId);
    if (!backend.supportsPlaneOriginReprojection) return;
    if (planeId != _originAnchorId) return;
    _originAnchorId = null;
    _originLocal = null;
    final origin = _originWorld;
    if (origin != null) _attachOriginToPlane(origin);
  }

  /// Drops the coarse origin at the reticle's current ground hit - the
  /// reticle is a live surface point, so the origin is born on real
  /// geometry with no Y offset. Fine-tuning (nudge + vertical line) starts.
  void dropOrigin() {
    final origin = _reticleWorld;
    if (origin == null || !_reticleOnRealGround) return;
    _hideReticle();
    _originWorld = origin;
    if (backend.supportsWorldOriginAnchor) {
      unawaited(backend.setOriginAnchor(origin));
    }
    final anchorId = _reticleAnchorId;
    if (anchorId != null && _planes.containsKey(anchorId)) {
      _bindOriginToAnchor(anchorId, origin);
    } else {
      _attachOriginToPlane(origin);
    }
    _drawPendingScene(origin);
    provider.startAdjusting();
  }

  /// Nudges the origin in the horizontal ground plane by whole
  /// [_nudgeStepMeters] steps, screen-relative: [forwardSteps] > 0 moves it
  /// away from the user (screen-up), [rightSteps] > 0 to the user's right.
  /// The scene root moves with it, so the marker, vertical line and (after
  /// Confirm) rings all update live.
  void nudgeOrigin({int rightSteps = 0, int forwardSteps = 0}) {
    final origin = _originWorld;
    final pose = _lastPose;
    if (origin == null || pose == null) return;
    final delta = MeasureGeometry.screenNudgeWorldDelta(
      cameraPose: pose,
      rightMeters: rightSteps * _nudgeStepMeters,
      forwardMeters: forwardSteps * _nudgeStepMeters,
    );
    final moved = origin + delta;
    _originWorld = moved;
    if (backend.supportsWorldOriginAnchor) {
      unawaited(backend.setOriginAnchor(moved));
    }
    if (_rootAdded) _setPosition(_rootName, moved);
    // Re-express against the anchor so later re-projections keep the nudge.
    final anchorId = _originAnchorId;
    if (anchorId != null) _bindOriginToAnchor(anchorId, moved);
  }

  /// Locks the nudged origin: samples its tracked anchor position over ~0.4 s
  /// while the phone is still and uses the mean, so a single jittery frame
  /// doesn't set the origin. Then seeds the surface model and draws the rings.
  Future<void> confirmOrigin() async {
    if (_originWorld == null) return;
    provider.startConfirming();

    final cameraSamples = <Vector3>[];
    final originSamples = <Vector3>[];
    for (var i = 0; i < _confirmSampleCount; i++) {
      final pose = await backend.cameraPose();
      final origin = backend.supportsWorldOriginAnchor
          ? await backend.originAnchorPosition() ?? _originWorld
          : _originWorld;
      if (pose == null || origin == null) {
        provider.confirmFailed();
        return;
      }
      cameraSamples.add(pose.getTranslation());
      originSamples.add(Vector3.copy(origin));
      await Future.delayed(_confirmSampleInterval);
    }
    // Averaging only cancels noise if the phone actually sat still.
    if (MeasureGeometry.maxHorizontalSpreadMeters(cameraSamples) >
        _confirmMaxSpreadMeters) {
      provider.confirmFailed();
      return;
    }

    final origin = MeasureGeometry.averagePosition(originSamples);
    // Settle the basket onto the ground once, here. Every height in the
    // session is measured against this point, so it is fixed from now on -
    // a reference that keeps moving is worse than one slightly off, because
    // everything already recorded shifts with it.
    origin.y -= _basketGroundDrop(origin);
    _originWorld = origin;
    if (backend.supportsWorldOriginAnchor) {
      await backend.setOriginAnchor(origin);
    }
    if (_rootAdded) _setPosition(_rootName, origin);
    final anchorId = _originAnchorId;
    if (anchorId != null) _bindOriginToAnchor(anchorId, origin);

    // Implausible camera height = the "ground" is probably not the ground
    // (bench, basket tray, mis-detected plane). Warn, don't block.
    final cameraHeight =
        MeasureGeometry.averagePosition(cameraSamples).y - origin.y;
    provider.setOriginHeightWarning(
      !MeasureGeometry.isPlausibleCameraHeight(cameraHeight),
    );
    // Reference for the drift readout: how far the phone sat above the
    // ground when the scene was known to be correct.
    _calibrationCameraHeight = cameraHeight;

    _seedSurfaceSamples(origin);
    _drawRings();
    _applySurface();
    provider.setCalibrated();
  }

  /// How far below the aimed origin the surrounding ground actually sits,
  /// from the aim hits gathered while the user was centering the marker.
  ///
  /// Takes the median of the lowest third rather than the single lowest
  /// reading: vegetation only ever reads high, so low is the direction to
  /// trust, but one stray hit into a gap must not drop the whole scene.
  double _basketGroundDrop(Vector3 origin) {
    final nearby = <double>[
      for (final hit in _aimHits)
        if (MeasureGeometry.horizontalDistanceMeters(
              x1: hit.world.x,
              z1: hit.world.z,
              x2: origin.x,
              z2: origin.z,
            ) <=
            _basketBaseRadiusMeters)
          hit.world.y,
    ];
    if (nearby.length < _minBasketGroundSamples) return 0;
    nearby.sort();
    final lowest = nearby.take(max(3, nearby.length ~/ 3)).toList();
    final drop = origin.y - lowest[lowest.length ~/ 2];
    if (drop <= 0) return 0;
    return min(drop, _maxBasketGroundDropMeters);
  }

  /// Clears the origin scene and the learned surface so the user can
  /// calibrate again - the recovery path when tracking drift makes the
  /// rings visibly wrong, and the "Start over" path while adjusting. The
  /// reticle resumes on the next tick.
  void recalibrate() {
    _labels.clear();
    _chords.clear();
    _observationGrid.clear();
    _observationDots.clear();
    _observationLabels.clear();
    _observationLabelText.clear();
    _observationDotStyle.clear();
    _lastLabelAimCamera = null;
    _lastOcclusionCamera = null;
    _calibrationCameraHeight = null;
    _reportedGroundDrift = 0;
    _radialSegments.clear();
    _radialSegmentHidden.clear();
    _radialLineVisible = false;
    _ringsDrawn = false;
    _stanceAdded = false;
    _stanceVisible = false;
    _stanceLocal = null;
    _originWorld = null;
    _originAnchorId = null;
    _originLocal = null;
    _pendingOriginJump = null;
    _lastBearing = null;
    _surface.clear();
    _lastRefitAt = null;
    _sampleAttempts = 0;
    _sampleHits = 0;
    _hitKindsSeen.clear();
    _aimHits.clear();
    _originHitFilter.clear();
    _observedPointFilter.clear();
    backend.clearOriginAnchor();
    // Removing the root removes its whole subtree natively (one channel
    // call instead of one per node); the reticle lives outside the root
    // and survives recalibration.
    if (_rootAdded) {
      _rootAdded = false;
      _removeNode(_rootName);
    }
    provider.reset();
  }

  void dispose() {
    _tick?.cancel();
    _tick = null;
    _pendingNodeUpdates.clear();
    backend.clearOriginAnchor();
    backend.dispose();
  }

  /// Ground plane at/below [position]: the nearest detected horizontal
  /// plane meaningfully below it, falling back to the lowest detected
  /// plane. Used to re-attach the origin when its anchor is merged away.
  MapEntry<String, MeasureArPlane>? _groundPlaneBelow(Vector3 position) {
    if (_planes.isEmpty) return null;
    MapEntry<String, MeasureArPlane>? best;
    double bestDistance = double.infinity;
    for (final entry in _planes.entries) {
      if (entry.value.center.y >= position.y - _groundPlaneMinDropMeters) {
        continue;
      }
      final distance = MeasureGeometry.horizontalDistanceMeters(
        x1: position.x,
        z1: position.z,
        x2: entry.value.center.x,
        z2: entry.value.center.z,
      );
      if (distance < bestDistance) {
        bestDistance = distance;
        best = entry;
      }
    }
    return best ??
        _planes.entries.reduce(
          (a, b) => a.value.center.y <= b.value.center.y ? a : b,
        );
  }

  /// Best ground hit: observed ground first (detected plane geometry, then
  /// ARCore depth) before infinite plane extensions and feature estimates.
  /// This keeps the reticle on real surface data when Pixel devices expose
  /// both depth and a stale/sliding infinite plane.
  MeasureArHit? _bestGroundHit(List<MeasureArHit> hits) {
    final observedPreference = backend.prefersDepthHits
        ? const [
            MeasureArHitKind.depth,
            MeasureArHitKind.planeGeometry,
            MeasureArHitKind.planeExtent,
          ]
        : const [
            MeasureArHitKind.planeGeometry,
            MeasureArHitKind.planeExtent,
            MeasureArHitKind.depth,
          ];
    final preference = [
      ...observedPreference,
      MeasureArHitKind.planeInfinite,
      MeasureArHitKind.estimated,
      MeasureArHitKind.featurePoint,
    ];
    for (final kind in preference) {
      for (final hit in hits) {
        if (hit.kind == kind) return hit;
      }
    }
    return null;
  }

  /// Reference placement deliberately keeps the former strict surface-angle
  /// requirement. Calibrated grid sampling accepts the broader 45 degree
  /// native hit set, but those hits must not destabilize the basket origin.
  bool _qualifiesForOrigin(MeasureArHit hit) =>
      hit.onRealGeometry &&
      (hit.surfaceNormalUp == null ||
          hit.surfaceNormalUp! >= _originMinSurfaceNormalUp);

  /// Promotes the best lockable hit in [hits] to trusted ground once it
  /// clears the stability gate for its evidence class: fitted surfaces go
  /// through [_originHitFilter], and failing those, bare observed points go
  /// through the stricter [_observedPointFilter] - the path that makes
  /// calibration possible where no plane will ever be fitted. The idle
  /// filter is cleared so a run of one class never counts toward the other.
  ///
  /// Each class picks its own best candidate rather than deferring to the
  /// overall ranking: an infinite-plane hit outranks observed points but can
  /// never lock, so letting it win here would starve the fallback exactly on
  /// the broken terrain it exists for.
  MeasureArHit? _stableGroundHit(List<MeasureArHit> hits) {
    final planar = _bestGroundHit([
      for (final hit in hits)
        if (_qualifiesForOrigin(hit)) hit,
    ]);
    if (planar != null) {
      _observedPointFilter.clear();
      return _originHitFilter.add(planar);
    }
    _originHitFilter.clear();
    final observed = _bestGroundHit([
      for (final hit in hits)
        if (hit.onObservedPoint) hit,
    ]);
    if (observed != null) return _observedPointFilter.add(observed);
    _observedPointFilter.clear();
    return null;
  }

  /// Expresses [origin] in [anchorId]'s local frame so later anchor
  /// refinements can re-project it.
  void _bindOriginToAnchor(String anchorId, Vector3 origin) {
    if (!backend.supportsPlaneOriginReprojection) return;
    final plane = _planes[anchorId];
    if (plane == null) return;
    // Re-expressing the origin makes any pending jump target stale.
    _pendingOriginJump = null;
    _originAnchorId = anchorId;
    _originLocal = Matrix4.inverted(
      plane.transform,
    ).transform3(Vector3.copy(origin));
  }

  /// Binds [origin] to the best ground plane at/below it - used when the
  /// reticle hit carried no anchor and when the original anchor was merged
  /// away.
  void _attachOriginToPlane(Vector3 origin) {
    // The origin sits ON the ground, so search from slightly above it.
    final ground = _groundPlaneBelow(origin + Vector3(0, 0.5, 0));
    if (ground == null) return;
    // A candidate at a very different height is not the same ground (bench,
    // lower terrace, mis-detection) - staying unanchored and holding the
    // last world position beats following a wrong plane's pose updates.
    if ((ground.value.center.y - origin.y).abs() >
        _maxRebindHeightDeltaMeters) {
      return;
    }
    _bindOriginToAnchor(ground.key, origin);
  }

  /// Moves the scene root when the anchored origin is re-projected. Only
  /// position moves - ring circles are rotation-invariant and label/line
  /// orientation is recomputed from world bearings every tick.
  void _moveOriginTo(Vector3 origin) {
    final current = _originWorld;
    if (current == null || (origin - current).length < 0.001) return;
    _originWorld = origin;
    if (_rootAdded) _setPosition(_rootName, origin);
    // The eye sits at camera − origin in the scene's frame, so moving the
    // origin changes every sight line even with the camera still: what is
    // hidden behind what must be re-evaluated on the next tick.
    _lastOcclusionCamera = null;
  }

  /// Marker geometry shared by the aiming reticle and the placed base
  /// marker: flat gold disc, thin faint ring, fine crosshair + center dot.
  /// All pieces are coplanar with the ground (squat cylinders/boxes with
  /// tiny z-fighting lifts), so the marker cannot visually hover.
  void _addMarkerNodes(String prefix, String parentName) {
    final tint = colors.circleOne;
    _addNode(
      name: '${prefix}_disc',
      parentName: parentName,
      geometry: MeasureArCylinder(
        radius: _markerDiscRadiusMeters,
        height: _groundGeometryHeightMeters,
        material: _flatMaterial(tint, transparency: _markerDiscAlpha),
      ),
      position: Vector3(0, _ringLiftMeters, 0),
    );
    _addNode(
      name: '${prefix}_ring',
      parentName: parentName,
      geometry: MeasureArTube(
        innerRadius: _markerRingInnerRadiusMeters,
        outerRadius: _markerRingOuterRadiusMeters,
        height: _groundGeometryHeightMeters,
        material: _flatMaterial(tint, transparency: _markerRingAlpha),
      ),
      position: Vector3(0, _ringLiftMeters, 0),
    );
    _addNode(
      name: '${prefix}_crosshair_x',
      parentName: parentName,
      geometry: MeasureArBox(
        width: _markerCrosshairLengthMeters,
        height: _groundGeometryHeightMeters,
        length: _markerCrosshairWidthMeters,
        material: _flatMaterial(tint, transparency: _markerDetailAlpha),
      ),
      position: Vector3(0, _markerDetailLiftMeters, 0),
    );
    _addNode(
      name: '${prefix}_crosshair_z',
      parentName: parentName,
      geometry: MeasureArBox(
        width: _markerCrosshairWidthMeters,
        height: _groundGeometryHeightMeters,
        length: _markerCrosshairLengthMeters,
        material: _flatMaterial(tint, transparency: _markerDetailAlpha),
      ),
      position: Vector3(0, _markerDetailLiftMeters, 0),
    );
    _addNode(
      name: '${prefix}_dot',
      parentName: parentName,
      geometry: MeasureArCylinder(
        radius: _markerDotRadiusMeters,
        height: _groundGeometryHeightMeters,
        material: _flatMaterial(tint, transparency: _markerDetailAlpha),
      ),
      position: Vector3(0, _markerDetailLiftMeters, 0),
    );
  }

  /// Builds the pending origin scene at the coarse drop: root, base marker,
  /// and the vertical centering line. Rings are added by [_drawRings] on
  /// Confirm.
  void _drawPendingScene(Vector3 origin) {
    _addNode(name: _rootName, position: origin);
    _rootAdded = true;

    _addMarkerNodes('measure_marker', _rootName);

    // Thin vertical line up through the origin: the user nudges until it
    // overlays the pole shaft, which centers the ground origin without ever
    // needing to see the grass-occluded exact base point. Stays visible
    // while measuring so the walk-around drift check is always available.
    _addNode(
      name: 'measure_vertical_line',
      parentName: _rootName,
      geometry: MeasureArCylinder(
        radius: _verticalLineRadiusMeters,
        height: _verticalLineHeightMeters,
        material: _flatMaterial(colors.circleOne, transparency: _lineAlpha),
      ),
      position: Vector3(0, _verticalLineHeightMeters / 2, 0),
    );
  }

  /// Hides ring chords that nearer ground stands in front of.
  ///
  /// The rings are themselves samples of the terrain, laid a metre apart, so
  /// they can occlude each other - no separate ground model or extra
  /// sampling is needed. Every chord's position is already known from the
  /// last rebuild; this only re-reads it.
  ///
  /// The comparison is elevation angle from the eye, not height. Height
  /// alone gets it backwards: ground below you falls away more slowly than
  /// distance grows, so a farther, lower chord usually sits *higher* on
  /// screen and is plainly visible. Dividing by distance is what turns the
  /// two into the same thing the eye sees.
  void _updateChordVisibility(Vector3 camera, Vector3 origin) {
    if (_chords.isEmpty) return;
    final last = _lastOcclusionCamera;
    if (last != null &&
        (camera - last).length < _occlusionReviewDistanceMeters) {
      return;
    }
    _lastOcclusionCamera = Vector3.copy(camera);

    // Chord positions are stored in the root's frame, so put the eye there
    // too rather than moving every chord into world space.
    final eye = camera - origin;
    final entries =
        <({_ChordSegment chord, int bucket, double distance, double angle})>[];
    for (final chord in _chords.values) {
      final dx = chord.lastMid.x - eye.x;
      final dz = chord.lastMid.z - eye.z;
      final distance = sqrt(dx * dx + dz * dz);
      if (distance < 1e-3) continue;
      final bearing = (atan2(dz, dx) + 2 * pi) % (2 * pi);
      entries.add((
        chord: chord,
        bucket:
            (bearing / (2 * pi) * _occlusionBearingBuckets).floor() %
            _occlusionBearingBuckets,
        distance: distance,
        angle: (chord.lastMid.y - eye.y) / distance,
      ));
    }

    // One composite sort groups each sight-line bucket contiguously with its
    // chords ordered near-to-far, so a single walk over the flat list can
    // run the horizon test for every bucket.
    entries.sort((a, b) {
      final byBucket = a.bucket.compareTo(b.bucket);
      if (byBucket != 0) return byBucket;
      return a.distance.compareTo(b.distance);
    });

    // Walking outward along each sight line, anything that fails to clear
    // the highest angle seen so far is behind that ground.
    var currentBucket = -1;
    var horizon = double.negativeInfinity;
    for (final entry in entries) {
      if (entry.bucket != currentBucket) {
        currentBucket = entry.bucket;
        horizon = double.negativeInfinity;
      }
      final chord = entry.chord;
      final hidden = chord.hidden
          ? entry.angle <= horizon + _occlusionHysteresis
          : entry.angle < horizon - _occlusionHysteresis;
      if (entry.angle > horizon) horizon = entry.angle;
      if (hidden == chord.hidden) continue;
      chord.hidden = hidden;
      _setHidden(chord.name, hidden);
    }
  }

  /// Reports how far the modelled ground has come apart from the real one.
  ///
  /// Nothing in the session can tell directly that world tracking has
  /// drifted - the camera and the scene share the same drifted frame, so it
  /// all looks consistent on screen. The phone's height above the ground is
  /// the one outside reference available: the user holds it at much the same
  /// height throughout, so if the modelled ground under them is suddenly
  /// half a metre closer to the phone than it was at Confirm, the model has
  /// lifted by about that much. Positive means the marks now sit above the
  /// real ground.
  void _updateGroundDrift(Vector3 camera, Vector3 origin) {
    final reference = _calibrationCameraHeight;
    if (reference == null) return;
    final modelledGround =
        origin.y +
        _surface.heightAt(x: camera.x - origin.x, z: camera.z - origin.z);
    final drift = reference - (camera.y - modelledGround);
    if ((drift - _reportedGroundDrift).abs() < _groundDriftReportStepMeters) {
      return;
    }
    _reportedGroundDrift = drift;
    provider.setGroundDrift(drift);
  }

  /// Seeds the surface at Confirm from stable close-range ground hits
  /// collected while aiming, so the first rings aren't blind to a nearby
  /// slope. Plane centers are deliberately excluded: they are moving region
  /// estimates, not points where the ground was directly observed.
  void _seedSurfaceSamples(Vector3 origin) {
    for (final hit in _aimHits) {
      _addGroundSample(
        x: hit.world.x - origin.x,
        z: hit.world.z - origin.z,
        height: hit.world.y - origin.y,
        source: hit.source,
      );
    }
    _aimHits.clear();
  }

  /// Adds a direct observed hit to the fixed grid. Once the cell has a
  /// stable point, the model input is replaced by the grid's complete
  /// current snapshot so every visible point contributes exactly once.
  void _addGroundSample({
    required double x,
    required double z,
    required double height,
    required MeasureObservationSource source,
  }) {
    final point = _recordObservation(
      x: x,
      z: z,
      height: height,
      source: source,
    );
    if (point == null) return;
    _republishSurface();
    _renderObservationPoint(point);
  }

  /// Adds a whole drain of bulk-measured ground at once.
  ///
  /// A depth drain carries hundreds of points where the raycast path
  /// carries one, and both the surface rebuild and the dot pass are
  /// whole-grid operations - [MeasureSurfaceField.replacePoints] re-reads
  /// every mark, and a cell's dot only needs drawing once however many
  /// readings landed in it this drain. Doing either per point would repeat
  /// that work hundreds of times for one frame's worth of new ground.
  void _addBulkGroundSamples(
    Iterable<Vector3> samples, {
    required Vector3 origin,
  }) {
    final changed = <MeasureObservationCellId, MeasureObservationGridPoint>{};
    for (final sample in samples) {
      final point = _recordObservation(
        x: sample.x - origin.x,
        z: sample.z - origin.z,
        height: sample.y - origin.y,
        source: MeasureObservationSource.depth,
      );
      if (point != null) changed[point.cellId] = point;
    }
    if (changed.isEmpty) return;
    _republishSurface();
    for (final point in changed.values) {
      _renderObservationPoint(point);
    }
  }

  /// Feeds one reading to the grid, returning the cell's published point if
  /// this reading changed it. Leaves the surface and the scene alone so
  /// callers can batch those.
  MeasureObservationGridPoint? _recordObservation({
    required double x,
    required double z,
    required double height,
    required MeasureObservationSource source,
  }) => _observationGrid.addObservation(
    x: x,
    z: z,
    height: height,
    source: source,
  );

  /// Rebuilds the surface from the grid's complete current snapshot.
  void _republishSurface() {
    _surface.replacePoints(
      _observationGrid.points.map(
        (point) =>
            MeasureSurfacePoint(x: point.x, z: point.z, height: point.height),
      ),
    );
  }

  /// Draws or updates one cell's dot and caption.
  void _renderObservationPoint(MeasureObservationGridPoint point) {
    final name = _observationDots[point.cellId];
    final position = Vector3(
      point.x,
      point.height + _observationDotLiftMeters,
      point.z,
    );
    if (name != null) {
      _setPosition(name, position);
      // Source and lock state both change as a cell accumulates readings.
      final style = (point.source, point.locked);
      if (_observationDotStyle[point.cellId] != style) {
        _observationDotStyle[point.cellId] = style;
        _setMaterial(name, _observationMaterial(point));
      }
      _updateObservationLabel(point);
      return;
    }
    final nodeName = 'measure_observation_${point.cellId.x}_${point.cellId.z}';
    _addNode(
      name: nodeName,
      parentName: _rootName,
      geometry: MeasureArCylinder(
        radius: _observationDotRadius,
        height: _groundGeometryHeightMeters,
        material: _observationMaterial(point),
      ),
      position: position,
    );
    _observationDots[point.cellId] = nodeName;
    _observationDotStyle[point.cellId] = (point.source, point.locked);
    _updateObservationLabel(point);
  }

  /// Turns bulk LiDAR sampling on or off mid-session for the A/B switch.
  /// No-op on a device without a depth sensor.
  Future<void> setLidarEnabled(bool enabled) =>
      backend.setBulkGroundSampling(enabled);

  /// Rebuilds every observation dot and caption after the view mode changed.
  ///
  /// A dot is otherwise only touched when a fresh reading lands in its own
  /// cell, and its radius is baked into the geometry at creation, so a
  /// mid-session toggle would otherwise leave already-placed cells at the
  /// old size with stale captions until the user happened to walk back over
  /// them. Cells are dropped and re-added rather than restyled because the
  /// radius cannot be edited in place.
  void refreshObservationView() {
    if (!_rootAdded) return;
    for (final name in _observationDots.values) {
      _removeNode(name);
    }
    for (final name in _observationLabels.values) {
      _removeNode(name);
    }
    _observationDots.clear();
    _observationDotStyle.clear();
    _observationLabels.clear();
    _observationLabelText.clear();
    for (final point in _observationGrid.points) {
      _renderObservationPoint(point);
    }
  }

  /// Disc style for a cell: hue from the evidence class that fed it - a
  /// quality ramp from a mapped flat surface down to a bare tracked point -
  /// and opacity from whether the cell has committed to its height.
  MeasureArMaterial _observationMaterial(MeasureObservationGridPoint point) =>
      _flatMaterial(
        switch (point.source) {
          MeasureObservationSource.mappedSurface => colors.observationMapped,
          MeasureObservationSource.depth => colors.observationDepth,
          MeasureObservationSource.estimatedPoint =>
            colors.observationEstimated,
        },
        transparency: point.locked
            ? _observationDotAlpha
            : _provisionalObservationDotAlpha,
      );

  /// Field-test readout: the cell's observation spread in whole centimetres,
  /// printed on its dot. Small numbers mean the readings there agreed; large
  /// ones mark cells built from scattered hits.
  ///
  /// Text geometry cannot be edited in place, so the node is only rebuilt
  /// when the rounded value changes. The transform is refreshed either way -
  /// the cell's height keeps settling under the caption, and a caption that
  /// stopped following it would slide off its disc.
  ///
  /// Field-test view only - the standard view leaves the dots uncaptioned.
  void _updateObservationLabel(MeasureObservationGridPoint point) {
    if (!provider.fieldTestView) return;
    final text = '${(point.spreadMeters * 100).round()}cm';
    final existing = _observationLabels[point.cellId];
    if (existing != null && _observationLabelText[point.cellId] == text) {
      _setTransform(existing, _observationLabelTransform(point, text));
      return;
    }
    _observationLabelText[point.cellId] = text;
    if (existing != null) _removeNode(existing);

    final name =
        'measure_observation_label_${point.cellId.x}_${point.cellId.z}';
    _addNode(
      name: name,
      parentName: _rootName,
      geometry: MeasureArText(
        text: text,
        material: _flatMaterial(colors.observationLabel),
      ),
      transform: _observationLabelTransform(point, text),
    );
    _observationLabels[point.cellId] = name;
  }

  /// Re-aims every caption at the reader once they have actually moved.
  /// Captions lie flat on the ground, so which way they read depends on
  /// where you stand - but rewriting every transform each tick would be
  /// wasteful, and the angle only matters once the viewpoint really shifts.
  void _reaimObservationLabels(Vector3 camera) {
    if (_observationLabels.isEmpty) return;
    final last = _lastLabelAimCamera;
    if (last != null &&
        MeasureGeometry.horizontalDistanceMeters(
              x1: last.x,
              z1: last.z,
              x2: camera.x,
              z2: camera.z,
            ) <
            _labelReaimDistanceMeters) {
      return;
    }
    _lastLabelAimCamera = Vector3.copy(camera);
    for (final point in _observationGrid.points) {
      final name = _observationLabels[point.cellId];
      final text = _observationLabelText[point.cellId];
      if (name == null || text == null) continue;
      _setTransform(name, _observationLabelTransform(point, text));
    }
  }

  /// Lays the caption flat and centred on its dot, turned so its glyph tops
  /// point away from wherever the user is standing - the same road-marking
  /// convention as the ring labels, so it reads upright on screen instead of
  /// sideways or upside down.
  ///
  /// Text geometry anchors at the bottom-left of its baseline, so centring it
  /// on the disc means backing off half the text width along the reading
  /// direction and half the glyph height along the text's own up axis - both
  /// of which lie in the ground plane once the quad is laid flat.
  Matrix4 _observationLabelTransform(
    MeasureObservationGridPoint point,
    String text,
  ) {
    final (ux, uz) = _readerBearingFrom(point.x, point.z);
    final yaw = MeasureGeometry.labelYawRadians(ux: ux, uz: uz, flipped: false);
    final scale = _observationLabelScale;
    final halfWidth = _textHalfWidth(text, scale);
    final halfHeight = 0.5 * _textGlyphHeightUnits * scale;
    // Reading direction is (cos yaw, -sin yaw); the text's up axis is
    // (-sin yaw, -cos yaw). Step back along both to land the glyphs centred.
    final position = Vector3(
      point.x - cos(yaw) * halfWidth + sin(yaw) * halfHeight,
      point.height + _observationLabelLiftMeters,
      point.z + sin(yaw) * halfWidth + cos(yaw) * halfHeight,
    );
    final rotation =
        Quaternion.axisAngle(Vector3(0, 1, 0), yaw) *
        Quaternion.axisAngle(Vector3(1, 0, 0), -pi / 2);
    return Matrix4.compose(position, rotation, Vector3.all(scale));
  }

  /// Unit bearing from the root-local ground point ([x],[z]) toward the
  /// user - the direction a flat label must be turned away from to read
  /// upright. Falls back to +Z before the camera pose or origin is known.
  (double, double) _readerBearingFrom(double x, double z) {
    final pose = _lastPose;
    final origin = _originWorld;
    if (pose == null || origin == null) return (0, 1);
    final camera = pose.getTranslation();
    final dx = (camera.x - origin.x) - x;
    final dz = (camera.z - origin.z) - z;
    final length = sqrt(dx * dx + dz * dz);
    if (length < 1e-6) return (0, 1);
    return (dx / length, dz / length);
  }

  /// Adds the concentric rings at 4–15 m (line of sight), their flat
  /// labels, and the radial guide line under the existing scene root. Rings
  /// are chord segments placed by [_updateRingChords] - dim where the
  /// sector is unmeasured, bright where sampling has covered it.
  void _drawRings() {
    if (!_rootAdded || _ringsDrawn) return;
    _ringsDrawn = true;

    for (final distance in MeasureGeometry.ringRadiiMeters) {
      final isCircleOne = MeasureGeometry.isCircleOne(distance);
      final color = isCircleOne ? colors.circleOne : colors.ring;

      final text = isCircleOne
          ? MeasureGeometry.circleOneLabel(useMeters: provider.useMeters)
          : MeasureGeometry.ringLabel(distance, useMeters: provider.useMeters);
      final altitudeText = MeasureGeometry.altitudeLabel(
        _groundHeightAt(ux: 0, uz: 1, r: distance),
        useMeters: provider.useMeters,
      );
      final ringLabel = _RingLabel(
        name: 'measure_label_$distance',
        altitudeName: 'measure_label_alt_$distance',
        distance: distance,
        halfWidth: _textHalfWidth(text, _labelScale),
        altitudeText: altitudeText,
        altitudeHalfWidth: _textHalfWidth(altitudeText, _altitudeLabelScale),
      );
      _labels.add(ringLabel);
      // Lay flat immediately, facing an arbitrary default bearing (+Z);
      // the first tick re-orients toward the user. The fit is still level
      // here (rings draw before the first refit), so ring radius = distance.
      _addNode(
        name: ringLabel.name,
        parentName: _rootName,
        geometry: MeasureArText(
          text: text,
          material: _flatMaterial(color, transparency: _ringAlpha),
        ),
        transform: _labelTransform(ringLabel, 0, 1, ringRadius: distance),
      );
      _addNode(
        name: ringLabel.altitudeName,
        parentName: _rootName,
        geometry: MeasureArText(
          text: altitudeText,
          material: _flatMaterial(color, transparency: _ringAlpha),
        ),
        transform: _altitudeLabelTransform(
          ringLabel,
          0,
          1,
          ringRadius: distance,
        ),
      );
    }

    // Radial guide line: surface-following chord segments, hidden until the
    // user steps away from the basket and a bearing exists.
    const segmentLength = _radialLineLengthMeters / _radialSegmentCount;
    for (var i = 0; i < _radialSegmentCount; i++) {
      final name = 'measure_radial_$i';
      _radialSegments.add(name);
      _radialSegmentHidden.add(false);
      _addNode(
        name: name,
        parentName: _rootName,
        hidden: true,
        geometry: MeasureArBox(
          width: segmentLength,
          height: _groundGeometryHeightMeters,
          length: _radialLineWidthMeters,
          material: _flatMaterial(colors.ring, transparency: _lineAlpha),
        ),
        position: Vector3(0, _ringLiftMeters, 0),
      );
    }
    _updateRingChords();
  }

  /// Constant lighting = fullbright, unlit colour - maximum contrast in
  /// daylight, no washed-out shading at shallow angles. [transparency]
  /// below 1 lets the grass show through so rings read as an overlay.
  MeasureArMaterial _flatMaterial(Color color, {double transparency = 1}) =>
      MeasureArMaterial(color: color, alpha: transparency);

  Future<void> _onTick() async {
    if (_updating) return;
    _updating = true;
    try {
      final pose = await backend.cameraPose();
      if (pose == null) return;
      _lastPose = pose;
      final camera = pose.getTranslation();
      _updateSteadiness(camera);

      if (_originWorld != null && backend.supportsWorldOriginAnchor) {
        final anchored = await backend.originAnchorPosition();
        // Same guard the plane-anchored path uses. It used to be missing
        // here, so on Android any anchor movement - however large - dragged
        // every observation dot with it the moment it was reported.
        if (anchored != null) _applyOriginCorrection(anchored);
      }

      if (provider.calibration == MeasureCalibration.uncalibrated) {
        await _updateReticle();
        return;
      }

      final origin = _originWorld;
      if (!provider.isCalibrated || origin == null) return;
      _tickCount++;

      // The readout is the line-of-sight distance from the basket base to
      // the ground straight below the phone - the spot the stance marker
      // marks. Vertical camera jitter never enters - only the ground model's
      // height at that one spot does.
      final horizontalRadius = MeasureGeometry.horizontalDistanceMeters(
        x1: origin.x,
        z1: origin.z,
        x2: camera.x,
        z2: camera.z,
      );
      final ux = horizontalRadius < 1e-6
          ? 0.0
          : (camera.x - origin.x) / horizontalRadius;
      final uz = horizontalRadius < 1e-6
          ? 1.0
          : (camera.z - origin.z) / horizontalRadius;
      final distance = _surface.lineOfSightDistance(
        x: camera.x - origin.x,
        z: camera.z - origin.z,
      );
      provider.setUserDistance(distance);

      if (horizontalRadius >= _minBearingDistanceMeters) {
        _updateGuides(ux: ux, uz: uz, distance: distance);
        // After the guides: the first time the radial line becomes visible
        // it unhides every segment, which would undo the gap.
        _updateStanceMarker(ux: ux, uz: uz, horizontalRadius: horizontalRadius);
      } else {
        _hideStanceMarker();
      }

      if (_tickCount % _sampleTickStride == 0 &&
          provider.tracking == MeasureTracking.normal) {
        await _collectGroundSample(origin);
      }
      // Bulk depth runs alongside the raycast rather than replacing it: the
      // raycast still drives the reticle and the aim buffer, and it is the
      // only ground source at all on devices without a depth sensor.
      if (backend.bulkGroundSamplingActive &&
          provider.tracking == MeasureTracking.normal) {
        _addBulkGroundSamples(
          await backend.drainGroundSamples(),
          origin: origin,
        );
      }
      _reaimObservationLabels(camera);
      _updateChordVisibility(camera, origin);
      _updateGroundDrift(camera, origin);
      _maybeRefit();
    } finally {
      _updating = false;
    }
  }

  /// Screen-center raycast → ground sample. Any hit on observed data within
  /// a modest raycast length qualifies, including bare observed points on
  /// terrain too irregular to fit a plane - `MeasureObservationGrid` is the
  /// gate that decides whether they agree well enough to trust, so a lone
  /// noisy point never reaches the surface model. Bare infinite-plane hits
  /// intersect the plane's *mathematical extension*, so aiming toward a wall
  /// or past the green plants them on ground that was never observed; they
  /// still drive the reticle but never the surface model.
  Future<void> _collectGroundSample(Vector3 origin) async {
    final hits = await backend.hitTestScreenCenter();
    // Tally every kind that came back, not just the one that won. This is
    // the only view of what the runtime can actually see here: a run with no
    // depth or point hits at all means they are being produced and discarded
    // upstream, which no amount of Dart-side tuning can recover.
    for (final candidate in hits) {
      _hitKindsSeen[candidate.kind] = (_hitKindsSeen[candidate.kind] ?? 0) + 1;
    }
    final hit = _samplingGroundHit(hits);
    _sampleAttempts++;
    if (hit == null ||
        !hit.onObservedGround ||
        hit.distanceMeters > _maxSampleHitDistanceMeters) {
      return;
    }
    _sampleHits++;
    final world = hit.position;
    _addGroundSample(
      x: world.x - origin.x,
      z: world.z - origin.z,
      height: world.y - origin.y,
      source: _observationSourceOf(hit.kind),
    );
  }

  int _countHitKinds(List<MeasureArHitKind> kinds) {
    var total = 0;
    for (final kind in kinds) {
      total += _hitKindsSeen[kind] ?? 0;
    }
    return total;
  }

  /// Hit selection for grid sampling, which wants the opposite of what the
  /// reticle wants.
  ///
  /// The reticle prefers a fitted plane because it is stable to look at. For
  /// measuring, a fitted plane is the *worst* source over vegetation: it is
  /// laid across the top of the grass, and its readings come off a
  /// mathematical surface rather than off the ground, so they agree to the
  /// millimetre while being consistently too high. Readings that actually
  /// touch something are noisier but real, so they win here even though the
  /// reticle ranks them last. Among equals the lowest wins - vegetation can
  /// only ever make a reading read high, never low.
  MeasureArHit? _samplingGroundHit(List<MeasureArHit> hits) {
    MeasureArHit? measured;
    MeasureArHit? fitted;
    for (final hit in hits) {
      if (!hit.onObservedGround) continue;
      if (hit.kind == MeasureArHitKind.depth || hit.onObservedPoint) {
        if (measured == null || hit.position.y < measured.position.y) {
          measured = hit;
        }
      } else if (fitted == null || hit.position.y < fitted.position.y) {
        fitted = hit;
      }
    }
    return measured ?? fitted;
  }

  /// Maps a platform hit kind onto the evidence class the dot is coloured
  /// by. Only kinds that pass `onObservedGround` reach here.
  static MeasureObservationSource _observationSourceOf(MeasureArHitKind kind) =>
      switch (kind) {
        MeasureArHitKind.planeGeometry ||
        MeasureArHitKind.planeExtent => MeasureObservationSource.mappedSurface,
        MeasureArHitKind.depth => MeasureObservationSource.depth,
        _ => MeasureObservationSource.estimatedPoint,
      };

  void _maybeRefit() {
    if (!_surface.hasNewSamples) return;
    final last = _lastRefitAt;
    if (last != null &&
        DateTime.now().difference(last) < _surfaceRefitInterval) {
      return;
    }
    _applySurface();
  }

  /// Applies the latest point snapshot and reflows everything that depends
  /// on it: the coverage readout and the ring chords. Labels and the radial
  /// line pick up the new surface on the next tick.
  void _applySurface() {
    _lastRefitAt = DateTime.now();
    _surface.markApplied();
    // Chords are about to move, so what stands in front of what can change
    // even if the user has not: re-evaluate on the next tick.
    _lastOcclusionCamera = null;
    provider.setSurfaceState(
      measuredCells: _surface.pointCount,
      sampleAttempts: _sampleAttempts,
      sampleHits: _sampleHits,
      planeHitsSeen: _countHitKinds(const [
        MeasureArHitKind.planeGeometry,
        MeasureArHitKind.planeExtent,
      ]),
      depthHitsSeen: _countHitKinds(const [MeasureArHitKind.depth]),
      pointHitsSeen: _countHitKinds(const [
        MeasureArHitKind.estimated,
        MeasureArHitKind.featurePoint,
      ]),
    );
    _updateRingChords();
    // Force the labels/radial line to reposition on the next tick even if
    // the bearing hasn't moved.
    _lastBearing = null;
  }

  /// Ground height at horizontal radius [r] along direction ([ux],[uz]),
  /// interpolated straight from the observed grid points. The one height
  /// model shared by ring chords, ring labels and the radial guide line, so
  /// nothing floats relative to anything else.
  /// Marks the point the phone projects straight down onto - the exact
  /// spot the readout measures to, which is otherwise an invisible
  /// assumption the user has to take on trust.
  ///
  /// Two circles lying flat on the ground straddle that point along the
  /// radial line, tangent to each other there: 10 cm on the basket side,
  /// 22 cm on the far side. The point is the pinch between them, left clear
  /// so whatever is being measured stays visible, with a small cross across
  /// the tangency to name it exactly. The radial line is blanked over the
  /// span the circles occupy so it does not run through them.
  ///
  /// Nothing here is sensed. The position is the camera's own tracked pose
  /// with its vertical component dropped, and every height comes from the
  /// already-fitted surface, so the marker inherits the readout's accuracy
  /// rather than adding a new source of error.
  ///
  /// It marks the phone, not the user's feet: held out in front, the camera
  /// leads the toes by 20-40 cm. Seeing where the point actually falls is
  /// the point of drawing it.
  void _updateStanceMarker({
    required double ux,
    required double uz,
    required double horizontalRadius,
  }) {
    if (!_rootAdded || !_ringsDrawn) return;

    final tangent = _surfacePoint(ux: ux, uz: uz, r: horizontalRadius);
    final last = _stanceLocal;
    final moved =
        last == null || (tangent - last).length >= _stanceMoveEpsilonMeters;

    if (!_stanceAdded) _addStanceNodes();
    if (moved) {
      _stanceLocal = tangent;
      _placeStance(ux: ux, uz: uz, horizontalRadius: horizontalRadius);
      _applyRadialGap(ux: ux, uz: uz, horizontalRadius: horizontalRadius);
    }
    if (!_stanceVisible) {
      _stanceVisible = true;
      for (final name in _stanceNodeNames) {
        _setHidden(name, false);
      }
    }
  }

  static const List<String> _stanceNodeNames = [
    _stanceInnerCircleName,
    _stanceOuterCircleName,
    _stanceCrossAlongName,
    _stanceCrossAcrossName,
  ];

  /// Flat ring geometry for one stance circle: a thin annulus at the same
  /// line width as the radial guide it interrupts, so the two read as one
  /// drawing rather than as a marker dropped onto a line.
  MeasureArTube _stanceCircleGeometry(double diameter) {
    final radius = diameter / 2;
    return MeasureArTube(
      innerRadius: radius - _radialLineWidthMeters / 2,
      outerRadius: radius + _radialLineWidthMeters / 2,
      height: _groundGeometryHeightMeters,
      material: _flatMaterial(colors.ring, transparency: _lineAlpha),
    );
  }

  void _addStanceNodes() {
    for (final (name, diameter) in [
      (_stanceInnerCircleName, _stanceInnerCircleDiameterMeters),
      (_stanceOuterCircleName, _stanceOuterCircleDiameterMeters),
    ]) {
      _addNode(
        name: name,
        parentName: _rootName,
        hidden: true,
        geometry: _stanceCircleGeometry(diameter),
        position: Vector3(0, _ringLiftMeters, 0),
      );
    }
    // Cross arms and gap stubs are all boxes placed by [_segmentTransform],
    // which scales each one along its own span.
    for (final (name, length, isCross) in [
      (_stanceCrossAlongName, _stanceCrossLengthMeters, true),
      (_stanceCrossAcrossName, _stanceCrossLengthMeters, true),
      (_radialGapInnerName, _radialGapNominalLengthMeters, false),
      (_radialGapOuterName, _radialGapNominalLengthMeters, false),
    ]) {
      _addNode(
        name: name,
        parentName: _rootName,
        hidden: true,
        geometry: MeasureArBox(
          width: length,
          height: _groundGeometryHeightMeters,
          length: isCross
              ? _markerCrosshairWidthMeters
              : _radialLineWidthMeters,
          material: _flatMaterial(
            colors.ring,
            transparency: isCross ? _markerDetailAlpha : _lineAlpha,
          ),
        ),
        position: Vector3(0, _ringLiftMeters, 0),
      );
    }
    _stanceAdded = true;
  }

  /// Centres both circles so they touch at the measured point, and lays the
  /// cross across that tangency.
  void _placeStance({
    required double ux,
    required double uz,
    required double horizontalRadius,
  }) {
    const innerRadius = _stanceInnerCircleDiameterMeters / 2;
    const outerRadius = _stanceOuterCircleDiameterMeters / 2;
    const crossHalf = _stanceCrossLengthMeters / 2;
    final lift = Vector3(0, _ringLiftMeters, 0);

    _setPosition(
      _stanceInnerCircleName,
      _surfacePoint(ux: ux, uz: uz, r: horizontalRadius - innerRadius) + lift,
    );
    _setPosition(
      _stanceOuterCircleName,
      _surfacePoint(ux: ux, uz: uz, r: horizontalRadius + outerRadius) + lift,
    );

    _setTransform(
      _stanceCrossAlongName,
      _segmentTransform(
        _surfacePoint(ux: ux, uz: uz, r: horizontalRadius - crossHalf),
        _surfacePoint(ux: ux, uz: uz, r: horizontalRadius + crossHalf),
        _stanceCrossLengthMeters,
        _markerDetailLiftMeters,
      ),
    );
    // Perpendicular to the bearing in the ground plane. Both ends take the
    // tangent point's height: 2 cm sideways cannot separate them on a
    // surface model this coarse.
    final tangent = _surfacePoint(ux: ux, uz: uz, r: horizontalRadius);
    final across = Vector3(uz * crossHalf, 0, -ux * crossHalf);
    _setTransform(
      _stanceCrossAcrossName,
      _segmentTransform(
        tangent - across,
        tangent + across,
        _stanceCrossLengthMeters,
        _markerDetailLiftMeters,
      ),
    );
  }

  /// Blanks the radial line over the span the two circles cover.
  ///
  /// The line is five fixed 3 m segments, so a 29 cm hole almost always
  /// falls inside one of them. Rather than subdivide the whole line, every
  /// segment the hole touches is hidden and two stubs redraw whatever of
  /// those segments survives on either side. A hole spanning a segment
  /// boundary hides both, and the stubs still close it correctly.
  void _applyRadialGap({
    required double ux,
    required double uz,
    required double horizontalRadius,
  }) {
    final gapStart = horizontalRadius - _stanceInnerCircleDiameterMeters;
    final gapEnd = horizontalRadius + _stanceOuterCircleDiameterMeters;
    const segmentLength = _radialLineLengthMeters / _radialSegmentCount;

    double? blankedFrom;
    double? blankedTo;
    for (var i = 0; i < _radialSegments.length; i++) {
      final r0 = i * segmentLength;
      final overlaps = r0 + segmentLength > gapStart && r0 < gapEnd;
      if (overlaps) {
        blankedFrom ??= r0;
        blankedTo = r0 + segmentLength;
      }
      if (_radialSegmentHidden[i] != overlaps) {
        _radialSegmentHidden[i] = overlaps;
        _setHidden(_radialSegments[i], overlaps);
      }
    }

    _placeGapStub(
      _radialGapInnerName,
      ux: ux,
      uz: uz,
      from: blankedFrom,
      to: blankedFrom == null ? null : gapStart,
    );
    _placeGapStub(
      _radialGapOuterName,
      ux: ux,
      uz: uz,
      from: blankedTo == null ? null : gapEnd,
      to: blankedTo,
    );
  }

  /// Draws one radial stub over `[from, to]`, or hides it when that span is
  /// empty - the circles sat flush against a segment end, or reached past
  /// the outermost ring entirely.
  void _placeGapStub(
    String name, {
    required double ux,
    required double uz,
    required double? from,
    required double? to,
  }) {
    if (from == null || to == null || to - from < 1e-4) {
      _setHidden(name, true);
      return;
    }
    _setTransform(
      name,
      _segmentTransform(
        _surfacePoint(ux: ux, uz: uz, r: from),
        _surfacePoint(ux: ux, uz: uz, r: to),
        _radialGapNominalLengthMeters,
        _ringLiftMeters,
      ),
    );
    _setHidden(name, false);
  }

  /// Puts the marker away and gives the radial line back its missing span.
  void _hideStanceMarker() {
    if (!_stanceVisible) return;
    _stanceVisible = false;
    _stanceLocal = null;
    for (final name in [
      ..._stanceNodeNames,
      _radialGapInnerName,
      _radialGapOuterName,
    ]) {
      _setHidden(name, true);
    }
    for (var i = 0; i < _radialSegments.length; i++) {
      if (!_radialSegmentHidden[i]) continue;
      _radialSegmentHidden[i] = false;
      _setHidden(_radialSegments[i], false);
    }
  }

  /// Root-local point on the fitted surface at horizontal radius [r] along
  /// bearing ([ux],[uz]).
  Vector3 _surfacePoint({
    required double ux,
    required double uz,
    required double r,
  }) => Vector3(ux * r, _groundHeightAt(ux: ux, uz: uz, r: r), uz * r);

  double _groundHeightAt({
    required double ux,
    required double uz,
    required double r,
  }) => _surface.heightAt(x: ux * r, z: uz * r);

  /// Places every ring chord on the learned surface ([_groundHeightAt]).
  /// Chords exist for every (ring, sector) pair from calibration on, and
  /// neighbouring sectors compute their shared boundary angle with
  /// identical arithmetic, so each ring is one continuous curve
  /// everywhere. Coverage gates only the bright-vs-dim style, and latches:
  /// once a sector reads as measured it never dims back to provisional.
  void _updateRingChords() {
    if (!_ringsDrawn) return;
    const distances = MeasureGeometry.ringRadiiMeters;
    for (var ringIndex = 0; ringIndex < distances.length; ringIndex++) {
      final distance = distances[ringIndex];
      final isCircleOne = MeasureGeometry.isCircleOne(distance);
      final color = isCircleOne ? colors.circleOne : colors.ring;
      final widthMeters = isCircleOne
          ? _circleOneRingWidthMeters
          : _ringWidthMeters;

      final chordCount = _chordCountFor(distance);
      final chordSpan = 2 * pi / chordCount;
      // Endpoints straddle the true circle: inflate by half the chord sag.
      final inflation = 1 + (1 - cos(chordSpan / 2)) / 2;

      // The ring closes on itself, so the last chord reuses point 0 rather
      // than recomputing the same bearing. Line of sight needs only the
      // height at the endpoint itself, so every endpoint is solved exactly
      // in a couple of surface lookups - no profile integration, and no
      // interpolating between coarser bearings.
      final points = List<Vector3>.generate(chordCount, (i) {
        final angle = i * chordSpan;
        final ux = cos(angle);
        final uz = sin(angle);
        final r =
            _surface.horizontalRadiusForLineOfSight(
              ux: ux,
              uz: uz,
              distance: distance,
            ) *
            inflation;
        return Vector3(ux * r, _groundHeightAt(ux: ux, uz: uz, r: r), uz * r);
      });

      // Adjacent chords share an endpoint, and that shared endpoint is what
      // makes the ring read as one curve. Deciding to re-render chord by
      // chord breaks it: a chord held back below the movement threshold
      // still starts where the surface used to be, while its neighbour has
      // already moved, leaving a visible kink that wanders as different
      // chords cross the threshold. So the whole ring moves together or not
      // at all - cheap, because a ring that has not changed still skips
      // every one of its chords.
      var ringMoved = false;
      for (var chord = 0; chord < chordCount && !ringMoved; chord++) {
        final existing = _chords['$distance|$chord'];
        if (existing == null) {
          ringMoved = true;
          break;
        }
        final mid = (points[chord] + points[(chord + 1) % chordCount]) * 0.5;
        if ((mid - existing.lastMid).length >= _sceneUpdateEpsilonMeters) {
          ringMoved = true;
        }
      }

      for (var chord = 0; chord < chordCount; chord++) {
        final chordKey = '$distance|$chord';
        final p0 = points[chord];
        final p1 = points[(chord + 1) % chordCount];
        final existing = _chords[chordKey];

        // Bright where this chord sits on interpolated ground (a real
        // observation is nearby), dim where its height is extrapolated.
        // Coverage inputs can regress as the surface shifts the radii, so
        // latch: a measured chord never flickers back to provisional.
        final isCovered =
            (existing?.covered ?? false) ||
            _surface.isMeasuredAt(x: (p0.x + p1.x) / 2, z: (p0.z + p1.z) / 2);
        final alpha = isCovered ? _ringAlpha : _provisionalRingAlpha;

        if (existing == null) {
          final geometryLength = (p1 - p0).length;
          final name = 'measure_chord_$chordKey';
          _addNode(
            name: name,
            parentName: _rootName,
            geometry: MeasureArBox(
              width: geometryLength,
              height: _groundGeometryHeightMeters,
              length: widthMeters,
              material: _flatMaterial(color, transparency: alpha),
            ),
            transform: _segmentTransform(
              p0,
              p1,
              geometryLength,
              _arcLiftMeters,
            ),
          );
          _chords[chordKey] = _ChordSegment(
            name: name,
            geometryLength: geometryLength,
            lastMid: (p0 + p1) * 0.5,
            covered: isCovered,
          );
          continue;
        }
        if (existing.covered != isCovered) {
          existing.covered = isCovered;
          _setMaterial(
            existing.name,
            _flatMaterial(color, transparency: alpha),
          );
        }
        if (!ringMoved) continue;
        existing.lastMid = (p0 + p1) * 0.5;
        _setTransform(
          existing.name,
          _segmentTransform(p0, p1, existing.geometryLength, _arcLiftMeters),
        );
      }
    }
  }

  /// Chords for a ring, sized so each spans about
  /// [_targetChordLengthMeters] out to Circle 1 and then holding that count
  /// for the rings beyond it.
  ///
  /// Circle 1 is the ring that gets measured and marked, so it sets the
  /// fidelity worth paying for. Continuing to scale past it would add half
  /// as many nodes again for rings that only ever give a rough sense of
  /// distance - the outer chords stretch to about 1.5 m at 15 m, still well
  /// under the 2.9 m they spanned before scaling.
  ///
  /// Uses the nominal line-of-sight distance rather than the fitted radius,
  /// so the count - and therefore every chord node's identity - stays fixed
  /// for the whole session as the surface moves underneath it.
  static int _chordCountFor(double ringDistance) => max(
    3,
    (2 *
            pi *
            min(ringDistance, MeasureGeometry.circleOneRadiusMeters) /
            _targetChordLengthMeters)
        .round(),
  );

  /// Transform placing a unit box (local +X = its length) as the chord from
  /// [p0] to [p1], lifted slightly off the surface.
  Matrix4 _segmentTransform(
    Vector3 p0,
    Vector3 p1,
    double geometryLength,
    double lift,
  ) {
    final v = p1 - p0;
    final length = v.length;
    final mid = (p0 + p1) * 0.5 + Vector3(0, lift, 0);
    if (length < 1e-9 || geometryLength < 1e-9) {
      return Matrix4.compose(mid, Quaternion.identity(), Vector3.all(1));
    }
    final direction = v / length;
    final axis = Vector3(1, 0, 0).cross(direction);
    final sine = axis.length;
    final Quaternion rotation;
    if (sine < 1e-8) {
      rotation = direction.x > 0
          ? Quaternion.identity()
          : Quaternion.axisAngle(Vector3(0, 1, 0), pi);
    } else {
      rotation = Quaternion.axisAngle(axis / sine, atan2(sine, direction.x));
    }
    return Matrix4.compose(
      mid,
      rotation,
      Vector3(length / geometryLength, 1, 1),
    );
  }

  /// Surface-locked reticle: re-hit-tests the screen center against the
  /// tracked ground every tick and moves the marker to the live hit point,
  /// so it stays glued to the surface as the platform refines its map.
  /// Infinite-plane and estimated hits keep the reticle visible but do not
  /// unlock Set origin. Real observed hits are buffered to seed the surface
  /// model at Confirm.
  Future<void> _updateReticle() async {
    final hits = await backend.hitTestScreenCenter();
    // The tick may have crossed into adjusting while the hit test was in
    // flight (the user tapped Set origin) - don't resurrect the reticle.
    if (provider.calibration != MeasureCalibration.uncalibrated) return;
    final hit = _bestGroundHit([
      for (final candidate in hits)
        if (!candidate.onRealGeometry || _qualifiesForOrigin(candidate))
          candidate,
    ]);
    if (hit == null) {
      _hideReticle();
      return;
    }
    final stableHit = _stableGroundHit(hits);
    // A temporally stable cluster is sufficient observed ground even when no
    // plane polygon ever grows: depth on low-texture grass, and bare observed
    // points on terrain too irregular for the runtime to fit a plane at all.
    if (stableHit != null &&
        (stableHit.kind == MeasureArHitKind.depth ||
            stableHit.onObservedPoint)) {
      provider.setGroundPlaneDetected(adequate: true);
    }
    final displayedHit = stableHit ?? hit;
    final world = displayedHit.position;
    _reticleWorld = world;
    _reticleAnchorId = stableHit?.planeId;
    _reticleOnRealGround = stableHit != null;
    provider.setReticleLock(_reticleOnRealGround);

    if (stableHit != null) {
      _aimHits.add(
        _AimHit(
          world: Vector3.copy(world),
          source: _observationSourceOf(displayedHit.kind),
        ),
      );
      if (_aimHits.length > _aimHitBufferSize) _aimHits.removeAt(0);
    }

    if (!_reticleAdded) {
      // Born on the surface: created at the first live hit point, never
      // placed at a guessed height.
      _addNode(name: _reticleName, position: world);
      _addMarkerNodes(_reticleName, _reticleName);
      _reticleAdded = true;
      _reticleVisible = true;
    } else {
      _setPosition(_reticleName, world);
      if (!_reticleVisible) {
        _reticleVisible = true;
        _setHidden(_reticleName, false);
      }
    }
  }

  void _hideReticle() {
    _reticleWorld = null;
    _reticleAnchorId = null;
    _reticleOnRealGround = false;
    _originHitFilter.clear();
    _observedPointFilter.clear();
    provider.setReticleLock(false);
    if (_reticleVisible) {
      _reticleVisible = false;
      if (_reticleAdded) _setHidden(_reticleName, true);
    }
  }

  /// Confirm unlocks only while the phone is (near) still - standing and
  /// aiming this is ~0, walking is ~1 m/s.
  void _updateSteadiness(Vector3 camera) {
    final now = DateTime.now();
    final last = _lastTickCamera;
    final lastTime = _lastTickTime;
    _lastTickCamera = camera;
    _lastTickTime = now;
    if (last == null || lastTime == null) return;
    final dt = now.difference(lastTime).inMilliseconds / 1000;
    if (dt <= 0) return;
    provider.setDeviceSteady(
      (camera - last).length / dt < _maxSteadySpeedMetersPerSecond,
    );
  }

  /// Re-aims the radial guide line and the flat ring labels at the user's
  /// current ground bearing (root-local == world axes; the root only ever
  /// translates), all conforming to the learned surface ([_groundHeightAt]).
  void _updateGuides({
    required double ux,
    required double uz,
    required double distance,
  }) {
    // Update label flips first - a flip forces a redraw even when the
    // bearing barely moved (the user crossed a ring radially). The flip is
    // referenced to the circle boundary and triggers only once the phone is
    // OUTSIDE the ring (labels sit just outside the line), with the same
    // hysteresis margins as before, so the label reads correctly while the
    // user crouches at the circle placing a marker.
    var flipsChanged = false;
    for (final label in _labels) {
      final wasFlipped = label.flipped;
      if (label.flipped) {
        if (distance > label.distance + _labelFlipEnterMargin) {
          label.flipped = false;
        }
      } else if (distance < label.distance + _labelFlipExitMargin) {
        label.flipped = true;
      }
      flipsChanged = flipsChanged || label.flipped != wasFlipped;
    }

    final bearing = atan2(ux, uz);
    if (!flipsChanged &&
        _lastBearing != null &&
        (bearing - _lastBearing!).abs() < 0.005) {
      return;
    }
    _lastBearing = bearing;

    for (final label in _labels) {
      final ringRadius = _surface.horizontalRadiusForLineOfSight(
        ux: ux,
        uz: uz,
        distance: label.distance,
      );
      _setTransform(
        label.name,
        _labelTransform(label, ux, uz, ringRadius: ringRadius),
      );
      _updateAltitudeLabel(label, ux, uz, ringRadius: ringRadius);
    }

    // Radial guide line: chord segments following the fitted surface out to
    // the outermost ring.
    const segmentLength = _radialLineLengthMeters / _radialSegmentCount;
    for (var i = 0; i < _radialSegments.length; i++) {
      final r0 = i * segmentLength;
      final r1 = r0 + segmentLength;
      final p0 = Vector3(
        ux * r0,
        _groundHeightAt(ux: ux, uz: uz, r: r0),
        uz * r0,
      );
      final p1 = Vector3(
        ux * r1,
        _groundHeightAt(ux: ux, uz: uz, r: r1),
        uz * r1,
      );
      _setTransform(
        _radialSegments[i],
        _segmentTransform(p0, p1, segmentLength, _ringLiftMeters),
      );
    }
    if (!_radialLineVisible && _radialSegments.isNotEmpty) {
      _radialLineVisible = true;
      for (final segment in _radialSegments) {
        _setHidden(segment, false);
      }
    }
  }

  /// Root-local transform laying [label] flat at the fitted surface height,
  /// immediately OUTSIDE its ring at the point nearest the user (bearing
  /// [ux],[uz]) - so the ring line underlines the numbers and the labels
  /// cluster along the outward radial line the user is walking. The glyph
  /// band [ring, ring + gap + glyph height] is the same in both reading
  /// orientations; flipping rotates the text within it.
  Matrix4 _labelTransform(
    _RingLabel label,
    double ux,
    double uz, {
    required double ringRadius,
  }) {
    // Text anchors at its baseline and its glyphs extend toward their tops,
    // which point away from the reader. The ring line always underlines the
    // numbers from the reader's side, so the label sits on the side of the
    // ring OPPOSITE the reader:
    //  - flipped (reader inside the ring, looking out): label sits OUTSIDE,
    //    baseline at ring + gap, glyphs extending further out.
    //  - not flipped (reader outside the ring, looking in): label sits
    //    INSIDE, baseline at ring − gap, glyphs extending further in.
    // Either way the ring underlines the numbers from the near side.
    final baselineRadius = label.flipped
        ? ringRadius + _labelRingGapMeters
        : ringRadius - _labelRingGapMeters;
    return _labelTextTransform(
      flipped: label.flipped,
      ux: ux,
      uz: uz,
      baselineRadius: baselineRadius,
      halfWidth: label.halfWidth,
      scale: _labelScale,
    );
  }

  /// Half-width estimate matching the active renderer's text geometry.
  double _textHalfWidth(String text, double scale) =>
      0.5 * text.length * backend.textCharacterWidthUnits * scale;

  /// Same placement rule as [_labelTransform], offset to the reading-right
  /// of the distance label on the same baseline.
  Matrix4 _altitudeLabelTransform(
    _RingLabel label,
    double ux,
    double uz, {
    required double ringRadius,
  }) {
    final primaryBaselineRadius = label.flipped
        ? ringRadius + _labelRingGapMeters
        : ringRadius - _labelRingGapMeters;
    return _labelTextTransform(
      flipped: label.flipped,
      ux: ux,
      uz: uz,
      baselineRadius: primaryBaselineRadius,
      halfWidth: label.altitudeHalfWidth,
      scale: _altitudeLabelScale,
      lateralOffset:
          label.halfWidth +
          _altitudeLabelRightGapMeters +
          label.altitudeHalfWidth,
    );
  }

  /// Root-local transform laying a flat, ground-following text quad at
  /// [baselineRadius] along bearing ([ux],[uz]), centered on the radial
  /// line via [halfWidth] and sized by [scale]. Shared by the distance
  /// label and its smaller altitude caption.
  Matrix4 _labelTextTransform({
    required bool flipped,
    required double ux,
    required double uz,
    required double baselineRadius,
    required double halfWidth,
    required double scale,
    double lateralOffset = 0,
  }) {
    final yaw = MeasureGeometry.labelYawRadians(
      ux: ux,
      uz: uz,
      flipped: flipped,
    );
    // Text anchors at its bottom-left; shift half the estimated text
    // width along the baseline so the label centers on the radial line.
    final surfaceY = _groundHeightAt(ux: ux, uz: uz, r: baselineRadius);
    final position = Vector3(
      ux * baselineRadius - cos(yaw) * halfWidth,
      surfaceY + _labelLiftMeters,
      uz * baselineRadius + sin(yaw) * halfWidth,
    )..add(Vector3(cos(yaw) * lateralOffset, 0, -sin(yaw) * lateralOffset));
    // Lay the text into the ground plane (readable from above), then yaw
    // it about world Y to face the user's side.
    final rotation =
        Quaternion.axisAngle(Vector3(0, 1, 0), yaw) *
        Quaternion.axisAngle(Vector3(1, 0, 0), -pi / 2);
    return Matrix4.compose(position, rotation, Vector3.all(scale));
  }

  /// Recomputes [label]'s altitude (this ring's height relative to the
  /// origin) and either repositions its caption node or, when the rounded
  /// text itself changed, replaces it so the new string re-centers.
  void _updateAltitudeLabel(
    _RingLabel label,
    double ux,
    double uz, {
    required double ringRadius,
  }) {
    final altitudeMeters = _groundHeightAt(ux: ux, uz: uz, r: ringRadius);
    final text = MeasureGeometry.altitudeLabel(
      altitudeMeters,
      useMeters: provider.useMeters,
    );
    if (text != label.altitudeText) {
      label.altitudeText = text;
      label.altitudeHalfWidth = _textHalfWidth(text, _altitudeLabelScale);
      _removeNode(label.altitudeName);
      _addNode(
        name: label.altitudeName,
        parentName: _rootName,
        geometry: MeasureArText(
          text: text,
          material: _flatMaterial(
            MeasureGeometry.isCircleOne(label.distance)
                ? colors.circleOne
                : colors.ring,
            transparency: _ringAlpha,
          ),
        ),
        transform: _altitudeLabelTransform(
          label,
          ux,
          uz,
          ringRadius: ringRadius,
        ),
      );
    } else {
      _setTransform(
        label.altitudeName,
        _altitudeLabelTransform(label, ux, uz, ringRadius: ringRadius),
      );
    }
  }
}

/// One ring chord segment and its last applied placement/style.
class _ChordSegment {
  _ChordSegment({
    required this.name,
    required this.geometryLength,
    required this.lastMid,
    required this.covered,
  });

  final String name;
  final double geometryLength;
  Vector3 lastMid;

  /// Whether the chord currently renders in the bright measured style -
  /// flipped in place via the backend's material update.
  bool covered;

  /// Whether the chord is currently hidden behind nearer ground.
  bool hidden = false;
}

class _RingLabel {
  _RingLabel({
    required this.name,
    required this.altitudeName,
    required this.distance,
    required this.halfWidth,
    required this.altitudeText,
    required this.altitudeHalfWidth,
  });

  final String name;

  /// Node name of the smaller altitude caption behind this label.
  final String altitudeName;

  /// The ring's line-of-sight distance from the origin.
  final double distance;

  /// Half the estimated rendered text width - invariant once the label is
  /// created, cached so per-tick transforms don't recompute it.
  final double halfWidth;

  /// The altitude caption's last-rendered text - the node is only replaced
  /// (rather than just repositioned) when the rounded value changes.
  String altitudeText;

  /// Half the altitude caption's estimated rendered text width, recomputed
  /// whenever [altitudeText] changes.
  double altitudeHalfWidth;

  /// True while the label is turned 180° for reading from the basket side.
  bool flipped = false;
}

/// A ground hit buffered during aiming, later converted to a seed sample.
class _AimHit {
  const _AimHit({required this.world, required this.source});

  final Vector3 world;
  final MeasureObservationSource source;
}
