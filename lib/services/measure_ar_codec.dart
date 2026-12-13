/// Wire codec for the Measure tool's ARCore method channel.
///
/// The Kotlin side (`android/.../measure/`) mirrors these shapes exactly:
/// vectors as `[x, y, z]`, matrices as 16 column-major doubles (the layout
/// of `Matrix4.storage` and of `android.opengl.Matrix`), colors as ARGB
/// ints, geometry as a `type`-tagged map. Pure functions, unit-tested.
library;

import 'dart:typed_data' show Float64List;
import 'dart:ui' show Color;

import 'package:vector_math/vector_math_64.dart';

import 'package:dgputt/services/measure_ar_types.dart';

class MeasureArCodec {
  MeasureArCodec._();

  static List<double> encodeVector3(Vector3 v) => [v.x, v.y, v.z];

  static Vector3 decodeVector3(Object? value) {
    final list = (value as List).cast<num>();
    return Vector3(list[0].toDouble(), list[1].toDouble(), list[2].toDouble());
  }

  /// Column-major, matching both `Matrix4.storage` and OpenGL.
  static List<double> encodeMatrix4(Matrix4 m) => List.of(m.storage);

  static Matrix4 decodeMatrix4(Object? value) {
    final list = (value as List).cast<num>();
    return Matrix4.fromList([for (final v in list) v.toDouble()]);
  }

  static Map<String, Object?> encodeGeometry(MeasureArGeometry geometry) {
    final base = <String, Object?>{
      'color': geometry.material.color.toARGB32(),
      'alpha': geometry.material.alpha,
    };
    switch (geometry) {
      case MeasureArBox(:final width, :final height, :final length):
        return {
          ...base,
          'type': 'box',
          'width': width,
          'height': height,
          'length': length,
        };
      case MeasureArCylinder(:final radius, :final height):
        return {
          ...base,
          'type': 'cylinder',
          'radius': radius,
          'height': height,
        };
      case MeasureArTube(:final innerRadius, :final outerRadius, :final height):
        return {
          ...base,
          'type': 'tube',
          'innerRadius': innerRadius,
          'outerRadius': outerRadius,
          'height': height,
        };
      case MeasureArText(:final text):
        return {...base, 'type': 'text', 'text': text};
    }
  }

  static Map<String, Object?> encodeMaterial(MeasureArMaterial material) => {
    'color': material.color.toARGB32(),
    'alpha': material.alpha,
  };

  /// One node's changes for the batched `updateNodes` call. Absent keys mean
  /// "leave this alone", matching [MeasureArNodeUpdate]'s null fields, so a
  /// node that only moved carries no style or visibility payload.
  static Map<String, Object?> encodeNodeUpdate(MeasureArNodeUpdate update) => {
    'name': update.name,
    if (update.position != null) 'position': encodeVector3(update.position!),
    if (update.transform != null) 'transform': encodeMatrix4(update.transform!),
    if (update.material != null) ...encodeMaterial(update.material!),
    if (update.hidden != null) 'hidden': update.hidden,
  };

  /// A whole batch, in application order.
  ///
  /// Sent as a list of maps rather than packed arrays: a drain settles tens
  /// of nodes, not thousands, and the saving being chased here is the one
  /// platform message instead of two or three per node - at that size, keys
  /// cost less than the optionality would cost to encode positionally.
  static List<Object?> encodeNodeUpdates(List<MeasureArNodeUpdate> updates) => [
    for (final update in updates) encodeNodeUpdate(update),
  ];

  static MeasureArHitKind decodeHitKind(Object? value) =>
      MeasureArHitKind.values.byName(value as String);

  static MeasureArHit decodeHit(Object? value) {
    final map = (value as Map).cast<Object?, Object?>();
    return MeasureArHit(
      kind: decodeHitKind(map['kind']),
      position: decodeVector3(map['position']),
      distanceMeters: (map['distance'] as num).toDouble(),
      planeId: map['planeId'] as String?,
      surfaceNormalUp: (map['normalUp'] as num?)?.toDouble(),
    );
  }

  static List<MeasureArHit> decodeHits(Object? value) => [
    for (final hit in value as List) decodeHit(hit),
  ];

  /// Bulk ground samples: a flat `[x, y, z, x, y, z, …]` run of world-space
  /// points.
  ///
  /// A drain carries hundreds of points, so they travel as one packed
  /// `Float64List` rather than a list of per-point maps - the standard
  /// codec sends that as a single binary blob, where maps would pay key
  /// encoding for every point. A trailing partial triple is ignored rather
  /// than throwing: a truncated payload should cost the stragglers, not the
  /// whole drain.
  ///
  /// A plain list of numbers is still accepted. `Float64List` is what the
  /// native side sends and the only shape that avoids boxing every
  /// component, but the fallback costs one type check and keeps the codec
  /// honest for any producer that has not packed its payload.
  static List<Vector3> decodeGroundSamples(Object? value) {
    if (value == null) return const [];
    if (value is Float64List) {
      return [
        for (var i = 0; i + 2 < value.length; i += 3)
          Vector3(value[i], value[i + 1], value[i + 2]),
      ];
    }
    final flat = (value as List).cast<num>();
    return [
      for (var i = 0; i + 2 < flat.length; i += 3)
        Vector3(
          flat[i].toDouble(),
          flat[i + 1].toDouble(),
          flat[i + 2].toDouble(),
        ),
    ];
  }

  static MeasureArPlane decodePlane(Object? value) {
    final map = (value as Map).cast<Object?, Object?>();
    return MeasureArPlane(
      id: map['id'] as String,
      center: decodeVector3(map['center']),
      extentMeters: (map['extent'] as num).toDouble(),
      transform: decodeMatrix4(map['transform']),
    );
  }

  static MeasureArTrackingState decodeTrackingState(Object? value) =>
      MeasureArTrackingState.values.byName(value as String);

  /// [Color] equivalent of what [encodeMaterial] sends - used in tests to
  /// assert the ARGB round trip.
  static Color decodeColor(Object? value) => Color(value as int);
}
