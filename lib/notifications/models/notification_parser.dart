import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';

import 'notification_payload.dart';
import 'notification_type.dart';

/// Parses FCM [RemoteMessage] into [NotificationPayload].
///
/// Handles both:
/// - Notification messages (title/body in notification field)
/// - Data-only messages (all content in data field)
///
/// Robust parsing with fallbacks and validation.
class NotificationParser {
  const NotificationParser();

  /// Parse a [RemoteMessage] into a [NotificationPayload].
  ///
  /// Returns [NotificationPayload.empty()] if parsing fails completely.
  NotificationPayload parse(RemoteMessage message) {
    try {
      final data = message.data;
      final notification = message.notification;

      // Parse type (required field)
      final typeString = data['type'] as String?;
      final type = NotificationType.fromString(typeString);

      // Parse entity ID
      final entityId =
          _parseString(data, 'entityId') ??
          _parseString(data, 'entity_id'); // Support both formats

      // Parse route
      final route = _parseString(data, 'route') ?? _parseString(data, 'path');

      // Title: prefer data, fallback to notification
      final title = _parseString(data, 'title') ?? notification?.title;

      // Body: prefer data, fallback to notification
      final body = _parseString(data, 'body') ?? notification?.body;

      // Parse metadata (everything else in data that's not a standard field)
      final metadata = _parseMetadata(data);

      return NotificationPayload(
        type: type,
        entityId: entityId,
        route: route,
        title: title,
        body: body,
        metadata: metadata,
        rawData: Map<String, dynamic>.from(data),
        receivedAt: DateTime.now(),
        messageId: message.messageId,
      );
    } catch (e, stackTrace) {
      _logError('Failed to parse notification', e, stackTrace);
      return NotificationPayload.empty();
    }
  }

  /// Parse from a raw Map (e.g., from local notification payload)
  NotificationPayload parseFromMap(Map<String, dynamic> data) {
    try {
      final typeString = data['type'] as String?;
      final type = NotificationType.fromString(typeString);

      return NotificationPayload(
        type: type,
        entityId:
            _parseString(data, 'entityId') ?? _parseString(data, 'entity_id'),
        route: _parseString(data, 'route') ?? _parseString(data, 'path'),
        title: _parseString(data, 'title'),
        body: _parseString(data, 'body'),
        metadata: _parseMetadata(data),
        rawData: data,
        receivedAt: DateTime.now(),
        messageId: _parseString(data, 'messageId'),
      );
    } catch (e, stackTrace) {
      _logError('Failed to parse notification from map', e, stackTrace);
      return NotificationPayload.empty();
    }
  }

  /// Safely parse a string value from data map
  String? _parseString(Map<String, dynamic> data, String key) {
    final value = data[key];
    if (value == null) return null;
    if (value is String && value.isNotEmpty) return value;
    return value.toString();
  }

  /// Extract metadata (non-standard fields) from data
  Map<String, dynamic> _parseMetadata(Map<String, dynamic> data) {
    const standardKeys = {
      'type',
      'entityId',
      'entity_id',
      'route',
      'path',
      'title',
      'body',
      'messageId',
    };

    final metadata = <String, dynamic>{};
    for (final entry in data.entries) {
      if (!standardKeys.contains(entry.key)) {
        metadata[entry.key] = entry.value;
      }
    }
    return metadata;
  }

  void _logError(String message, Object error, StackTrace stackTrace) {
    if (kDebugMode) {
      debugPrint('🔴 NotificationParser: $message');
      debugPrint('Error: $error');
      debugPrint('StackTrace: $stackTrace');
    }
  }
}
