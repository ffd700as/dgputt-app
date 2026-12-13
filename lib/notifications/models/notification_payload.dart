import 'notification_type.dart';

/// Strongly-typed representation of a push notification payload.
///
/// This is the canonical internal model used throughout the app.
/// All notification data (from FCM RemoteMessage) is parsed into this format.
///
/// ## Required fields:
/// - [type]: The notification type (enum)
///
/// ## Optional fields:
/// - [entityId]: ID of the related entity (league, round, user, etc.)
/// - [route]: Deep link route path for navigation
/// - [title]: Notification title (may come from FCM notification or data)
/// - [body]: Notification body text
/// - [metadata]: Additional key-value data for handler-specific logic
///
/// ## Example payload from backend:
/// ```json
/// {
///   "type": "league_update",
///   "entityId": "league_abc123",
///   "route": "/league/abc123/events",
///   "title": "New League Event",
///   "body": "A new event has been scheduled",
///   "metadata": {
///     "eventId": "event_xyz",
///     "eventDate": "2026-03-01"
///   }
/// }
/// ```
class NotificationPayload {
  /// The notification type
  final NotificationType type;

  /// Optional entity ID (league, round, user, etc.)
  final String? entityId;

  /// Optional route for deep linking
  final String? route;

  /// Notification title
  final String? title;

  /// Notification body
  final String? body;

  /// Additional metadata for handler-specific logic
  final Map<String, dynamic> metadata;

  /// Raw data from the original message (for debugging)
  final Map<String, dynamic> rawData;

  /// Timestamp when the notification was received
  final DateTime receivedAt;

  /// FCM message ID (for deduplication)
  final String? messageId;

  const NotificationPayload({
    required this.type,
    this.entityId,
    this.route,
    this.title,
    this.body,
    this.metadata = const {},
    this.rawData = const {},
    required this.receivedAt,
    this.messageId,
  });

  /// Creates an empty/invalid payload (used for error cases)
  factory NotificationPayload.empty() => NotificationPayload(
    type: NotificationType.generic,
    receivedAt: DateTime.now(),
  );

  /// Check if this payload has valid navigation data
  bool get hasRoute => route != null && route!.isNotEmpty;

  /// Check if this payload has an entity reference
  bool get hasEntityId => entityId != null && entityId!.isNotEmpty;

  /// Check if this payload has displayable content
  bool get hasContent =>
      (title != null && title!.isNotEmpty) ||
      (body != null && body!.isNotEmpty);

  /// Get a specific metadata value with type safety
  T? getMetadata<T>(String key) {
    final value = metadata[key];
    if (value is T) return value;
    return null;
  }

  /// Create a copy with modified fields
  NotificationPayload copyWith({
    NotificationType? type,
    String? entityId,
    String? route,
    String? title,
    String? body,
    Map<String, dynamic>? metadata,
    Map<String, dynamic>? rawData,
    DateTime? receivedAt,
    String? messageId,
  }) {
    return NotificationPayload(
      type: type ?? this.type,
      entityId: entityId ?? this.entityId,
      route: route ?? this.route,
      title: title ?? this.title,
      body: body ?? this.body,
      metadata: metadata ?? this.metadata,
      rawData: rawData ?? this.rawData,
      receivedAt: receivedAt ?? this.receivedAt,
      messageId: messageId ?? this.messageId,
    );
  }

  @override
  String toString() {
    return 'NotificationPayload('
        'type: ${type.value}, '
        'entityId: $entityId, '
        'route: $route, '
        'title: $title, '
        'messageId: $messageId)';
  }

  /// Convert to Map (for logging/debugging)
  Map<String, dynamic> toMap() {
    return {
      'type': type.value,
      'entityId': entityId,
      'route': route,
      'title': title,
      'body': body,
      'metadata': metadata,
      'receivedAt': receivedAt.toIso8601String(),
      'messageId': messageId,
    };
  }
}
