import 'dart:io';

import 'package:dgputt/config/secrets.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

const MethodChannel _channel = MethodChannel('com.dgputt/maps');

bool _provided = false;

/// Hands the Maps SDK key to the iOS side before the first map view is built.
///
/// `GMSServices.provideAPIKey` has to run in the host app, and the key lives
/// in the gitignored [Secrets] file rather than in AppDelegate.swift - so Dart
/// pushes it across instead. Call this and await it before showing a
/// [GoogleMap]; repeat calls are cheap no-ops.
///
/// Android is a no-op: its Maps SDK reads the key from the manifest, which
/// `android/app/build.gradle` fills in from `android/local.properties`.
Future<bool> ensureGoogleMapsApiKey() async {
  if (kIsWeb || !Platform.isIOS) return true;
  if (_provided) return true;
  if (Secrets.googleMapsApiKey.isEmpty) {
    debugPrint('🗺️ MAPS KEY: empty in Secrets.googleMapsApiKey');
    return false;
  }
  try {
    await _channel.invokeMethod<void>('provideApiKey', {
      'apiKey': Secrets.googleMapsApiKey,
    });
    _provided = true;
    debugPrint(
      '🗺️ MAPS KEY: handed to GMSServices '
      '(${Secrets.googleMapsApiKey.substring(0, 8)}…)',
    );
    return true;
  } on PlatformException catch (e) {
    debugPrint('🗺️ MAPS KEY: native rejected it - ${e.code} ${e.message}');
    return false;
  } on MissingPluginException {
    debugPrint(
      '🗺️ MAPS KEY: com.dgputt/maps channel not registered. '
      'The running binary predates the AppDelegate change - '
      'stop the app and do a full rebuild, not a hot restart.',
    );
    return false;
  }
}
