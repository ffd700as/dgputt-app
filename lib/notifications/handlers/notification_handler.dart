import '../models/models.dart';

/// Result of handling a notification.
enum NotificationHandleResult {
  /// Handler successfully processed the notification
  handled,

  /// Handler recognized but chose to ignore (e.g., duplicate)
  ignored,

  /// Handler could not process (will try next handler)
  unhandled,

  /// Handler encountered an error
  error,
}

/// Context passed to handlers for accessing app state and navigation.
///
/// Extend this class to add more context as needed.
class NotificationContext {
  /// Current user ID (if authenticated)
  final String? userId;

  /// Whether the app is in foreground
  final bool isAppInForeground;

  /// Whether this is from a cold start (initialMessage)
  final bool isColdStart;

  /// Whether this is from a tap (vs received while app running)
  final bool isFromTap;

  const NotificationContext({
    this.userId,
    this.isAppInForeground = true,
    this.isColdStart = false,
    this.isFromTap = false,
  });

  NotificationContext copyWith({
    String? userId,
    bool? isAppInForeground,
    bool? isColdStart,
    bool? isFromTap,
  }) {
    return NotificationContext(
      userId: userId ?? this.userId,
      isAppInForeground: isAppInForeground ?? this.isAppInForeground,
      isColdStart: isColdStart ?? this.isColdStart,
      isFromTap: isFromTap ?? this.isFromTap,
    );
  }
}

/// Abstract interface for notification handlers.
///
/// Each notification type should have its own handler implementing this.
/// Handlers are registered in [NotificationRegistry] and dispatched by
/// [NotificationDispatcher].
///
/// ## Example Implementation:
/// ```dart
/// class LeagueUpdateHandler implements NotificationHandler {
///   @override
///   bool canHandle(NotificationPayload payload) =>
///       payload.type == NotificationType.leagueUpdate;
///
///   @override
///   Future<NotificationHandleResult> handle(
///     NotificationPayload payload,
///     NotificationContext context,
///   ) async {
///     if (context.isFromTap) {
///       // Navigate to league
///       navigatorKey.currentState?.push(
///         MaterialPageRoute(builder: (_) => LeagueView(leagueId: payload.entityId)),
///       );
///     }
///     return NotificationHandleResult.handled;
///   }
/// }
/// ```
abstract class NotificationHandler {
  /// Unique identifier for this handler (for logging/debugging)
  String get handlerId;

  /// Check if this handler can process the given payload.
  ///
  /// Called by [NotificationDispatcher] to find the right handler.
  bool canHandle(NotificationPayload payload);

  /// Process the notification.
  ///
  /// [payload] - The parsed notification data
  /// [context] - Additional context about app state
  ///
  /// Returns [NotificationHandleResult] indicating the outcome.
  Future<NotificationHandleResult> handle(
    NotificationPayload payload,
    NotificationContext context,
  );

  /// Optional: Priority for handler selection (higher = checked first)
  /// Default is 0. Use higher values for more specific handlers.
  int get priority => 0;
}
