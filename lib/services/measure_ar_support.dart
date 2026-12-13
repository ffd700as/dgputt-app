import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Runtime check for AR world-tracking support, via the `com.dgputt/measure`
/// method channel.
///
/// iOS (ios/Runner/AppDelegate.swift) answers with
/// `ARWorldTrackingConfiguration.isSupported` - arkit_plugin does not
/// expose it. Android (android/.../measure/) answers with ARCore's
/// availability check, true for ARCore-capable devices even when Google
/// Play Services for AR still needs an install or update (the Measure
/// screen handles that prompt on open). Always false elsewhere.
class MeasureArSupport {
  MeasureArSupport._();

  static const MethodChannel _channel = MethodChannel('com.dgputt/measure');

  /// Cached only for a definitive platform answer. A transient failure (the
  /// channel not ready yet, a thrown check) is deliberately not memoized, so
  /// a later call can retry instead of hiding the Measure entry for the whole
  /// app session.
  static bool? _cached;

  static Future<bool> isSupported() async {
    if (!Platform.isIOS && !Platform.isAndroid) return false;
    final cached = _cached;
    if (cached != null) return cached;
    try {
      final supported =
          await _channel.invokeMethod<bool>('isARSupported') ?? false;
      debugPrint('[MeasureArSupport] isARSupported result: $supported');
      return _cached = supported;
    } catch (e) {
      debugPrint('[MeasureArSupport] isARSupported error: $e');
      return false;
    }
  }

  /// Android only: opens the app's system settings page, for re-granting
  /// the camera permission (iOS deep-links via `app-settings:` instead).
  static Future<void> openAppSettings() =>
      _channel.invokeMethod<void>('openAppSettings').catchError((_) {});
}
