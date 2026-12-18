import 'package:material_ui/material_ui.dart';
import 'package:dgputt/models/round/course_layout.dart';
import 'package:dgputt/services/round/course_layout_service.dart';
import 'package:cloud_functions/cloud_functions.dart';

class CourseLayoutProvider with ChangeNotifier {
  final CourseLayoutService _service = CourseLayoutService();

  final Map<String, List<CourseLayout>> _layoutsByCourse = {};
  Map<String, List<CourseLayout>> get layoutsByCourse => _layoutsByCourse;

  bool _loading = false;
  bool get isLoading => _loading;

  Future<void> fetchLayouts(String courseId) async {
    _loading = true;
    notifyListeners();
    final layouts = await _service.getLayoutsForCourse(courseId);
    _layoutsByCourse[courseId] = layouts;
    _loading = false;
    notifyListeners();
  }

  Future<void> updateLayout(CourseLayout layout) async {
    final version = await _service.updateLayout(layout);
    layout.version = version;
    final list = _layoutsByCourse[layout.courseId];
    if (list != null) {
      final index = list.indexWhere((l) => l.id == layout.id);
      if (index != -1) {
        list[index] = layout;
        notifyListeners();
      }
    }
  }

  Future<void> updateLayoutStatus(CourseLayout layout, String status) async {
    await _service.updateLayoutStatus(
      layout.id,
      status,
      allowMultipleActive: true,
    );
    await fetchLayouts(layout.courseId);
  }

  CourseLayout? getLayout(String layoutId) {
    for (final list in _layoutsByCourse.values) {
      for (final layout in list) {
        if (layout.id == layoutId) return layout;
      }
    }
    return null;
  }

  Future<CourseLayout?> fetchLayoutById(String layoutId) async {
    _loading = true;
    notifyListeners();
    final layout = await _service.getLayoutById(layoutId);
    if (layout != null) {
      final list = _layoutsByCourse.putIfAbsent(layout.courseId, () => []);
      if (!list.any((l) => l.id == layout.id)) list.add(layout);
    }
    _loading = false;
    notifyListeners();
    return layout;
  }

  Future<void> createLayout(CourseLayout layout) async {
    _loading = true;
    notifyListeners();

    try {
      final data = await _service.createLayout(layout);
      layout.id = data['layoutId'] as String;
      layout.version = data['version'] as int;
      final list = _layoutsByCourse.putIfAbsent(layout.courseId, () => []);
      list.add(layout);
      await fetchLayouts(layout.courseId);
    } on FirebaseFunctionsException {
      rethrow;
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  /// Return all cached active layouts for [courseId].
  ///
  /// Uses the already fetched layouts stored in [_layoutsByCourse]. If no
  /// layouts have been fetched for the given course, an empty list is
  /// returned.
  List<CourseLayout> activeLayoutsFor(String courseId) {
    final layouts = _layoutsByCourse[courseId];
    if (layouts == null) return [];
    return layouts.where((l) => l.status == 'active').toList();
  }

  /// Return the most recent active layout for [courseId] from the cache.
  ///
  /// The selection logic mirrors [CourseLayoutService.getLatestActiveLayout]
  /// but works only with the already cached layouts. If no active layout is
  /// found, `null` is returned.
  CourseLayout? latestActiveFor(String courseId) {
    final active = activeLayoutsFor(courseId);
    if (active.isEmpty) return null;
    active.sort((a, b) {
      final cmp = b.validFrom.compareTo(a.validFrom);
      if (cmp != 0) return cmp;
      return b.version.compareTo(a.version);
    });
    return active.first;
  }
}
