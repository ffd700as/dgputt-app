import 'dart:typed_data' show Float64List;
import 'dart:ui' show Color;

import 'package:dgputt/services/measure_ar_codec.dart';
import 'package:dgputt/services/measure_ar_types.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vector_math/vector_math_64.dart';

void main() {
  group('matrices and vectors', () {
    test('matrix round trip preserves every element column-major', () {
      final matrix = Matrix4.compose(
        Vector3(1.5, -2.25, 3.0),
        Quaternion.axisAngle(Vector3(0, 1, 0), 0.7),
        Vector3.all(1),
      );
      final encoded = MeasureArCodec.encodeMatrix4(matrix);
      expect(encoded, hasLength(16));
      // Column-major: translation lands in slots 12..14, like OpenGL.
      expect(encoded[12], 1.5);
      expect(encoded[13], -2.25);
      expect(encoded[14], 3.0);
      final decoded = MeasureArCodec.decodeMatrix4(encoded);
      for (var i = 0; i < 16; i++) {
        expect(decoded.storage[i], closeTo(matrix.storage[i], 1e-12));
      }
    });

    test('vector round trip', () {
      final vector = Vector3(0.25, -1.75, 12.5);
      final decoded = MeasureArCodec.decodeVector3(
        MeasureArCodec.encodeVector3(vector),
      );
      expect(decoded.x, vector.x);
      expect(decoded.y, vector.y);
      expect(decoded.z, vector.z);
    });

    test('decode accepts integer-valued channel numbers', () {
      final decoded = MeasureArCodec.decodeVector3(<num>[1, 2, 3]);
      expect(decoded, Vector3(1, 2, 3));
    });
  });

  group('geometry encoding', () {
    const material = MeasureArMaterial(color: Color(0xFFAA8844), alpha: 0.65);

    test('material encodes ARGB and alpha', () {
      final encoded = MeasureArCodec.encodeMaterial(material);
      expect(encoded['color'], 0xFFAA8844);
      expect(encoded['alpha'], 0.65);
      expect(MeasureArCodec.decodeColor(encoded['color']), material.color);
    });

    test('box carries dimensions and material', () {
      final encoded = MeasureArCodec.encodeGeometry(
        const MeasureArBox(
          width: 0.08,
          height: 0.004,
          length: 0.003,
          material: material,
        ),
      );
      expect(encoded['type'], 'box');
      expect(encoded['width'], 0.08);
      expect(encoded['height'], 0.004);
      expect(encoded['length'], 0.003);
      expect(encoded['color'], 0xFFAA8844);
      expect(encoded['alpha'], 0.65);
    });

    test('cylinder, tube and text carry their parameters', () {
      expect(
        MeasureArCodec.encodeGeometry(
          const MeasureArCylinder(
            radius: 0.05,
            height: 1.5,
            material: material,
          ),
        ),
        containsPair('type', 'cylinder'),
      );
      final tube = MeasureArCodec.encodeGeometry(
        const MeasureArTube(
          innerRadius: 0.06,
          outerRadius: 0.066,
          height: 0.004,
          material: material,
        ),
      );
      expect(tube['type'], 'tube');
      expect(tube['innerRadius'], 0.06);
      expect(tube['outerRadius'], 0.066);
      final text = MeasureArCodec.encodeGeometry(
        const MeasureArText(text: '10 m · 33 ft', material: material),
      );
      expect(text['type'], 'text');
      expect(text['text'], '10 m · 33 ft');
    });
  });

  group('hit decoding', () {
    test('decodes kind, position, distance and plane id', () {
      final hit = MeasureArCodec.decodeHit({
        'kind': 'planeGeometry',
        'position': [1.0, -0.5, 2.0],
        'distance': 1.25,
        'planeId': 'plane_3',
        'normalUp': 0.94,
      });
      expect(hit.kind, MeasureArHitKind.planeGeometry);
      expect(hit.position, Vector3(1.0, -0.5, 2.0));
      expect(hit.distanceMeters, 1.25);
      expect(hit.planeId, 'plane_3');
      expect(hit.surfaceNormalUp, 0.94);
      expect(hit.onRealGeometry, isTrue);
      expect(hit.onDetectedPlane, isTrue);
    });

    test('normal remains optional for backends without orientation', () {
      final hit = MeasureArCodec.decodeHit({
        'kind': 'planeGeometry',
        'position': [0.0, 0.0, 0.0],
        'distance': 1.0,
        'planeId': null,
      });

      expect(hit.surfaceNormalUp, isNull);
    });

    test('kind classification matches the calibration gates', () {
      MeasureArHit hitOf(String kind) => MeasureArCodec.decodeHit({
        'kind': kind,
        'position': [0.0, 0.0, 0.0],
        'distance': 1.0,
        'planeId': null,
      });
      // Real observed surface: samples + reticle lock.
      expect(hitOf('planeExtent').onRealGeometry, isTrue);
      final depth = hitOf('depth');
      expect(depth.onRealGeometry, isTrue);
      expect(depth.onDetectedPlane, isFalse);
      // Infinite plane extension: detected, but not real observed ground.
      final infinite = hitOf('planeInfinite');
      expect(infinite.onRealGeometry, isFalse);
      expect(infinite.onDetectedPlane, isTrue);
      // Estimated: visible reticle only, no lock.
      final estimated = hitOf('estimated');
      expect(estimated.onRealGeometry, isFalse);
      expect(estimated.onDetectedPlane, isFalse);
    });

    test('the reconstructed mesh is observed surface, but a fitted one', () {
      MeasureArHit hitOf(String kind) => MeasureArCodec.decodeHit({
        'kind': kind,
        'position': [0.0, 0.0, 0.0],
        'distance': 1.0,
        'planeId': null,
      });
      // Real measured surface - the reticle may sit on it and the origin
      // may be dropped on it - but voxel-smoothed and lagging, so it is
      // classed with the fitted surfaces that can never lock a height.
      final mesh = hitOf('mesh');
      expect(mesh.onRealGeometry, isTrue);
      expect(mesh.onFittedSurface, isTrue);
      expect(mesh.onDetectedPlane, isFalse);
      expect(mesh.onObservedPoint, isFalse);
      // Per-frame depth is the one measured class that is not fitted.
      expect(hitOf('depth').onFittedSurface, isFalse);
      expect(hitOf('planeGeometry').onFittedSurface, isTrue);
    });

    test('decodes a hit list in order', () {
      final hits = MeasureArCodec.decodeHits([
        {
          'kind': 'estimated',
          'position': [0.0, 0.0, 1.0],
          'distance': 2.0,
          'planeId': null,
        },
        {
          'kind': 'planeGeometry',
          'position': [0.0, 0.0, 2.0],
          'distance': 3.0,
          'planeId': 'plane_1',
        },
      ]);
      expect(hits, hasLength(2));
      expect(hits[0].kind, MeasureArHitKind.estimated);
      expect(hits[1].planeId, 'plane_1');
    });
  });

  group('plane and tracking decoding', () {
    test('decodes a plane event', () {
      final transform = Matrix4.translation(Vector3(2, 0.1, -3));
      final plane = MeasureArCodec.decodePlane({
        'id': 'plane_7',
        'center': [2.0, 0.1, -3.0],
        'extent': 1.4,
        'transform': MeasureArCodec.encodeMatrix4(transform),
      });
      expect(plane.id, 'plane_7');
      expect(plane.center, Vector3(2.0, 0.1, -3.0));
      expect(plane.extentMeters, 1.4);
      expect(plane.transform.getTranslation(), Vector3(2, 0.1, -3));
    });

    test('decodes bulk ground samples from a flat triple run', () {
      final samples = MeasureArCodec.decodeGroundSamples(<double>[
        1, 2, 3, //
        -4, -5, -6,
      ]);
      expect(samples, hasLength(2));
      expect(samples[0], Vector3(1, 2, 3));
      expect(samples[1], Vector3(-4, -5, -6));
    });

    test('bulk ground samples tolerate an absent or empty payload', () {
      expect(MeasureArCodec.decodeGroundSamples(null), isEmpty);
      expect(MeasureArCodec.decodeGroundSamples(<double>[]), isEmpty);
    });

    test('bulk ground samples drop a trailing partial triple', () {
      // A truncated payload should cost the stragglers, not the drain.
      expect(MeasureArCodec.decodeGroundSamples(<double>[1, 2, 3, 9, 9]), [
        Vector3(1, 2, 3),
      ]);
    });

    test('bulk ground samples decode the packed payload iOS sends', () {
      // What FlutterStandardTypedData(float64:) arrives as - the shape the
      // native drain actually uses, decoded without boxing a component.
      final samples = MeasureArCodec.decodeGroundSamples(
        Float64List.fromList(<double>[1, 2, 3, -4, -5, -6]),
      );
      expect(samples, hasLength(2));
      expect(samples[0], Vector3(1, 2, 3));
      expect(samples[1], Vector3(-4, -5, -6));
    });

    test('a packed payload obeys the same emptiness and truncation rules', () {
      expect(MeasureArCodec.decodeGroundSamples(Float64List(0)), isEmpty);
      expect(
        MeasureArCodec.decodeGroundSamples(
          Float64List.fromList(<double>[1, 2, 3, 9, 9]),
        ),
        [Vector3(1, 2, 3)],
      );
    });

    test('decodes tracking states by name', () {
      expect(
        MeasureArCodec.decodeTrackingState('normal'),
        MeasureArTrackingState.normal,
      );
      expect(
        MeasureArCodec.decodeTrackingState('limited'),
        MeasureArTrackingState.limited,
      );
      expect(
        MeasureArCodec.decodeTrackingState('notAvailable'),
        MeasureArTrackingState.notAvailable,
      );
    });
  });

  group('batched node updates', () {
    test('an update carries only the fields it actually set', () {
      final encoded = MeasureArCodec.encodeNodeUpdate(
        const MeasureArNodeUpdate(name: 'dot'),
      );

      expect(encoded, {'name': 'dot'});
    });

    test('a full update encodes every field in the wire shape', () {
      final encoded = MeasureArCodec.encodeNodeUpdate(
        MeasureArNodeUpdate(
          name: 'dot',
          position: Vector3(1, 2, 3),
          transform: Matrix4.identity(),
          material: const MeasureArMaterial(
            color: Color(0xFF102030),
            alpha: 0.5,
          ),
          hidden: true,
        ),
      );

      expect(encoded['name'], 'dot');
      expect(encoded['position'], [1.0, 2.0, 3.0]);
      expect(encoded['transform'], hasLength(16));
      // Material spreads flat, matching what setMaterial already sends.
      expect(
        MeasureArCodec.decodeColor(encoded['color']),
        const Color(0xFF102030),
      );
      expect(encoded['alpha'], 0.5);
      expect(encoded['hidden'], isTrue);
    });

    test('a moved-only node sends no style or visibility payload', () {
      final encoded = MeasureArCodec.encodeNodeUpdate(
        MeasureArNodeUpdate(name: 'dot', position: Vector3(0, 1, 0)),
      );

      expect(encoded.keys, unorderedEquals(['name', 'position']));
    });

    test('a batch preserves the order its updates were collected in', () {
      final encoded = MeasureArCodec.encodeNodeUpdates([
        const MeasureArNodeUpdate(name: 'first'),
        const MeasureArNodeUpdate(name: 'second'),
        const MeasureArNodeUpdate(name: 'third'),
      ]);

      expect(
        [for (final update in encoded) (update! as Map)['name']],
        ['first', 'second', 'third'],
      );
    });
  });
}
