import 'package:flutter/foundation.dart';

import '../models/models.dart';
import 'notification_handler.dart';

/// Generic fallback handler for unrecognized notification types.
///
/// This handler has the lowest priority and catches any notification
/// that doesn't have a specific handler registered.
///
/// Behavior:
/// - On tap: No navigation (just logs)
/// - Foreground: Notification is shown via local notification
/// - Background: Processed silently
class GenericNotificationHandler implements NotificationHandler {
  @override
  String get handlerId => 'generic_handler';

  @override
  int get priority => -100; // Lowest priority - acts as fallback

  @override
  bool canHandle(NotificationPayload payload) {
    // This handler can handle anything as a fallback
    return true;
  }

  @override
  Future<NotificationHandleResult> handle(
    NotificationPayload payload,
    NotificationContext context,
  ) async {
    if (kDebugMode) {
      debugPrint('📬 GenericHandler: Processing ${payload.type.value}');
      debugPrint('   Title: ${payload.title}');
      debugPrint('   Body: ${payload.body}');
      debugPrint('   FromTap: ${context.isFromTap}');
    }

    if (context.isFromTap) {
      // For tap events on generic notifications, we don't navigate
      // The notification was shown, user tapped, app opens to default screen
      if (kDebugMode) {
        debugPrint('📬 GenericHandler: Tap received, no navigation defined');
      }
    }

    // Generic handler always marks as handled to prevent errors
    // It's the "catch-all" at the end of the chain
    return NotificationHandleResult.handled;
  }
}
