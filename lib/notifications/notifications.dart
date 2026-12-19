/// Push Notification System for dgputt
///
/// This module provides a complete, extensible push notification system
/// built on Firebase Cloud Messaging (FCM) and flutter_local_notifications.
///
/// ## Quick Start
///
/// 1. Initialize in main:
/// ```dart
/// await NotificationService.instance.initialize(
///   tokenRepository: FirestoreTokenRepository(),
/// );
/// await NotificationService.instance.requestPermission();
/// await NotificationService.instance.register(); // FID saved via onRegistered
/// // On logout, before FirebaseAuth.signOut():
/// await NotificationService.instance.unregister();
/// ```
///
/// 2. Register custom handlers:
/// ```dart
/// NotificationRegistry.instance.register(MyCustomHandler());
/// ```
///
/// ## Architecture
///
/// - **Models**: Type-safe payload representation
/// - **Handlers**: Single-responsibility notification processors
/// - **Registry**: Central handler registration
/// - **Dispatcher**: Routes payloads to handlers
/// - **Service**: FCM/local notification integration
/// - **Repository**: FID persistence (Firestore)
///
/// ## Adding New Notification Types
///
/// 1. Add type to [NotificationType] enum
/// 2. Create handler implementing [NotificationHandler]
/// 3. Register handler in app startup or [NotificationService.initialize]
///
/// See NOTIFICATIONS.md for payload format and testing guide.
library;

// Models
export 'models/models.dart';

// Handlers
export 'handlers/handlers.dart';

// Services
export 'services/services.dart';

// Repository
export 'repository/repository.dart';
