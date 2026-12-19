import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:dgputt/components/error_snackbar.dart';
import 'package:dgputt/components/success_snackbar.dart';
import 'package:dgputt/notifications/notifications.dart';
import 'package:dgputt/root.dart';
import 'package:dgputt/services/auth/display_name_service.dart';
import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import 'package:dgputt/utils/navigator_key.dart';

class AuthService {
  final FirebaseAuth _firebaseAuth;
  final FirebaseAnalytics analytics = FirebaseAnalytics.instance;

  AuthService(this._firebaseAuth);

  Stream<User?> get authStateChanges => _firebaseAuth.idTokenChanges();

  Future<void> signIn(String email, password, BuildContext context) async {
    try {
      UserCredential userCredential = await _firebaseAuth
          .signInWithEmailAndPassword(email: email, password: password);
      User? currentUser = userCredential.user; // Get the signed-in user here

      if (currentUser != null) {
        if (context.mounted) {
          showSuccessSnackbar(
            'Welcome back!',
            'Nice to see you again ${currentUser.displayName} 👋',
            context,
          );
          Navigator.pushAndRemoveUntil(
            context,
            MaterialPageRoute(builder: (_) => const Root()),
            (route) => false,
          );
        }
        await analytics.logLogin(loginMethod: 'signInWithEmailAndPassword');
      } else {
        if (context.mounted) {
          showErrorSnackbar(
            'An error occurred',
            'User could not be authenticated.',
            context,
          );
        }
      }
    } catch (e) {
      if (context.mounted) {
        showErrorSnackbar('An error occurred', e.toString(), context);
      }
    }
  }

  Future<void> signUp(
    String email,
    String password,
    String displayName,
    BuildContext context,
  ) async {
    try {
      UserCredential userCredential = await _firebaseAuth
          .createUserWithEmailAndPassword(email: email, password: password);
      User? newUser = userCredential.user;

      if (newUser == null) {
        if (context.mounted) {
          showErrorSnackbar('Sign up failed', 'Could not create user', context);
        }

        return;
      }

      if (await isDisplayNameTaken(displayName)) {
        await newUser.delete();

        if (context.mounted) {
          showErrorSnackbar(
            'Display name already exists',
            'Please provide another display name',
            context,
          );
        }
        if (kDebugMode) {
          print('displayName taken: $displayName');
        }
        return;
      }

      await updateDisplayName(newUser, displayName);
      try {
        await saveUserToDatabase(newUser, displayName, email);
      } on FirebaseException catch (e) {
        // Someone claimed the name between the check above and this write.
        if (e.code != 'permission-denied') rethrow;
        await newUser.delete();
        if (context.mounted) {
          showErrorSnackbar(
            'Display name already exists',
            'Please provide another display name',
            context,
          );
        }
        return;
      }

      if (context.mounted) {
        showSuccessSnackbar(
          'Welcome',
          'We look forward to assisting you in becoming a better putter!',
          context,
        );
        Navigator.pushAndRemoveUntil(
          context,
          MaterialPageRoute(builder: (_) => const Root()),
          (route) => false,
        );
      }
      await analytics.logSignUp(signUpMethod: 'createUserWithEmailAndPassword');
    } catch (e) {
      if (context.mounted) {
        showErrorSnackbar('An error occurred', e.toString(), context);
      }
      if (kDebugMode) {
        print(e.toString());
      }
      if (kDebugMode) {
        print('slutten av signUp: $displayName');
      }
    }
  }

  /// Looks the name up in `/_displayNames` instead of downloading every
  /// user. A name the current user already owns does not count as taken.
  Future<bool> isDisplayNameTaken(String displayName) async {
    final String? uid = _firebaseAuth.currentUser?.uid;
    return !(await DisplayNameService().isAvailable(displayName, uid: uid));
  }

  Future<void> updateDisplayName(User user, String displayName) async {
    await user.updateDisplayName(displayName);
  }

  /// Writes the profile, the private e-mail and the display name claim in one
  /// update, so a new user never exists with only some of them.
  ///
  /// E-mail goes to `/_usersPrivate`, which only the user and admins can read.
  Future<void> saveUserToDatabase(
    User user,
    String displayName,
    String email,
  ) async {
    final Map<String, Object?> update = <String, Object?>{
      '_users/${user.uid}': {
        'uid': user.uid,
        'displayName': displayName,
        'isAdmin': false,
        'isTester': false,
        'created': DateTime.now().toIso8601String(),
      },
      '_usersPrivate/${user.uid}/email': email,
      ...await DisplayNameService().claimPatch(
        uid: user.uid,
        newName: displayName,
      ),
    };
    await FirebaseDatabase.instance.ref().update(update);
  }

  Future<void> updateCountry(String country, BuildContext context) async {
    User? currentUser = FirebaseAuth.instance.currentUser;
    if (currentUser == null) return;
    try {
      await FirebaseDatabase.instance.ref('_users/${currentUser.uid}').update({
        'country': country,
      });
      if (kDebugMode) {
        print('Nationality updated for uid: ${currentUser.uid}');
      }
      // Optional: log event or show success message here
    } catch (e) {
      if (kDebugMode) print('Failed to update country: $e');
      // Optional: show error snackbar here
    }
  }

  Future<void> changeDisplayName(
    String displayName,
    BuildContext context,
  ) async {
    User? currentUser = FirebaseAuth.instance.currentUser;
    if (currentUser == null) {
      showErrorSnackbar(
        'Oops...',
        'It looks like an error has occurred. Please try again.',
        context,
      );
      return;
    }

    if (await isDisplayNameTaken(displayName)) {
      if (context.mounted) {
        showErrorSnackbar(
          'Display name already exists',
          'Please provide another display name',
          context,
        );
      }
      return;
    }

    try {
      final DataSnapshot oldNameSnap = await FirebaseDatabase.instance
          .ref('_users/${currentUser.uid}/displayName')
          .get();
      // Profile name and claim change together, and the old name is released.
      await FirebaseDatabase.instance.ref().update(<String, Object?>{
        '_users/${currentUser.uid}/displayName': displayName,
        ...await DisplayNameService().claimPatch(
          uid: currentUser.uid,
          newName: displayName,
          oldName: oldNameSnap.value as String?,
        ),
      });
      await currentUser.updateDisplayName(displayName);
      if (context.mounted) {
        await showSuccessSnackbar(
          'Display Name changed',
          'Hello $displayName 👋',
          context,
        );
      }
      await analytics.logEvent(name: 'changeDisplayName');
    } catch (e) {
      // Someone claimed the name between the check above and this write.
      if (e is FirebaseException && e.code == 'permission-denied') {
        if (context.mounted) {
          showErrorSnackbar(
            'Display name already exists',
            'Please provide another display name',
            context,
          );
        }
        return;
      }
      if (kDebugMode) {
        print('$e');
      }
      if (context.mounted) {
        showErrorSnackbar('An error occurred', e, context);
      }
    }
  }

  Future<void> deleteUser(BuildContext context) async {
    User? currentUser = FirebaseAuth.instance.currentUser;
    try {
      await FirebaseFirestore.instance
          .collection('DeleteRequests')
          .doc(currentUser!.uid)
          .set({
            'email': currentUser.email,
            'displayName': currentUser.displayName,
            'uid': currentUser.uid,
            'date': DateTime.now(),
            'handled': false,
          });
      if (context.mounted) {
        showSuccessSnackbar(
          'Confirmation',
          'Your delete request is registered and will usually be handled within a couple of days.\nWe are sorry to see you go',
          context,
        );
      }
    } catch (e) {
      if (context.mounted) {
        showErrorSnackbar('An error occured', e.toString(), context);
      }
    }
  }

  Future<void> signOut() async {
    try {
      // Delete this device's push registration while still signed in (the
      // rules need the user), so the signed-out device gets no more pushes.
      // Best effort: logout must never wait on or fail because of push.
      try {
        await NotificationService.instance.unregister().timeout(
          const Duration(seconds: 5),
        );
      } catch (e) {
        if (kDebugMode) {
          debugPrint('🔴 signOut: push unregister failed or timed out: $e');
        }
      }
      await _firebaseAuth.signOut();
      navigatorKey.currentState?.pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const Root()),
        (route) => false,
      );
      await analytics.logEvent(name: 'signOut');
    } on FirebaseAuthException catch (e) {
      if (kDebugMode) {
        print(e.message);
      }
    }
  }
}
