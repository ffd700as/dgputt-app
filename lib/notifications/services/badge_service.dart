import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart';

/// Service to manage app badge count on iOS
class BadgeService {
  static const MethodChannel _channel = MethodChannel('com.dgputt/badge');

  /// Clear the app badge count (iOS only)
  static Future<void> clearBadge() async {
    if (!Platform.isIOS) return;

    try {
      await _channel.invokeMethod('clearBadge');
      if (kDebugMode) {
        debugPrint('📬 BadgeService: Badge cleared');
      }
    } catch (e) {
      if (kDebugMode) {
        debugPrint('📬 BadgeService: Failed to clear badge: $e');
      }
    }
  }
}
