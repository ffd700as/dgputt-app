import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:dgputt/models/round/course_layout.dart';

class CourseLayoutService {
  final _db = FirebaseFirestore.instance.collection('courseLayouts');

  Future<List<CourseLayout>> getLayoutsForCourse(String courseId) async {
    final snapshot = await _db.where('courseId', isEqualTo: courseId).get();
    return snapshot.docs
        .map((d) => CourseLayout.fromJson({...d.data(), 'id': d.id}))
        .toList();
  }

  Future<CourseLayout?> getLayoutById(String layoutId) async {
    final doc = await _db.doc(layoutId).get();
    if (!doc.exists) return null;
    return CourseLayout.fromJson({...doc.data()!, 'id': doc.id});
  }

  /// Fetch all layouts for [courseId] that are currently active.
  ///
  /// A layout is considered active when its `status` field equals
  /// `'active'`. Time based filtering (using `validFrom`/`validTo`) is not
  /// applied here as very few layouts are typically stored per course.
  Future<List<CourseLayout>> getActiveLayouts(String courseId) async {
    final snapshot = await _db
        .where('courseId', isEqualTo: courseId)
        .where('status', isEqualTo: 'active')
        .get();
    return snapshot.docs
        .map((d) => CourseLayout.fromJson({...d.data(), 'id': d.id}))
        .toList();
  }

  /// Return the most recent active layout for [courseId].
  ///
  /// The returned layout is chosen by sorting the active layouts by
  /// `validFrom` in descending order. If multiple layouts share the same
  /// `validFrom` value, the one with the highest `version` number wins.
  Future<CourseLayout?> getLatestActiveLayout(String courseId) async {
    final active = await getActiveLayouts(courseId);
    if (active.isEmpty) return null;
    active.sort((a, b) {
      final cmp = b.validFrom.compareTo(a.validFrom);
      if (cmp != 0) return cmp;
      return b.version.compareTo(a.version);
    });
    return active.first;
  }

  final FirebaseFunctions _functions = FirebaseFunctions.instance;

  Future<Map<String, dynamic>> createLayout(
    CourseLayout layout, {
    bool deprecatePrevious = true,
  }) async {
    final callable = _functions.httpsCallable('createLayout');
    final holes = layout.holes.entries
        .map((e) => {'no': e.key, 'par': e.value.par})
        .toList();
    try {
      final resp = await callable.call({
        'courseId': layout.courseId,
        'name': layout.name,
        'holes': holes,
        'status': layout.status,
        'deprecatePrevious': deprecatePrevious,
      });
      final data = Map<String, dynamic>.from(resp.data as Map);
      return data;
    } on FirebaseFunctionsException {
      rethrow;
    } catch (e) {
      throw Exception('createLayout failed: $e');
    }
  }

  Future<int> updateLayout(CourseLayout layout) async {
    final callable = _functions.httpsCallable('updateLayout');
    final holes = layout.holes.entries
        .map((e) => {'no': e.key, 'par': e.value.par})
        .toList();
    final resp = await callable.call({
      'layoutId': layout.id,
      'name': layout.name,
      'holes': holes,
    });
    final data = Map<String, dynamic>.from(resp.data as Map);
    return data['version'] as int;
  }

  Future<void> updateLayoutStatus(
    String layoutId,
    String status, {
    bool allowMultipleActive = false,
  }) async {
    final callable = _functions.httpsCallable('updateLayoutStatus');
    await callable.call({
      'layoutId': layoutId,
      'status': status,
      'allowMultipleActive': allowMultipleActive,
    });
  }

  Future<void> deleteLayout(String layoutId) async {
    await _db.doc(layoutId).delete();
  }
}
