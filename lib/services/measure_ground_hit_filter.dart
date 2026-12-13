import 'dart:math';

import 'package:dgputt/services/measure_ar_types.dart';

/// Requires a compact cluster of observed surface hits before returning a
/// stable ground point. A single depth spike or plane refinement therefore
/// cannot become the measurement origin.
class MeasureGroundHitFilter {
  MeasureGroundHitFilter({
    this.requiredSamples = 5,
    this.maxHorizontalSpreadMeters = 0.08,
    this.maxVerticalSpreadMeters = 0.05,
    this.minSurfaceNormalUp = 0.9,
    this.accepts = _acceptsRealGeometry,
  }) : assert(requiredSamples > 0),
       assert(maxHorizontalSpreadMeters > 0),
       assert(maxVerticalSpreadMeters > 0),
       assert(minSurfaceNormalUp >= 0 && minSurfaceNormalUp <= 1);

  static bool _acceptsRealGeometry(MeasureArHit hit) => hit.onRealGeometry;

  final int requiredSamples;
  final double maxHorizontalSpreadMeters;
  final double maxVerticalSpreadMeters;
  final double minSurfaceNormalUp;

  /// Which hits this instance will cluster; anything else resets it.
  final bool Function(MeasureArHit hit) accepts;

  final List<MeasureArHit> _hits = [];

  void clear() => _hits.clear();

  /// Adds [hit] and returns a coordinate-wise median once the most recent
  /// hits agree spatially. Hits this instance does not [accepts] and
  /// discontinuities reset the cluster, requiring fresh evidence at the new
  /// location.
  MeasureArHit? add(MeasureArHit hit) {
    if (!accepts(hit)) {
      clear();
      return null;
    }
    final normalUp = hit.surfaceNormalUp;
    if (normalUp != null && normalUp < minSurfaceNormalUp) {
      clear();
      return null;
    }

    _hits.add(hit);
    if (_hits.length > requiredSamples) _hits.removeAt(0);

    if (!_isCompact()) {
      _hits
        ..clear()
        ..add(hit);
      return null;
    }
    if (_hits.length < requiredSamples) return null;

    final x = _median(_hits.map((sample) => sample.position.x));
    final y = _median(_hits.map((sample) => sample.position.y));
    final z = _median(_hits.map((sample) => sample.position.z));
    final distance = _median(_hits.map((sample) => sample.distanceMeters));
    final normals = _hits
        .map((sample) => sample.surfaceNormalUp)
        .whereType<double>();
    final latest = _hits.last;
    return MeasureArHit(
      kind: latest.kind,
      position: latest.position.clone()..setValues(x, y, z),
      distanceMeters: distance,
      planeId: latest.planeId,
      surfaceNormalUp: normals.isEmpty ? null : _median(normals),
    );
  }

  bool _isCompact() {
    if (_hits.length < 2) return true;
    var minX = double.infinity;
    var maxX = double.negativeInfinity;
    var minY = double.infinity;
    var maxY = double.negativeInfinity;
    var minZ = double.infinity;
    var maxZ = double.negativeInfinity;
    for (final hit in _hits) {
      minX = min(minX, hit.position.x);
      maxX = max(maxX, hit.position.x);
      minY = min(minY, hit.position.y);
      maxY = max(maxY, hit.position.y);
      minZ = min(minZ, hit.position.z);
      maxZ = max(maxZ, hit.position.z);
    }
    return sqrt(pow(maxX - minX, 2) + pow(maxZ - minZ, 2)) <=
            maxHorizontalSpreadMeters &&
        maxY - minY <= maxVerticalSpreadMeters;
  }

  static double _median(Iterable<double> values) {
    final sorted = values.toList()..sort();
    final middle = sorted.length ~/ 2;
    if (sorted.length.isOdd) return sorted[middle];
    return (sorted[middle - 1] + sorted[middle]) / 2;
  }
}
