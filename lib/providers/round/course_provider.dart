import 'package:dgputt/models/round/course.dart';
import 'package:dgputt/models/round/course_layout.dart';
import 'package:dgputt/services/round/course_service.dart';
import 'package:dgputt/models/leagues_enums.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:material_ui/material_ui.dart';

class CourseProvider with ChangeNotifier {
  final CourseService _courseService = CourseService();

  List<Course> _courses = [];
  List<Course> get courses => _courses;

  bool _isLoading = false;
  bool get isLoading => _isLoading;

  String? _errorMessage;
  String? get errorMessage => _errorMessage;

  // Optionally keep track of "my courses"
  List<Course> _myCourses = [];
  List<Course> get myCourses => _myCourses;

  List<String> favouriteCourseIds = [];

  String _searchTerm = '';
  String get searchTerm => _searchTerm;

  SortOption _sortOption = SortOption.titleA;
  SortOption get sortOption => _sortOption;

  String? _selectedLocation;
  String? get selectedLocation => _selectedLocation;

  List<Course> get filteredCourses {
    List<Course> filtered = _courses.where((c) {
      return c.name.toLowerCase().contains(_searchTerm);
    }).toList();

    if (_selectedLocation != null && _selectedLocation!.isNotEmpty) {
      filtered = filtered.where((c) => c.country == _selectedLocation).toList();
    }

    filtered.sort((a, b) {
      switch (_sortOption) {
        case SortOption.titleA:
          return a.name.toLowerCase().compareTo(b.name.toLowerCase());
        case SortOption.titleZ:
          return b.name.toLowerCase().compareTo(a.name.toLowerCase());
        case SortOption.location:
          final aLoc = a.country ?? '';
          final bLoc = b.country ?? '';
          if (aLoc.isEmpty && bLoc.isEmpty) return 0;
          if (aLoc.isEmpty) return 1;
          if (bLoc.isEmpty) return -1;
          return aLoc.toLowerCase().compareTo(bLoc.toLowerCase());
        default:
          return 0;
      }
    });

    return filtered;
  }

  Future<void> fetchAllCourses() async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final result = await _courseService.getAllCourses();
      _courses = result;
    } catch (e) {
      _errorMessage = e.toString();
    }

    _isLoading = false;
    notifyListeners();
  }

  CourseProvider() {
    FirebaseAuth.instance.authStateChanges().listen((User? user) {
      if (user == null) {
        resetData();
      } else {
        initCourses();
      }
    });
  }

  Future<void> initCourses() async {
    resetData();
    if (FirebaseAuth.instance.currentUser == null) return;

    _isLoading = true;
    notifyListeners();

    try {
      _courses = await _courseService.getAllCourses();
      await _courseService.fetchAndReturnFavouriteCourseIds(favouriteCourseIds);

      favouriteCourseIds.retainWhere((id) => _courses.any((c) => c.id == id));
    } catch (e) {
      _errorMessage = e.toString();
    }

    _isLoading = false;
    notifyListeners();
  }

  Future<void> fetchMyCourses(String uid) async {
    // If you want a separate call
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final result = await _courseService.getCoursesByCreator(uid);
      _myCourses = result;
    } catch (e) {
      _errorMessage = e.toString();
    }

    _isLoading = false;
    notifyListeners();
  }

  Future<Course?> getCourseById(String courseId) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final result = await _courseService.getCourseById(courseId);
      // If we got a course and it’s not yet in our list, add it
      if (result != null && !_courses.any((c) => c.id == result.id)) {
        _courses.add(result);
      }
      return result;
    } catch (e) {
      _errorMessage = e.toString();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
    return null;
  }

  Future<void> createCourse(Course course, Map<int, HoleSpec> holes) async {
    _isLoading = true;
    notifyListeners();

    try {
      final ids = await _courseService.createCourse(course, holes);
      course.id = ids['courseId']!;
      course.defaultLayoutId = ids['layoutId'];
      _courses.add(course);
    } on FirebaseFunctionsException {
      // ensure loading state cleared before bubbling up
      rethrow;
    } catch (e) {
      _errorMessage = e.toString();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> fetchCourseByIdAndCache(String id) async {
    final c = await _courseService.getCourseById(id);
    if (c != null && !_courses.any((k) => k.id == id)) {
      _courses.add(c);
      notifyListeners();
    }
  }

  Future<void> updateCourse(Course course) async {
    _isLoading = true;
    notifyListeners();

    try {
      await _courseService.updateCourse(course);
      // update local list
      final index = _courses.indexWhere((c) => c.id == course.id);
      if (index != -1) {
        _courses[index] = course;
      }
    } catch (e) {
      _errorMessage = e.toString();
    }

    _isLoading = false;
    notifyListeners();
  }

  Future<void> deleteCourse(String courseId) async {
    _isLoading = true;
    notifyListeners();

    try {
      await _courseService.deleteCourse(courseId);
      // remove locally
      _courses.removeWhere((c) => c.id == courseId);
    } catch (e) {
      _errorMessage = e.toString();
    }

    _isLoading = false;
    notifyListeners();
  }

  Future<void> addRoundStats(String courseId, int putts, int hits) async {
    await _courseService.addRoundStats(courseId, putts, hits);
    final idx = _courses.indexWhere((c) => c.id == courseId);
    if (idx != -1) {
      final stat = _courses[idx].stats ?? const CourseStats();
      _courses[idx].stats = CourseStats(
        rounds: stat.rounds + 1,
        putts: stat.putts + putts,
        hits: stat.hits + hits,
      );
      notifyListeners();
    }
  }

  Future<void> setDefaultLayout(String courseId, String layoutId) async {
    await _courseService.setDefaultLayout(courseId, layoutId);
    final idx = _courses.indexWhere((c) => c.id == courseId);
    if (idx != -1) {
      _courses[idx].defaultLayoutId = layoutId;
      notifyListeners();
    }
  }

  Future<void> addFavouriteCourse(String courseId) async {
    if (!favouriteCourseIds.contains(courseId)) {
      favouriteCourseIds.add(courseId);
      await _courseService.starCourse(courseId);
      notifyListeners();
    }
  }

  Future<void> removeFavouriteCourse(String courseId) async {
    if (favouriteCourseIds.contains(courseId)) {
      favouriteCourseIds.remove(courseId);
      await _courseService.unstarCourse(courseId);
      notifyListeners();
    }
  }

  void setSortOption(SortOption option) {
    _sortOption = option;
    notifyListeners();
  }

  void setSelectedLocation(String? location) {
    _selectedLocation = location;
    notifyListeners();
  }

  void setSearchTerm(String value) {
    _searchTerm = value;
    notifyListeners();
  }

  void resetData() {
    _courses.clear();
    favouriteCourseIds.clear();
    _myCourses.clear();
    _searchTerm = '';
  }
}
