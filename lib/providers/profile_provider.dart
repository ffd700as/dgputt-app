import 'dart:async';

import 'package:dgputt/constants/constants.dart';
import 'package:dgputt/models/profile_data.dart';
import 'package:dgputt/models/routine.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

class ProfileProvider extends ChangeNotifier {
  String displayName = '';
  DateTime memberSince = DateTime.now();
  int jylyRating = 0;
  int totalPutts = 0;
  int totalHits = 0;
  int totalRounds = 0;
  double hitPercentage = 0.0;
  Color firstGradientColor = kLightBlueC;
  String? country;
  FavouritePutter? favouritePutter;

  bool isLoading = true;
  bool editMode = false;
  bool isSaving = false;

  DatabaseReference dbUsersRef = FirebaseDatabase.instance.ref('_users');
  DatabaseReference dbStatsRef = FirebaseDatabase.instance.ref(
    '_totalStats/user',
  );

  List<Routine> routine = [];

  ProfileProvider() {
    FirebaseAuth.instance.authStateChanges().listen((User? user) {
      if (user == null) {
        resetData();
      } else {
        initProfile();
      }
    });
  }

  Future<void> initProfile() async {
    resetData();
    if (FirebaseAuth.instance.currentUser == null) {
      return;
    }

    isLoading = true;
    notifyListeners();

    try {
      await fetchProfileData();
    } catch (error) {
      if (kDebugMode) {
        print('An error occured while fetching data: $error');
      }
    }

    isLoading = false;
    notifyListeners();
  }

  Future<void> fetchProfileData() async {
    final User user = FirebaseAuth.instance.currentUser!;
    try {
      final List<DatabaseEvent> events = await Future.wait(
        <Future<DatabaseEvent>>[
          dbUsersRef.child(user.uid).once(),
          dbStatsRef.child(user.uid).once(),
        ],
      );
      // Someone else may have signed in while this was loading.
      if (FirebaseAuth.instance.currentUser?.uid != user.uid) return;
      final ProfileData data = ProfileData.fromJson(
        events[0].snapshot.value,
        events[1].snapshot.value,
        loginName: FirebaseAuth.instance.currentUser?.displayName,
        loginCreated: user.metadata.creationTime,
      );
      displayName = data.displayName;
      memberSince = data.memberSince ?? DateTime.now();
      country = data.country;
      favouritePutter = data.favouritePutter;
      // Never replace a routine that is being edited.
      if (!editMode) routine = data.routine;
      totalPutts = data.totalPutts;
      totalHits = data.totalHits;
      totalRounds = data.totalRounds;
      hitPercentage = data.hitPercentage;
      jylyRating = data.jylyRating;
      notifyListeners();
    } catch (e) {
      if (kDebugMode) {
        print('An error occured while fetching data: $e');
      }
    }
  }

  // Call this method when entering edit mode
  void enterEditMode() {
    editMode = true;
    notifyListeners();
  }

  // Call this method when exiting edit mode and saving changes
  Future<void> exitEditModeAndSave() async {
    editMode = false;
    isSaving = true;
    notifyListeners();
    await saveRoutine(FirebaseAuth.instance.currentUser!.uid, routine);
    isSaving = false;
    notifyListeners();
  }

  // Update methods to modify routineEditBuffer instead of routine
  void addRoutineStep(Routine routine) {
    if (editMode) {
      this.routine.add(routine);
      notifyListeners();
    }
  }

  void deleteRoutineStep(int index) {
    if (editMode) {
      routine.removeAt(index);
      notifyListeners();
    }
  }

  void updateRoutineStep(int index, Routine updatedRoutine) {
    if (editMode) {
      routine[index] = updatedRoutine;
      notifyListeners();
    }
  }

  void reorderRoutineStep(int oldIndex, int newIndex) {
    if (editMode) {
      final Routine item = routine.removeAt(oldIndex);
      routine.insert(newIndex, item);
      notifyListeners();
    }
  }

  Future saveRoutine(dynamic uid, List<Routine> routine) async {
    try {
      await dbUsersRef.child(uid).update({
        'routine': routine.map((e) => e.toJson()).toList(),
      });
    } catch (e) {
      if (kDebugMode) {
        print('An error occured while saving the routine: $e');
      }
    }
  }

  /// Null shows no putter on the profile. Throws when it could not be saved,
  /// and a [TimeoutException] when it is changed here but still waits for a
  /// connection.
  Future<void> saveFavouritePutter(FavouritePutter? putter) async {
    void change() {
      favouritePutter = putter;
      notifyListeners();
    }

    try {
      await dbUsersRef
          .child(FirebaseAuth.instance.currentUser!.uid)
          .child('favouritePutter')
          .set(putter?.toJson())
          .timeout(const Duration(seconds: 10));
      change();
    } on TimeoutException {
      change();
      rethrow;
    }
  }

  dynamic resetData() {
    displayName = '';
    memberSince = DateTime.now();
    totalPutts = 0;
    totalHits = 0;
    totalRounds = 0;
    hitPercentage = 0.0;
    jylyRating = 0;
    routine = [];
    country = null;
    favouritePutter = null;
    isLoading = false;
    notifyListeners();
  }
}
