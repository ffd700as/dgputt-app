import 'package:dgputt/screens/measure/backends/measure_ar_backend.dart';
import 'package:dgputt/services/measure_ar_types.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vector_math/vector_math_64.dart';

/// Records the single-node calls the seam's default batch implementation
/// makes, so a backend without a batch transport can be shown to behave
/// exactly as the caller would have by hand.
class _RecordingBackend extends MeasureArBackend {
  final List<String> calls = [];

  @override
  Widget buildView() => const SizedBox.shrink();

  @override
  Future<Matrix4?> cameraPose() async => null;

  @override
  Future<List<MeasureArHit>> hitTestScreenCenter() async => const [];

  @override
  void addNode({
    required String name,
    MeasureArGeometry? geometry,
    String? parentName,
    Vector3? position,
    Matrix4? transform,
    bool hidden = false,
  }) => calls.add('addNode($name)');

  @override
  void setPosition(String name, Vector3 position) =>
      calls.add('setPosition($name)');

  @override
  void setTransform(String name, Matrix4 transform) =>
      calls.add('setTransform($name)');

  @override
  void setHidden(String name, bool hidden) => calls.add('setHidden($name)');

  @override
  void setMaterial(String name, MeasureArMaterial material) =>
      calls.add('setMaterial($name)');

  @override
  void removeNode(String name) => calls.add('removeNode($name)');

  @override
  void dispose() {}
}

void main() {
  group('applyNodeUpdates default implementation', () {
    test('forwards each set field to its single-node method', () {
      final backend = _RecordingBackend();

      backend.applyNodeUpdates([
        MeasureArNodeUpdate(
          name: 'dot',
          position: Vector3(1, 2, 3),
          material: const MeasureArMaterial(color: Color(0xFF00FF00)),
          hidden: false,
        ),
      ]);

      expect(backend.calls, [
        'setPosition(dot)',
        'setMaterial(dot)',
        'setHidden(dot)',
      ]);
    });

    test('sends nothing for fields the update left alone', () {
      final backend = _RecordingBackend();

      backend.applyNodeUpdates([
        MeasureArNodeUpdate(name: 'dot', position: Vector3(1, 2, 3)),
      ]);

      expect(backend.calls, ['setPosition(dot)']);
    });

    test('a transform supersedes a position on the same node', () {
      final backend = _RecordingBackend();

      backend.applyNodeUpdates([
        MeasureArNodeUpdate(
          name: 'label',
          position: Vector3(1, 2, 3),
          transform: Matrix4.identity(),
        ),
      ]);

      // A transform carries a whole pose; applying both would move the node
      // twice and leave it wherever the second call happened to land.
      expect(backend.calls, ['setTransform(label)']);
    });

    test('applies updates in the order they were collected', () {
      final backend = _RecordingBackend();

      backend.applyNodeUpdates([
        MeasureArNodeUpdate(name: 'first', position: Vector3.zero()),
        MeasureArNodeUpdate(name: 'second', position: Vector3.zero()),
        MeasureArNodeUpdate(name: 'third', position: Vector3.zero()),
      ]);

      expect(backend.calls, [
        'setPosition(first)',
        'setPosition(second)',
        'setPosition(third)',
      ]);
    });

    test('an empty batch touches the scene not at all', () {
      final backend = _RecordingBackend();

      backend.applyNodeUpdates([]);

      expect(backend.calls, isEmpty);
    });
  });
}
