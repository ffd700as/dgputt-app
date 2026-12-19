import 'dart:async';

import 'package:dgputt/constants/constants.dart';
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

  Future fetchProfileData() async {
    String uid = FirebaseAuth.instance.currentUser!.uid;
    try {
      DatabaseEvent userDbEvent = await dbUsersRef.child(uid).once();
      DatabaseEvent statsDbEvent = await dbStatsRef.child(uid).once();
      // initialize userData
      if (userDbEvent.snapshot.value != null &&
          userDbEvent.snapshot.value is Map) {
        Map<String, dynamic> userData = Map<String, dynamic>.from(
          userDbEvent.snapshot.value as Map,
        );
        displayName = userData['displayName'];
        memberSince = DateTime.parse(userData['created']);
        country = userData['country'];
        notifyListeners();

        // set routine if the field exiats in the database
        if (userData['routine'] != null && userData['routine'] is List) {
          List<dynamic> routineData = userData['routine'] as List;
          routine = routineData
              .map((e) => Routine.fromJson(Map<String, dynamic>.from(e as Map)))
              .toList();
        }

        // initialize statsData
        if (statsDbEvent.snapshot.value != null &&
            statsDbEvent.snapshot.value is Map) {
          Map<String, dynamic> statsData = Map<String, dynamic>.from(
            statsDbEvent.snapshot.value as Map,
          );
          totalPutts = statsData['putts'] ?? 0;
          totalHits = statsData['hits'] ?? 0;
          totalRounds = statsData['rounds'] ?? 0;
          hitPercentage = totalHits / totalPutts * 100;
          jylyRating =
              statsData['advancedGameStats']['jyly']['liveRating'] ?? 0;
        }
      }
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

  dynamic resetData() {
    displayName = '';
    memberSince = DateTime.now();
    totalPutts = 0;
    totalHits = 0;
    totalRounds = 0;
    hitPercentage = 0.0;
    routine = [];
    country = null;
    isLoading = false;
    notifyListeners();
  }
}
