import 'package:dgputt/models/round/course.dart';
import 'package:dgputt/models/round/course_layout.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';

class CourseService {
  final _firestore = FirebaseFirestore.instance.collection('courses');

  // Fetch all courses from Firestore
  Future<List<Course>> getAllCourses() async {
    final snapshot = await _firestore.get();
    return snapshot.docs
        .map((d) => Course.fromJson({...d.data(), 'id': d.id}))
        .toList();
  }

  // Fetch a single course by ID
  Future<Course?> getCourseById(String courseId) async {
    final doc = await _firestore.doc(courseId).get();
    if (!doc.exists) return null;
    return Course.fromJson({...doc.data()!, 'id': doc.id});
  }

  final FirebaseFunctions _functions = FirebaseFunctions.instance;

  Future<Map<String, String>> createCourse(
    Course course,
    Map<int, HoleSpec> holes,
  ) async {
    final callable = _functions.httpsCallable('createCourseWithMainLayout');
    try {
      final resp = await callable.call({
        'name': course.name,
        'country': course.country,
        'city': course.city,
        'holes': holes.entries
            .map((e) => {'no': e.key, 'par': e.value.par})
            .toList(),
        'createdBy': course.creator,
      });

      final data = Map<String, dynamic>.from(resp.data as Map);
      return {
        'courseId': data['courseId'] as String,
        'layoutId': data['layoutId'] as String,
      };
    } on FirebaseFunctionsException {
      rethrow;
    } catch (e) {
      throw Exception('createCourse failed: $e');
    }
  }

  // Update an existing course
  Future<void> updateCourse(Course course) async {
    await _firestore
        .doc(course.id)
        .set(course.toJson(), SetOptions(merge: true));
  }

  // Delete a course
  Future<void> deleteCourse(String courseId) async {
    await _firestore.doc(courseId).delete();
  }

  // Fetch courses created by a specific user
  Future<List<Course>> getCoursesByCreator(String creatorId) async {
    final snapshot = await _firestore
        .where('createdBy', isEqualTo: creatorId)
        .get();
    return snapshot.docs
        .map((d) => Course.fromJson({...d.data(), 'id': d.id}))
        .toList();
  }

  // User reference helper
  DatabaseReference get _userRef => FirebaseDatabase.instance
      .ref('_users')
      .child(FirebaseAuth.instance.currentUser!.uid);

  Future<List<String>> fetchAndReturnFavouriteCourseIds(
    List<String> favouriteCourseIds,
  ) async {
    final snapshot = await _userRef.get();
    if (snapshot.value != null) {
      final userData = snapshot.value as Map<dynamic, dynamic>;
      if (userData.containsKey('favouriteCourses')) {
        final favMap = userData['favouriteCourses'] as Map<dynamic, dynamic>;
        for (var key in favMap.keys) {
          favouriteCourseIds.add(key.toString());
        }
      }
    }
    return favouriteCourseIds;
  }

  Future<void> starCourse(String courseId) async {
    await _userRef.child('favouriteCourses').update({courseId: courseId});
  }

  Future<void> unstarCourse(String courseId) async {
    await _userRef.child('favouriteCourses').child(courseId).remove();
  }

  Future<void> addRoundStats(String courseId, int putts, int hits) async {
    final docRef = _firestore.doc(courseId);
    await FirebaseFirestore.instance.runTransaction((tx) async {
      final snap = await tx.get(docRef);
      final data = snap.data() ?? {};
      final stats = (data['stats'] as Map<String, dynamic>? ?? {});
      final rounds = (stats['rounds'] ?? 0) + 1;
      final newPutts = (stats['putts'] ?? 0) + putts;
      final newHits = (stats['hits'] ?? 0) + hits;
      tx.update(docRef, {
        'stats.rounds': rounds,
        'stats.putts': newPutts,
        'stats.hits': newHits,
      });
    });
  }

  Future<void> setDefaultLayout(String courseId, String layoutId) async {
    await _firestore.doc(courseId).update({'defaultLayoutId': layoutId});
  }
}
