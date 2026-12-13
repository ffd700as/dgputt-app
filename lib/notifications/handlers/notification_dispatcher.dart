import 'package:flutter/foundation.dart';

import '../models/models.dart';
import 'notification_handler.dart';
import 'notification_registry.dart';

/// Dispatches notifications to the appropriate handler.
///
/// Uses [NotificationRegistry] to find matching handlers and
/// executes them in priority order.
class NotificationDispatcher {
  final NotificationRegistry _registry;

  NotificationDispatcher({NotificationRegistry? registry})
    : _registry = registry ?? NotificationRegistry.instance;

  /// Dispatch a notification payload to the appropriate handler.
  ///
  /// Returns the result from the first handler that successfully processes
  /// the notification (returns [NotificationHandleResult.handled]).
  ///
  /// If no handler processes it, returns [NotificationHandleResult.unhandled].
  Future<NotificationHandleResult> dispatch(
    NotificationPayload payload,
    NotificationContext context,
  ) async {
    if (kDebugMode) {
      debugPrint(
        '📬 NotificationDispatcher: Dispatching ${payload.type.value}',
      );
      debugPrint('   Payload: $payload');
      debugPrint(
        '   Context: fromTap=${context.isFromTap}, coldStart=${context.isColdStart}',
      );
    }

    final handler = _registry.findHandler(payload);

    if (handler == null) {
      if (kDebugMode) {
        debugPrint(
          '⚠️ NotificationDispatcher: No handler found for ${payload.type.value}',
        );
      }
      return NotificationHandleResult.unhandled;
    }

    if (kDebugMode) {
      debugPrint(
        '📬 NotificationDispatcher: Using handler ${handler.handlerId}',
      );
    }

    try {
      final result = await handler.handle(payload, context);

      if (kDebugMode) {
        debugPrint('📬 NotificationDispatcher: Handler returned $result');
      }

      return result;
    } catch (e, stackTrace) {
      if (kDebugMode) {
        debugPrint(
          '🔴 NotificationDispatcher: Handler ${handler.handlerId} threw error',
        );
        debugPrint('Error: $e');
        debugPrint('StackTrace: $stackTrace');
      }
      return NotificationHandleResult.error;
    }
  }

  /// Dispatch to all matching handlers (not just the first one).
  ///
  /// Useful when multiple systems need to react to the same notification.
  Future<List<NotificationHandleResult>> dispatchToAll(
    NotificationPayload payload,
    NotificationContext context,
  ) async {
    final handlers = _registry.findAllHandlers(payload);

    if (handlers.isEmpty) {
      if (kDebugMode) {
        debugPrint(
          '⚠️ NotificationDispatcher: No handlers found for ${payload.type.value}',
        );
      }
      return [NotificationHandleResult.unhandled];
    }

    final results = <NotificationHandleResult>[];

    for (final handler in handlers) {
      try {
        final result = await handler.handle(payload, context);
        results.add(result);
      } catch (e) {
        if (kDebugMode) {
          debugPrint(
            '🔴 NotificationDispatcher: Handler ${handler.handlerId} error: $e',
          );
        }
        results.add(NotificationHandleResult.error);
      }
    }

    return results;
  }
}
