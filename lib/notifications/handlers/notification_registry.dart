import 'package:flutter/foundation.dart';

import '../models/models.dart';
import 'notification_handler.dart';

/// Central registry for all notification handlers.
///
/// Handlers are registered here and retrieved by [NotificationDispatcher].
/// This provides a single place to see all registered handlers and
/// makes it easy to add new ones.
///
/// ## Adding a new handler:
/// ```dart
/// // 1. Create your handler class
/// class MyCustomHandler implements NotificationHandler { ... }
///
/// // 2. Register it
/// NotificationRegistry.instance.register(MyCustomHandler());
/// ```
class NotificationRegistry {
  NotificationRegistry._();

  static final NotificationRegistry instance = NotificationRegistry._();

  final List<NotificationHandler> _handlers = [];

  /// Register a handler.
  ///
  /// Handlers with higher [priority] are checked first.
  void register(NotificationHandler handler) {
    _handlers.add(handler);
    // Sort by priority (descending)
    _handlers.sort((a, b) => b.priority.compareTo(a.priority));

    if (kDebugMode) {
      debugPrint(
        '📬 NotificationRegistry: Registered ${handler.handlerId} (priority: ${handler.priority})',
      );
    }
  }

  /// Register multiple handlers at once.
  void registerAll(List<NotificationHandler> handlers) {
    for (final handler in handlers) {
      register(handler);
    }
  }

  /// Unregister a handler by its ID.
  void unregister(String handlerId) {
    _handlers.removeWhere((h) => h.handlerId == handlerId);
    if (kDebugMode) {
      debugPrint('📬 NotificationRegistry: Unregistered $handlerId');
    }
  }

  /// Clear all registered handlers.
  void clear() {
    _handlers.clear();
    if (kDebugMode) {
      debugPrint('📬 NotificationRegistry: Cleared all handlers');
    }
  }

  /// Get all registered handlers (sorted by priority).
  List<NotificationHandler> get handlers => List.unmodifiable(_handlers);

  /// Find the first handler that can handle the given payload.
  NotificationHandler? findHandler(NotificationPayload payload) {
    for (final handler in _handlers) {
      if (handler.canHandle(payload)) {
        return handler;
      }
    }
    return null;
  }

  /// Find all handlers that can handle the given payload.
  List<NotificationHandler> findAllHandlers(NotificationPayload payload) {
    return _handlers.where((h) => h.canHandle(payload)).toList();
  }

  /// Check if any handler is registered for a notification type.
  bool hasHandler(NotificationType type) {
    return _handlers.any(
      (h) => h.canHandle(
        NotificationPayload(type: type, receivedAt: DateTime.now()),
      ),
    );
  }

  /// Get a list of all registered handler IDs (for debugging).
  List<String> get registeredHandlerIds =>
      _handlers.map((h) => h.handlerId).toList();
}
