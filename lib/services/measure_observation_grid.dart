import 'dart:math';

/// Stable identity of a square observation-grid cell.
typedef MeasureObservationCellId = ({int x, int z});

/// What kind of evidence a ground reading came from, best first. The session
/// maps platform hit kinds onto these; the grid only carries the label
/// through so each cell can report what actually fed it.
enum MeasureObservationSource {
  /// The runtime had fitted an actual flat surface here and the reading
  /// landed on it - the strongest evidence available.
  mappedSurface,

  /// A depth-map reading: a real measured distance, but with no fitted
  /// surface behind it.
  depth,

  /// A single tracked point with an estimated orientation. Real observed
  /// geometry, but the weakest class - the fallback for terrain too
  /// irregular to fit a surface to.
  estimatedPoint,
}

/// A populated point in the fixed observation grid.
class MeasureObservationGridPoint {
  const MeasureObservationGridPoint({
    required this.cellId,
    required this.x,
    required this.z,
    required this.height,
    required this.spreadMeters,
    required this.source,
    required this.locked,
  });

  final MeasureObservationCellId cellId;

  /// Fixed basket-relative horizontal coordinates at the cell centre.
  final double x;
  final double z;

  /// Robust ground estimate from stable real observations in this cell.
  final double height;

  /// How much the observations behind [height] disagreed **after the cell's
  /// own tilt is removed** - the part of their height range that the local
  /// slope cannot explain. Small means the surface was read consistently;
  /// large means the cell is a rough average of scattered hits.
  ///
  /// Measuring the raw range instead would make every sloping cell look bad:
  /// observations sit at different places inside the cell, so real slope
  /// alone spans centimetres across one. This is a quality figure, not a
  /// terrain figure.
  final double spreadMeters;

  /// The evidence class most of this cell's readings came from - what the
  /// runtime was actually able to see here.
  final MeasureObservationSource source;

  /// Whether this cell has committed to its height. A locked cell never
  /// rises; it moves only for an equally well-supported lock that sits
  /// lower. Unlocked cells are still settling, and cannot rise either - they
  /// simply need less evidence to drop.
  final bool locked;
}

/// A basket-anchored square grid populated only by real observations that
/// have already passed the platform's surface-angle/geometry gate.
///
/// Cell centres never move. Repeated observations in a populated cell only
/// refine its height; no interpolation creates points in unobserved cells.
class MeasureObservationGrid {
  MeasureObservationGrid({
    this.spacingMeters = 1.0,
    this.nearCenterRadiusMeters = 0.25,
    this.requiredStableObservations = 3,
    this.maxLocalSlopeDegrees = 45,
    this.verticalNoiseToleranceMeters = 0.06,
    this.heightClusterToleranceMeters = 0.06,
    this.requiredLowestClusterObservations = 3,
    this.requiredLockObservations = 5,
    this.lockClusterToleranceMeters = 0.06,
    this.relockDropMeters = 0,
    this.maxObservationsPerCell = 24,
    this.slopeFitRidge = 0.005,
  }) : assert(spacingMeters > 0),
       assert(nearCenterRadiusMeters > 0),
       assert(nearCenterRadiusMeters <= spacingMeters / 2),
       assert(requiredStableObservations > 0),
       assert(maxLocalSlopeDegrees > 0 && maxLocalSlopeDegrees < 90),
       assert(verticalNoiseToleranceMeters >= 0),
       assert(heightClusterToleranceMeters > 0),
       assert(requiredLowestClusterObservations > 0),
       assert(requiredLockObservations >= requiredLowestClusterObservations),
       assert(lockClusterToleranceMeters > 0),
       assert(lockClusterToleranceMeters <= heightClusterToleranceMeters),
       assert(relockDropMeters >= 0),
       assert(maxObservationsPerCell >= requiredLockObservations),
       assert(slopeFitRidge > 0);

  final double spacingMeters;
  final double nearCenterRadiusMeters;
  final int requiredStableObservations;
  final double maxLocalSlopeDegrees;
  final double verticalNoiseToleranceMeters;
  final double heightClusterToleranceMeters;
  final int requiredLowestClusterObservations;
  final int maxObservationsPerCell;

  /// Evidence a cell needs before its height locks: this many near-centre
  /// observations inside a band no taller than [lockClusterToleranceMeters],
  /// none of them read off a fitted surface.
  ///
  /// The tolerance is not tight, deliberately. Everything eligible to lock is
  /// a real measurement of something, and real measurements through grass
  /// scatter; demanding millimetre agreement would only ever be satisfied by
  /// the fitted readings that are excluded anyway. Strictness lives in the
  /// count and in the exclusion, not in the band width.
  final int requiredLockObservations;
  final double lockClusterToleranceMeters;

  /// Extra drop a fresh lock must clear, on top of the full lock criteria,
  /// before it replaces a locked height.
  ///
  /// Zero by default, and that is deliberate. A minimum step looks like
  /// sensible protection against a cell creeping downward, but the world
  /// frame the heights are measured against does not hold still: as tracking
  /// refines, the origin shifts, and the same physical ground starts
  /// reporting slightly lower. Those corrections arrive a centimetre at a
  /// time, so any minimum step rejects every one of them individually while
  /// the error accumulates - locked cells climb away from the ground and
  /// nothing can pull them back.
  ///
  /// Requiring a full lock band to move a locked height is already what
  /// stops noise walking a cell down: five near-centre readings, none off a
  /// fitted surface, agreeing within the lock tolerance. That is corroborated
  /// evidence, not drift, and it should be believed at whatever size it
  /// arrives.
  final double relockDropMeters;

  /// Ridge penalty (in m², the units of the fit's `sum(dx^2)`) pulling the
  /// per-cell slope estimate toward horizontal when the observations do not
  /// clearly support a tilt. Without it three observations define a plane
  /// exactly and would always report zero scatter; with it, a thinly
  /// evidenced cell keeps a little of its tilt in the residual, which is
  /// the honest answer when tilt and noise cannot be told apart.
  final double slopeFitRidge;

  /// How far a cell's height must move from the one it last published before
  /// the move is worth reporting. Published heights only ever drop, so a
  /// settled cell normally recomputes the identical value and this only
  /// absorbs float jitter in a re-derived median. Well below the
  /// centimetre-scale corrections the relock rules exist to follow.
  static const _heightPublishToleranceMeters = 0.001;

  /// The same, for [MeasureObservationGridPoint.spreadMeters]. Spread is
  /// recomputed from a changing observation set on every reading, so without
  /// a tolerance here a cell would report a change for every sample that
  /// landed in it. Its only reader prints whole centimetres, so half a
  /// centimetre of resolution is invisible.
  static const _spreadPublishToleranceMeters = 0.005;

  final Map<MeasureObservationCellId, List<_MeasureObservation>> _observations =
      {};
  final Map<MeasureObservationCellId, MeasureObservationGridPoint> _points = {};

  int get populatedCellCount => _points.length;

  /// Current trusted point snapshot. Each populated 1 m cell contributes
  /// exactly one point to both the visualization and the fitted surface.
  Iterable<MeasureObservationGridPoint> get points => _points.values;

  /// Adds a real observed ground hit. Returns a grid point only when this
  /// reading changed what the cell publishes: null while the cell is still
  /// blank, and null again once it has settled and a further reading leaves
  /// its height, spread, source and lock state where they were.
  ///
  /// Callers draw and re-fit from the return value, and on a depth device
  /// hundreds of readings land in the same handful of cells every drain.
  /// Reporting each of those as a change would redraw the whole neighbourhood
  /// for readings that moved nothing.
  ///
  /// Stability is slope-aware: two observations may differ in height by
  /// their horizontal separation times tan([maxLocalSlopeDegrees]), plus a
  /// sensor-noise allowance. Absolute height relative to the basket and the
  /// fitted surface model are never consulted.
  ///
  /// [source] labels the evidence the reading came from. It never affects
  /// whether a cell populates, but it does gate locking: readings off a
  /// fitted surface can never commit a height. It defaults to a measured
  /// class for callers that do not track provenance, so an unlabelled
  /// reading is treated as a real measurement rather than silently barred
  /// from locking.
  MeasureObservationGridPoint? addObservation({
    required double x,
    required double z,
    required double height,
    MeasureObservationSource source = MeasureObservationSource.depth,
  }) {
    final cellId = (
      x: (x / spacingMeters).round(),
      z: (z / spacingMeters).round(),
    );
    final observation = _MeasureObservation(
      x: x,
      z: z,
      height: height,
      source: source,
    );
    final observations = _observations.putIfAbsent(cellId, () => []);
    observations.add(observation);
    if (observations.length > maxObservationsPerCell) {
      observations.removeAt(0);
    }

    final stable = [
      for (final candidate in observations)
        if (_areSlopeConsistent(observation, candidate)) candidate,
    ];
    if (stable.length < requiredStableObservations) return null;

    final centerX = cellId.x * spacingMeters;
    final centerZ = cellId.z * spacingMeters;
    final nearCenter = [
      for (final candidate in stable)
        if (_horizontalDistance(
              x1: candidate.x,
              z1: candidate.z,
              x2: centerX,
              z2: centerZ,
            ) <=
            nearCenterRadiusMeters)
          candidate,
    ];
    final hasNearCenterObservations = nearCenter.isNotEmpty;
    final heightSource = hasNearCenterObservations ? nearCenter : stable;
    final existing = _points[cellId];

    // Locking reads only from near-centre observations. That is where the
    // published point sits, and picking the lowest band across a whole cell
    // would bias a sloping one toward its downhill corner.
    //
    // Readings off a fitted surface are excluded outright. A plane laid over
    // tall grass sits at canopy height, and because its readings come off a
    // mathematical surface rather than the ground they agree almost exactly
    // - passing any tightness test while being consistently too high. Left
    // eligible they cement the wrong height instantly, and the scattered
    // readings that did reach the ground can never outvote them. A cell with
    // nothing but fitted readings stays provisional and keeps showing its
    // estimate; it just never commits.
    final lockCandidates = [
      for (final candidate in nearCenter)
        if (candidate.source != MeasureObservationSource.mappedSurface)
          candidate,
    ];
    final lockBand = _lowestBand(
      lockCandidates,
      toleranceMeters: lockClusterToleranceMeters,
      minimumCount: requiredLockObservations,
    );
    final lockHeight = lockBand == null
        ? null
        : _median(lockBand.map((sample) => sample.height));

    final double acceptedHeight;
    final bool locked;
    if (existing != null && existing.locked) {
      // A locked height never rises. It only moves for a fresh lock that
      // clears the same bar and sits clearly lower - a deliberate re-lock on
      // a better look at the ground, never a drift.
      acceptedHeight =
          lockHeight != null && lockHeight <= existing.height - relockDropMeters
          ? lockHeight
          : existing.height;
      locked = true;
    } else if (lockHeight != null) {
      acceptedHeight = lockHeight;
      locked = true;
    } else {
      final candidate = hasNearCenterObservations
          ? _nearCenterHeight(heightSource)
          : _median(heightSource.map((sample) => sample.height));
      // A published height never rises, locked or not. Letting settling
      // cells float both ways looked more principled - the best current
      // estimate, unconstrained - but vegetation error only ever points one
      // way, so an unconstrained estimate drifts upward as later readings
      // catch grass the earlier ones saw past. Cells swept in passing rarely
      // reach a lock, so in practice most of the grid was left free to climb.
      // Downward moves still apply at once: they have already cleared the
      // lowest-band rule, and lower is the direction evidence can trust.
      acceptedHeight = existing == null
          ? candidate
          : min(existing.height, candidate);
      locked = false;
    }

    final point = MeasureObservationGridPoint(
      cellId: cellId,
      x: centerX,
      z: centerZ,
      height: acceptedHeight,
      spreadMeters: _detrendedSpread(heightSource),
      source: _dominantSource(heightSource),
      locked: locked,
    );
    // Compared against what the cell last *published*, not against the last
    // value computed. Keeping the published point as the baseline is what
    // bounds the suppression: a cell creeping by a fraction of the tolerance
    // per reading still publishes as soon as the total move clears it,
    // instead of drifting arbitrarily far in steps that each look unchanged.
    if (existing != null && _publishedStateUnchanged(existing, point)) {
      return null;
    }
    _points[cellId] = point;
    return point;
  }

  /// Whether [next] would draw and fit identically to the already-published
  /// [previous], within the publish tolerances.
  bool _publishedStateUnchanged(
    MeasureObservationGridPoint previous,
    MeasureObservationGridPoint next,
  ) =>
      next.source == previous.source &&
      next.locked == previous.locked &&
      (next.height - previous.height).abs() <= _heightPublishToleranceMeters &&
      (next.spreadMeters - previous.spreadMeters).abs() <=
          _spreadPublishToleranceMeters;

  /// The lowest band of [observations] spanning at most [toleranceMeters]
  /// from its own lowest member and holding at least [minimumCount], or null
  /// when none qualifies.
  ///
  /// Bands are searched upward because vegetation only ever reads high: grass
  /// blades and needles sit above the dirt, so the lowest corroborated level
  /// is the best candidate for real ground. Requiring [minimumCount] members
  /// is what stops a single stray low reading from becoming that level.
  static List<_MeasureObservation>? _lowestBand(
    List<_MeasureObservation> observations, {
    required double toleranceMeters,
    required int minimumCount,
  }) {
    final sorted = List<_MeasureObservation>.of(observations)
      ..sort((a, b) => a.height.compareTo(b.height));
    var band = <_MeasureObservation>[];
    for (final observation in sorted) {
      if (band.isEmpty ||
          observation.height - band.first.height <= toleranceMeters) {
        band.add(observation);
        continue;
      }
      if (band.length >= minimumCount) return band;
      band = [observation];
    }
    return band.length >= minimumCount ? band : null;
  }

  /// Provisional height for a cell that has not locked yet: the lowest
  /// loosely grouped band with independent support, falling back to the
  /// median so one low reading cannot pull the point down on its own.
  double _nearCenterHeight(List<_MeasureObservation> observations) {
    final band = _lowestBand(
      observations,
      toleranceMeters: heightClusterToleranceMeters,
      minimumCount: requiredLowestClusterObservations,
    );
    return _median((band ?? observations).map((sample) => sample.height));
  }

  bool _areSlopeConsistent(
    _MeasureObservation first,
    _MeasureObservation second,
  ) {
    final horizontalDistance = _horizontalDistance(
      x1: first.x,
      z1: first.z,
      x2: second.x,
      z2: second.z,
    );
    final maxGradient = tan(maxLocalSlopeDegrees * pi / 180);
    final allowedHeightDifference =
        verticalNoiseToleranceMeters + horizontalDistance * maxGradient;
    return (first.height - second.height).abs() <= allowedHeightDifference;
  }

  void clear() {
    _observations.clear();
    _points.clear();
  }

  static double _horizontalDistance({
    required double x1,
    required double z1,
    required double x2,
    required double z2,
  }) {
    final dx = x2 - x1;
    final dz = z2 - z1;
    return sqrt(dx * dx + dz * dz);
  }

  /// The evidence class behind most of [observations] - what the runtime was
  /// mostly able to see here. Ties go to the stronger class, so a cell only
  /// reports a weaker source when that source genuinely carried it.
  static MeasureObservationSource _dominantSource(
    List<_MeasureObservation> observations,
  ) {
    final counts = <MeasureObservationSource, int>{};
    for (final observation in observations) {
      counts[observation.source] = (counts[observation.source] ?? 0) + 1;
    }
    var best = MeasureObservationSource.mappedSurface;
    var bestCount = 0;
    // Enum order is strongest first, so scanning it in order lets ties fall
    // to the stronger class without a separate comparison.
    for (final source in MeasureObservationSource.values) {
      final count = counts[source] ?? 0;
      if (count > bestCount) {
        best = source;
        bestCount = count;
      }
    }
    return best;
  }

  /// How much [observations] disagree once the cell's own tilt is taken out.
  ///
  /// Observations sit at different places inside the cell, so on sloping
  /// ground their raw height range is dominated by the slope itself - a
  /// perfectly measured 10% slope spans 5 cm across half a metre. Fitting a
  /// tilted plane through them first and reporting the range of the
  /// *residuals* leaves only the part the slope cannot explain, which is the
  /// measurement scatter the field test actually cares about.
  ///
  /// The fit is centred on the observations' centroid and ridge-regularised
  /// by [slopeFitRidge]; see that field for why the penalty matters.
  double _detrendedSpread(List<_MeasureObservation> observations) {
    if (observations.length < 2) return 0;

    var meanX = 0.0;
    var meanZ = 0.0;
    var meanHeight = 0.0;
    for (final observation in observations) {
      meanX += observation.x;
      meanZ += observation.z;
      meanHeight += observation.height;
    }
    meanX /= observations.length;
    meanZ /= observations.length;
    meanHeight /= observations.length;

    // Ridge-penalised normal equations for height ≈ slopeX·dx + slopeZ·dz,
    // in centroid-relative coordinates so the constant term drops out.
    var sumXX = slopeFitRidge;
    var sumXZ = 0.0;
    var sumZZ = slopeFitRidge;
    var sumXHeight = 0.0;
    var sumZHeight = 0.0;
    for (final observation in observations) {
      final dx = observation.x - meanX;
      final dz = observation.z - meanZ;
      final dHeight = observation.height - meanHeight;
      sumXX += dx * dx;
      sumXZ += dx * dz;
      sumZZ += dz * dz;
      sumXHeight += dx * dHeight;
      sumZHeight += dz * dHeight;
    }

    final determinant = sumXX * sumZZ - sumXZ * sumXZ;
    // The ridge keeps this positive; the guard only covers degenerate input.
    final slopeX = determinant.abs() < 1e-12
        ? 0.0
        : (sumZZ * sumXHeight - sumXZ * sumZHeight) / determinant;
    final slopeZ = determinant.abs() < 1e-12
        ? 0.0
        : (sumXX * sumZHeight - sumXZ * sumXHeight) / determinant;

    var lowest = double.infinity;
    var highest = double.negativeInfinity;
    for (final observation in observations) {
      final residual =
          (observation.height - meanHeight) -
          slopeX * (observation.x - meanX) -
          slopeZ * (observation.z - meanZ);
      lowest = min(lowest, residual);
      highest = max(highest, residual);
    }
    return highest > lowest ? highest - lowest : 0;
  }

  static double _median(Iterable<double> values) {
    final sorted = values.toList()..sort();
    final middle = sorted.length ~/ 2;
    if (sorted.length.isOdd) return sorted[middle];
    return (sorted[middle - 1] + sorted[middle]) / 2;
  }
}

class _MeasureObservation {
  const _MeasureObservation({
    required this.x,
    required this.z,
    required this.height,
    required this.source,
  });

  final double x;
  final double z;
  final double height;
  final MeasureObservationSource source;
}
