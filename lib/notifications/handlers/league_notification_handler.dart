import 'package:flutter/foundation.dart';

import '../models/models.dart';
import '../screens/deep_link_loader_screen.dart';
import 'notification_handler.dart';

/// Handler for league-related notifications.
///
/// Handles:
/// - League updates
/// - Event notifications
/// - Invitations
///
/// ## Example payloads:
/// ```json
/// {
///   "type": "league_update",
///   "entityId": "league_abc123",
///   "title": "New League Event",
///   "body": "Check out the upcoming tournament",
///   "metadata": {
///     "eventId": "event_xyz",
///     "action": "event_created"
///   }
/// }
/// ```
class LeagueNotificationHandler implements NotificationHandler {
  @override
  String get handlerId => 'league_handler';

  @override
  int get priority => 50; // High priority for specific type

  @override
  bool canHandle(NotificationPayload payload) {
    return payload.type == NotificationType.leagueUpdate;
  }

  @override
  Future<NotificationHandleResult> handle(
    NotificationPayload payload,
    NotificationContext context,
  ) async {
    if (kDebugMode) {
      debugPrint('📬 LeagueHandler: Processing league notification');
      debugPrint('   EntityId: ${payload.entityId}');
      debugPrint('   Action: ${payload.getMetadata<String>('action')}');
    }

    if (!context.isFromTap) {
      // Not a tap - notification will be displayed, no navigation
      return NotificationHandleResult.handled;
    }

    final leagueId = payload.entityId;
    final eventId = payload.getMetadata<String>('eventId');
    final action = payload.getMetadata<String>('action');
    final messageId = payload.getMetadata<String>('messageId');

    if (leagueId == null || leagueId.isEmpty) {
      if (kDebugMode) {
        debugPrint('⚠️ LeagueHandler: No leagueId provided');
      }
      return NotificationHandleResult.unhandled;
    }

    try {
      // Navigate using the DeepLinkLoaderScreen which handles
      // loading data and setting up providers
      await DeepLinkLoaderScreen.navigateToLeagueEvent(
        leagueId: leagueId,
        eventId: eventId,
        showMessages: action == 'admin_message',
        highlightMessageId: messageId,
      );

      return NotificationHandleResult.handled;
    } catch (e) {
      if (kDebugMode) {
        debugPrint('🔴 LeagueHandler: Navigation failed: $e');
      }
      return NotificationHandleResult.error;
    }
  }
}
