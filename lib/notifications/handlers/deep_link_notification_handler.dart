import 'package:flutter/foundation.dart';
import 'package:dgputt/utils/navigator_key.dart';

import '../models/models.dart';
import 'notification_handler.dart';

/// Handler for notifications with explicit route paths.
///
/// This handler navigates to any route specified in the payload's
/// [route] field.
///
/// ## Expected payload:
/// ```json
/// {
///   "type": "deep_link",
///   "route": "/league/abc123",
///   "title": "Check out this league",
///   "body": "You've been invited!"
/// }
/// ```
///
/// ## Supported route formats:
/// - Simple paths: `/profile`, `/settings`
/// - With parameters: `/league/abc123`, `/round/xyz789`
/// - Query strings: `/search?q=tournament`
class DeepLinkNotificationHandler implements NotificationHandler {
  @override
  String get handlerId => 'deep_link_handler';

  @override
  int get priority => 10; // Higher than generic, lower than specific handlers

  @override
  bool canHandle(NotificationPayload payload) {
    // Handle explicit deep_link type OR any payload with a route
    return payload.type == NotificationType.deepLink || payload.hasRoute;
  }

  @override
  Future<NotificationHandleResult> handle(
    NotificationPayload payload,
    NotificationContext context,
  ) async {
    if (!context.isFromTap) {
      // Not a tap event - just acknowledge receipt
      if (kDebugMode) {
        debugPrint('📬 DeepLinkHandler: Received (not from tap), no action');
      }
      return NotificationHandleResult.handled;
    }

    final route = payload.route;

    if (route == null || route.isEmpty) {
      if (kDebugMode) {
        debugPrint('⚠️ DeepLinkHandler: No route provided, cannot navigate');
      }
      return NotificationHandleResult.unhandled;
    }

    if (kDebugMode) {
      debugPrint('📬 DeepLinkHandler: Navigating to $route');
    }

    try {
      // Navigate to the specified route
      await _navigateToRoute(route, payload);
      return NotificationHandleResult.handled;
    } catch (e) {
      if (kDebugMode) {
        debugPrint('🔴 DeepLinkHandler: Navigation failed: $e');
      }
      return NotificationHandleResult.error;
    }
  }

  Future<void> _navigateToRoute(
    String route,
    NotificationPayload payload,
  ) async {
    // Parse route and extract any parameters
    final uri = Uri.tryParse(route);

    if (uri == null) {
      if (kDebugMode) {
        debugPrint('⚠️ DeepLinkHandler: Invalid route URI: $route');
      }
      return;
    }

    // Build arguments from payload metadata + query params
    final arguments = <String, dynamic>{
      ...payload.metadata,
      if (payload.entityId != null) 'entityId': payload.entityId,
      ...uri.queryParameters,
    };

    // Navigate using navigatorKey (context-free)
    if (arguments.isNotEmpty) {
      navigatorKey.currentState?.pushNamed(uri.path, arguments: arguments);
    } else {
      navigatorKey.currentState?.pushNamed(uri.path);
    }
  }
}
