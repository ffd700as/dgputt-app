import 'dart:math';

/// One trusted point from the fixed 1 m observation grid, in origin-relative
/// metres.
class MeasureSurfacePoint {
  const MeasureSurfacePoint({
    required this.x,
    required this.z,
    required this.height,
  });

  final double x;
  final double z;
  final double height;
}

/// The green's ground surface, interpolated directly from the observation
/// grid rather than fitted to a shape family.
///
/// The marks sit on a regular integer-metre lattice, so height comes from
/// bilinear interpolation over the four lattice corners of whichever cell the
/// query falls in - the standard way gridded elevation data is read.
///
/// Corners that were never measured are simply dropped and the remaining
/// weights rescaled. That stays continuous: at any cell edge only the two
/// corners lying on that edge carry weight, and both neighbouring cells share
/// them, so the two sides always agree. When no surrounding corner carries
/// weight the height falls back to a blend of the closest few marks, letting
/// the nearest dominate, which continues the surface outward from the edge of
/// what was walked without stepping where the closest mark changes.
///
/// Only local marks are consulted, deliberately. Averaging every mark
/// regardless of distance sounds harmless - distant ones weigh little - but
/// their combined pull is a standing bias toward the global mean, worst at
/// the edge of the walked area where the surrounding data is one-sided. That
/// flattens real slopes exactly where the longest rings sit. Reading only the
/// enclosing cell removes that entirely, and is exact along a measured line
/// rather than merely close.
///
/// Being a weighted blend of real marks, the result can never fall outside
/// the range of the data - no invented cliffs, and no overshoot past the edge
/// of coverage.
///
/// The surface only supplies heights - where on the ground a ring or marker
/// sits. Distances are straight lines from the basket base
/// ([lineOfSightDistance]), so nothing integrates along the terrain.
///
/// This deliberately models nothing about greens: whatever the user walked
/// over is what the rings sit on. Terrain the parametric predecessor would
/// have flattened into a plane or rounded into a dome now renders as measured.
///
/// Pure math, no AR/UI dependencies - the session feeds grid points in and
/// applies the resulting heights to the scene.
class MeasureSurfaceField {
  /// How close a location must be to a real observation to count as measured
  /// ground rather than extrapolation. A little over one cell, so a scanned
  /// line of cells reads as covered without claiming the gaps beside it.
  static const double coverageRadiusMeters = 1.5;

  /// Line-of-sight inversion stops once a step moves the radius less than
  /// this, or after [_maxLineOfSightIterations] steps regardless.
  static const double _lineOfSightToleranceMeters = 0.001;
  static const int _maxLineOfSightIterations = 6;

  /// Lattice spacing of the observation grid the marks come from.
  static const double _spacingMeters = 1.0;

  /// Below this total corner weight the enclosing cell is treated as having
  /// no usable corners at all, and the nearest-mark fallback takes over.
  static const double _minCornerWeight = 1e-9;

  /// Marks blended by the outside-the-lattice fallback. Few enough to stay
  /// local, enough that the result cannot step as the closest mark changes.
  static const int _fallbackMarkCount = 4;

  /// A query this close to a mark simply takes its height, which keeps the
  /// weighting from dividing by a vanishing distance.
  static const double _fallbackOnMarkMeters = 1e-6;

  /// Every mark backing the surface, indexed by lattice cell - the real
  /// measurements plus the implicit origin where the basket's own cell was
  /// never measured. This is what corner lookup and the nearest-mark
  /// fallback both read, so the two can never disagree about what exists.
  final Map<({int x, int z}), double> _heights = {};

  /// The real measurements only, for coverage queries: the implicit origin
  /// is an assumption about the basket, not ground anyone walked.
  final List<MeasureSurfacePoint> _points = [];

  /// [_points] indexed by lattice cell, for the bounded coverage lookup.
  final Map<({int x, int z}), MeasureSurfacePoint> _measuredCells = {};

  bool _dirty = false;

  /// True when points arrived since the session last applied the surface.
  bool get hasNewSamples => _dirty;

  /// Trusted grid points backing the surface, excluding the implicit origin.
  int get pointCount => _points.length;

  /// Replaces all inputs with the latest trusted grid-point snapshot.
  ///
  /// The calibrated basket origin sits ON the ground by construction, so it
  /// is itself a ground mark at height 0 and anchors the surface before any
  /// cell is populated. A real measurement of the basket's own cell replaces
  /// it rather than competing with it - two marks at one lattice position
  /// would make the corner lookup ambiguous.
  void replacePoints(Iterable<MeasureSurfacePoint> points) {
    _heights.clear();
    _measuredCells.clear();
    _points
      ..clear()
      ..addAll(points);
    for (final point in _points) {
      final cell = _cellOf(point.x, point.z);
      _heights[cell] = point.height;
      _measuredCells[cell] = point;
    }
    _heights.putIfAbsent(_originCell, () => 0);
    _dirty = true;
  }

  void clear() {
    _heights
      ..clear()
      ..[_originCell] = 0;
    _points.clear();
    _measuredCells.clear();
    _dirty = false;
  }

  static const ({int x, int z}) _originCell = (x: 0, z: 0);

  static ({int x, int z}) _cellOf(double x, double z) =>
      (x: (x / _spacingMeters).round(), z: (z / _spacingMeters).round());

  /// Marks the current snapshot as applied.
  void markApplied() => _dirty = false;

  /// Ground elevation relative to the origin at horizontal offset ([x],[z]).
  double heightAt({required double x, required double z}) {
    final gridX = x / _spacingMeters;
    final gridZ = z / _spacingMeters;
    final cellX = gridX.floor();
    final cellZ = gridZ.floor();
    // Position within the cell, so the four corner weights sum to one.
    final u = gridX - cellX;
    final v = gridZ - cellZ;

    var weightedSum = 0.0;
    var weightSum = 0.0;
    void corner(int x, int z, double weight) {
      if (weight <= 0) return;
      final height = _heights[(x: x, z: z)];
      if (height == null) return;
      weightedSum += weight * height;
      weightSum += weight;
    }

    corner(cellX, cellZ, (1 - u) * (1 - v));
    corner(cellX + 1, cellZ, u * (1 - v));
    corner(cellX, cellZ + 1, (1 - u) * v);
    corner(cellX + 1, cellZ + 1, u * v);

    // Rescaling over the corners that exist keeps the surface continuous:
    // the corners that vanish at a cell edge are exactly the ones already
    // carrying zero weight there.
    if (weightSum > _minCornerWeight) return weightedSum / weightSum;
    return _nearestHeight(x: x, z: z);
  }

  /// Height outside the measured lattice: an inverse-distance blend of the
  /// [_fallbackMarkCount] closest marks, which continues the surface flat
  /// outward from the edge of what was walked rather than trending off in a
  /// direction the marks never showed.
  ///
  /// Taking the single closest mark would be simpler but renders badly. It
  /// is piecewise constant, so it steps every time the closest mark changes
  /// - and a ring crossing partly-measured ground meets those steps at chord
  /// resolution, breaking into visible stairs. Blending a few neighbours
  /// removes the steps while keeping the answer local.
  double _nearestHeight({required double x, required double z}) {
    if (_heights.isEmpty) return 0;
    // Distances to the closest few marks, nearest first.
    final closest = <({double distance, double height})>[];
    for (final entry in _heights.entries) {
      final dx = entry.key.x * _spacingMeters - x;
      final dz = entry.key.z * _spacingMeters - z;
      final candidate = (
        distance: sqrt(dx * dx + dz * dz),
        height: entry.value,
      );
      var slot = closest.length;
      while (slot > 0 && closest[slot - 1].distance > candidate.distance) {
        slot--;
      }
      if (slot >= _fallbackMarkCount) continue;
      closest.insert(slot, candidate);
      if (closest.length > _fallbackMarkCount) closest.removeLast();
    }

    if (closest.isEmpty) return 0;
    // Sitting on a mark, that mark is the answer.
    if (closest.first.distance <= _fallbackOnMarkMeters) {
      return closest.first.height;
    }

    // Modified Shepard weights, scaled by the radius of the selected set:
    // `((R - d) / (R * d))^2` falls to zero exactly at R, so a mark joins
    // and leaves the set carrying no weight. That is what keeps the result
    // continuous as the nearest few change, while still letting the closest
    // mark dominate instead of being averaged away by ones further off.
    final radius = closest.last.distance;
    var weightedSum = 0.0;
    var weightSum = 0.0;
    for (final mark in closest) {
      if (mark.distance >= radius) continue;
      final scaled = (radius - mark.distance) / (radius * mark.distance);
      final weight = scaled * scaled;
      weightedSum += weight * mark.height;
      weightSum += weight;
    }
    if (weightSum > 0) return weightedSum / weightSum;

    // Every selected mark is equidistant, so none of them outranks another.
    var total = 0.0;
    for (final mark in closest) {
      total += mark.height;
    }
    return total / closest.length;
  }

  /// Horizontal distance to the closest real observation - how far this
  /// location is from ground anyone actually walked. Distinguishes measured
  /// ground from extrapolation; the implicit origin point does not count.
  double nearestDistanceMeters({required double x, required double z}) {
    var nearest = double.infinity;
    for (final point in _points) {
      final dx = point.x - x;
      final dz = point.z - z;
      final distance = sqrt(dx * dx + dz * dz);
      if (distance < nearest) nearest = distance;
    }
    return nearest;
  }

  /// Whether ([x],[z]) sits on ground close enough to real observations to
  /// count as measured rather than extrapolated.
  ///
  /// Marks sit on the lattice, so only the few cells within
  /// [coverageRadiusMeters] can possibly qualify - looked up directly rather
  /// than scanning every mark, which matters once hundreds of cells exist
  /// and every ring chord asks.
  bool isMeasuredAt({required double x, required double z}) {
    if (_measuredCells.isEmpty) return false;
    final center = _cellOf(x, z);
    final reach = (coverageRadiusMeters / _spacingMeters).ceil();
    const limit = coverageRadiusMeters * coverageRadiusMeters;
    for (var dx = -reach; dx <= reach; dx++) {
      for (var dz = -reach; dz <= reach; dz++) {
        final point = _measuredCells[(x: center.x + dx, z: center.z + dz)];
        if (point == null) continue;
        final ox = point.x - x;
        final oz = point.z - z;
        if (ox * ox + oz * oz <= limit) return true;
      }
    }
    return false;
  }

  /// Straight-line (line-of-sight) distance from the basket base to the
  /// ground point at horizontal offset ([x],[z]) - the 3D chord between the
  /// two ground points, which is what the readout and every ring measure.
  ///
  /// Only the height at the far end matters, so this costs one surface
  /// lookup however far away the point is. Whatever lies between - crowns,
  /// hollows - is deliberately ignored: the measurement is the sight line,
  /// not the ground underneath it.
  double lineOfSightDistance({required double x, required double z}) {
    final height = heightAt(x: x, z: z);
    return sqrt(x * x + z * z + height * height);
  }

  /// Inverse of [lineOfSightDistance] along bearing ([ux],[uz]): the
  /// horizontal radius whose ground point sits [distance] from the origin in
  /// a straight line. Always <= [distance] - any height difference uses up
  /// part of it.
  ///
  /// Solved by fixed-point iteration on `r = sqrt(d² - h(r)²)`. Ground
  /// heights change slowly with radius, so each step shrinks the error by
  /// roughly `h · slope / r` - two or three surface lookups land well under
  /// a millimetre on any green a person can stand on.
  double horizontalRadiusForLineOfSight({
    required double ux,
    required double uz,
    required double distance,
  }) {
    if (distance <= 0) return 0;
    final squared = distance * distance;
    var r = distance;
    for (var i = 0; i < _maxLineOfSightIterations; i++) {
      final height = heightAt(x: ux * r, z: uz * r);
      // A drop as large as the distance itself has no ground solution on
      // this bearing; hold the ring at the origin rather than go imaginary.
      final next = sqrt(max(0.0, squared - height * height));
      if ((next - r).abs() < _lineOfSightToleranceMeters) return next;
      r = next;
    }
    return r;
  }
}
