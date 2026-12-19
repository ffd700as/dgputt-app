import 'package:dgputt/components/splash/dgputt_splash.dart';
import 'package:dgputt/models/environment.dart';
import 'package:dgputt/providers/environment_provider.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_native_splash/flutter_native_splash.dart';
import 'package:provider/provider.dart';
import 'package:firebase_messaging/firebase_messaging.dart';

import 'main.dart';

import 'package:dgputt/startup_failure.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:dgputt/firebase/dev/firebase_options.dart';
import 'package:material_ui/material_ui.dart';

import 'package:dgputt/notifications/notifications.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // iOS: the animated splash starts on the very first frame and plays while
  // Firebase and push are set up in _start(). The app is mounted under it
  // once _start() completes.
  if (!kIsWeb && defaultTargetPlatform == TargetPlatform.iOS) {
    runApp(DgputtStartup(load: _start()));
    return;
  }

  // Android and the rest: keep the native splash (yellow with the logo) up
  // while _start() runs, then show the app.
  FlutterNativeSplash.preserve(widgetsBinding: WidgetsBinding.instance);
  Widget app;
  try {
    app = await _start();
  } finally {
    // Never leave the splash screen up; it would look like a hang.
    FlutterNativeSplash.remove();
  }
  runApp(app);
}

Future<Widget> _start() async {
  Environment env = Environment.dev;

  // Nothing works without Firebase, but a throw here would be worse than a
  // useless app: the splash would never go away and nothing would reach
  // Crashlytics (5.9.5 shipped exactly that with the native splash). Show the
  // failure instead.
  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
    if (kDebugMode) {
      print('Firebase.initializeApp is complete.');
    }
  } catch (e, stack) {
    debugPrint('🔴 Firebase.initializeApp failed: $e\n$stack');
    return StartupFailureApp(error: e, onRetry: main);
  }

  // See main_prod.dart: push setup must never keep the app from starting.
  try {
    FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);

    await NotificationService.instance.initialize(
      tokenRepository: FirestoreTokenRepository(),
    );
  } catch (e) {
    debugPrint('🔴 Error initializing notifications: $e');
  }

  return ChangeNotifierProvider(
    create: (context) => EnvironmentProvider(environment: env),
    child: const DGPutt(),
  );
}
