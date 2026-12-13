import 'dart:convert';
import 'dart:io';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import 'badge_service.dart';
import '../handlers/handlers.dart';
import '../models/models.dart';
import '../repository/notification_token_repository.dart';

/// Top-level background message handler (must be top-level function).
///
/// This is called when the app is in background or terminated.
/// It runs in a separate isolate, so it cannot access app state.
@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  if (kDebugMode) {
    debugPrint('📬 Background message received: ${message.messageId}');
    debugPrint('   Data: ${message.data}');
  }

  // Note: Cannot show local notification here reliably on all platforms
  // FCM will show the notification if it has notification payload
  // Data-only messages can be processed but UI interactions are limited
}

/// Main notification service handling FCM and local notifications.
///
/// Responsibilities:
/// - Initialize FCM and local notifications
/// - Request permissions (iOS + Android 13+)
/// - Manage FCM token lifecycle
/// - Display foreground notifications
/// - Route tap events through dispatcher
class NotificationService {
  static NotificationService? _instance;

  /// Singleton instance
  static NotificationService get instance {
    _instance ??= NotificationService._();
    return _instance!;
  }

  NotificationService._();

  /// For testing: reset the singleton
  @visibleForTesting
  static void resetInstance() {
    _instance = null;
  }

  final FirebaseMessaging _messaging = FirebaseMessaging.instance;
  final FlutterLocalNotificationsPlugin _localNotifications =
      FlutterLocalNotificationsPlugin();
  final NotificationParser _parser = const NotificationParser();
  late final NotificationDispatcher _dispatcher;

  NotificationTokenRepository? _tokenRepository;
  String? _currentUserId;
  bool _isInitialized = false;

  /// Pending initial message for cold start (handled once app is ready)
  NotificationPayload? _pendingInitialPayload;

  /// Android notification channel configuration
  static const AndroidNotificationChannel _defaultChannel =
      AndroidNotificationChannel(
        'dgputt_default', // id
        'General Notifications', // name
        description: 'Default notification channel for dgputt',
        importance: Importance.high,
        enableVibration: true,
        playSound: true,
      );

  /// High priority channel for time-sensitive notifications
  static const AndroidNotificationChannel _highPriorityChannel =
      AndroidNotificationChannel(
        'dgputt_high_priority',
        'Important Notifications',
        description: 'Time-sensitive notifications like league events',
        importance: Importance.max,
        enableVibration: true,
        playSound: true,
      );

  /// Whether the service has been initialized
  bool get isInitialized => _isInitialized;

  /// Current FCM token
  String? _fcmToken;
  String? get fcmToken => _fcmToken;

  /// Initialize the notification service.
  ///
  /// Call this early in app startup (before runApp or in main).
  /// [tokenRepository] - Optional repository for persisting tokens
  /// [userId] - Current user ID (for token association)
  Future<void> initialize({
    NotificationTokenRepository? tokenRepository,
    String? userId,
  }) async {
    if (_isInitialized) {
      if (kDebugMode) {
        debugPrint('📬 NotificationService: Already initialized');
      }
      return;
    }

    _tokenRepository = tokenRepository;
    _currentUserId = userId;
    _dispatcher = NotificationDispatcher();

    // Register default handlers
    _registerDefaultHandlers();

    // Initialize local notifications
    await _initializeLocalNotifications();

    // Create Android channels
    await _createNotificationChannels();

    // Set up FCM listeners
    _setupFCMListeners();

    // Check for initial message (cold start from notification tap)
    // Store it but don't navigate yet - app isn't ready
    await _checkForInitialMessage();

    // Clear badge when app starts
    await clearBadge();

    _isInitialized = true;

    if (kDebugMode) {
      debugPrint('📬 NotificationService: Initialized successfully');
    }
  }

  /// Clear the app badge count (iOS)
  Future<void> clearBadge() async {
    await BadgeService.clearBadge();
  }

  /// Request notification permissions from the user.
  ///
  /// Returns true if permissions were granted.
  Future<bool> requestPermission() async {
    if (kDebugMode) {
      debugPrint('📬 NotificationService: Requesting permissions');
    }

    // iOS permission request
    final settings = await _messaging.requestPermission(
      alert: true,
      announcement: false,
      badge: true,
      carPlay: false,
      criticalAlert: false,
      provisional: false,
      sound: true,
    );

    final granted =
        settings.authorizationStatus == AuthorizationStatus.authorized ||
        settings.authorizationStatus == AuthorizationStatus.provisional;

    if (kDebugMode) {
      debugPrint(
        '📬 NotificationService: Permission status: ${settings.authorizationStatus}',
      );
    }

    // Android 13+ requires explicit permission
    if (Platform.isAndroid) {
      final androidPlugin = _localNotifications
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      if (androidPlugin != null) {
        final androidGranted = await androidPlugin
            .requestNotificationsPermission();
        if (kDebugMode) {
          debugPrint(
            '📬 NotificationService: Android permission: $androidGranted',
          );
        }
        return granted && (androidGranted ?? false);
      }
    }

    return granted;
  }

  /// Get and optionally refresh the FCM token.
  ///
  /// [forceRefresh] - Delete existing token and get a new one
  Future<String?> getToken({bool forceRefresh = false}) async {
    try {
      if (forceRefresh) {
        await _messaging.deleteToken();
      }

      _fcmToken = await _messaging.getToken();

      if (kDebugMode) {
        debugPrint('📬 NotificationService: FCM Token: $_fcmToken');
      }

      // Persist token if repository is available
      if (_fcmToken != null && _tokenRepository != null) {
        await _tokenRepository!.saveToken(
          token: _fcmToken!,
          userId: _currentUserId,
        );
      }

      return _fcmToken;
    } catch (e) {
      if (kDebugMode) {
        debugPrint('🔴 NotificationService: Error getting token: $e');
      }
      return null;
    }
  }

  /// Update the current user ID and re-register token.
  Future<void> setUserId(String? userId) async {
    if (_currentUserId == userId) return;

    _currentUserId = userId;

    if (_fcmToken != null && _tokenRepository != null) {
      await _tokenRepository!.saveToken(token: _fcmToken!, userId: userId);
    }
  }

  /// Manually show a local notification (useful for foreground display).
  Future<void> showLocalNotification({
    required String title,
    required String body,
    Map<String, dynamic>? payload,
    String? channelId,
  }) async {
    final androidDetails = AndroidNotificationDetails(
      channelId ?? _defaultChannel.id,
      channelId != null ? 'Custom Channel' : _defaultChannel.name,
      channelDescription: _defaultChannel.description,
      importance: Importance.high,
      priority: Priority.high,
      icon: '@mipmap/ic_launcher',
    );

    const iosDetails = DarwinNotificationDetails(
      presentAlert: true,
      presentBadge: true,
      presentSound: true,
    );

    final details = NotificationDetails(
      android: androidDetails,
      iOS: iosDetails,
    );

    await _localNotifications.show(
      id: DateTime.now().millisecondsSinceEpoch.remainder(100000),
      title: title,
      body: body,
      notificationDetails: details,
      payload: payload != null ? jsonEncode(payload) : null,
    );
  }

  // ============ Private Methods ============

  void _registerDefaultHandlers() {
    NotificationRegistry.instance.registerAll([
      LeagueNotificationHandler(),
      DeepLinkNotificationHandler(),
      GenericNotificationHandler(), // Fallback - lowest priority
    ]);
  }

  Future<void> _initializeLocalNotifications() async {
    const androidSettings = AndroidInitializationSettings(
      '@mipmap/ic_launcher',
    );

    const iosSettings = DarwinInitializationSettings(
      requestAlertPermission: false, // We request separately
      requestBadgePermission: false,
      requestSoundPermission: false,
    );

    const settings = InitializationSettings(
      android: androidSettings,
      iOS: iosSettings,
    );

    await _localNotifications.initialize(
      settings: settings,
      onDidReceiveNotificationResponse: _onNotificationTap,
      // Background tap handled via FCM's onMessageOpenedApp instead
    );
  }

  Future<void> _createNotificationChannels() async {
    if (!Platform.isAndroid) return;

    final androidPlugin = _localNotifications
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();

    if (androidPlugin != null) {
      await androidPlugin.createNotificationChannel(_defaultChannel);
      await androidPlugin.createNotificationChannel(_highPriorityChannel);

      if (kDebugMode) {
        debugPrint('📬 NotificationService: Android channels created');
      }
    }
  }

  void _setupFCMListeners() {
    // Foreground messages
    FirebaseMessaging.onMessage.listen(_handleForegroundMessage);

    // Background tap (app was in background, user tapped notification)
    FirebaseMessaging.onMessageOpenedApp.listen(_handleNotificationTap);

    // Token refresh
    _messaging.onTokenRefresh.listen(_handleTokenRefresh);

    // Set foreground presentation options (iOS)
    _messaging.setForegroundNotificationPresentationOptions(
      alert: true,
      badge: true,
      sound: true,
    );

    if (kDebugMode) {
      debugPrint('📬 NotificationService: FCM listeners set up');
    }
  }

  /// Check for initial message during init - store but don't navigate yet
  Future<void> _checkForInitialMessage() async {
    final initialMessage = await _messaging.getInitialMessage();

    if (initialMessage != null) {
      if (kDebugMode) {
        debugPrint(
          '📬 NotificationService: Initial message found (cold start) - stored for later',
        );
      }
      _pendingInitialPayload = _parser.parse(initialMessage);
    }
  }

  /// Handle pending initial message once app is fully ready.
  /// Call this after the navigation context is available (e.g., in Root widget).
  Future<void> handlePendingNotification() async {
    if (_pendingInitialPayload == null) return;

    if (kDebugMode) {
      debugPrint(
        '📬 NotificationService: Handling pending cold-start notification',
      );
      debugPrint('   Type: ${_pendingInitialPayload!.type}');
      debugPrint('   EntityId: ${_pendingInitialPayload!.entityId}');
    }

    final payload = _pendingInitialPayload!;
    _pendingInitialPayload = null; // Clear so we don't handle twice

    const context = NotificationContext(
      isFromTap: true,
      isColdStart: true,
      isAppInForeground: false,
    );

    await _dispatcher.dispatch(payload, context);
  }

  /// Check if there's a pending notification from cold start
  bool get hasPendingNotification => _pendingInitialPayload != null;

  Future<void> _handleForegroundMessage(RemoteMessage message) async {
    if (kDebugMode) {
      debugPrint('📬 NotificationService: Foreground message received');
      debugPrint('   Title: ${message.notification?.title}');
      debugPrint('   Body: ${message.notification?.body}');
      debugPrint('   Data: ${message.data}');
    }

    final payload = _parser.parse(message);

    // Show local notification for foreground messages on Android only.
    // iOS already shows the notification via setForegroundNotificationPresentationOptions.
    if (payload.hasContent && !Platform.isIOS) {
      await showLocalNotification(
        title: payload.title ?? 'dgputt',
        body: payload.body ?? '',
        payload: payload.rawData,
      );
    }

    // Also dispatch to handlers (they can decide to do something)
    const context = NotificationContext(
      isFromTap: false,
      isColdStart: false,
      isAppInForeground: true,
    );

    await _dispatcher.dispatch(payload, context);
  }

  Future<void> _handleNotificationTap(RemoteMessage message) async {
    if (kDebugMode) {
      debugPrint('📬 NotificationService: Notification tapped (background)');
    }

    // Clear badge when notification is tapped
    await clearBadge();

    final payload = _parser.parse(message);
    const context = NotificationContext(
      isFromTap: true,
      isColdStart: false,
      isAppInForeground: false,
    );

    await _dispatcher.dispatch(payload, context);
  }

  Future<void> _handleTokenRefresh(String newToken) async {
    if (kDebugMode) {
      debugPrint('📬 NotificationService: Token refreshed: $newToken');
    }

    _fcmToken = newToken;

    if (_tokenRepository != null) {
      await _tokenRepository!.saveToken(
        token: newToken,
        userId: _currentUserId,
      );
    }
  }

  // Local notification tap handler
  void _onNotificationTap(NotificationResponse response) {
    if (kDebugMode) {
      debugPrint('📬 NotificationService: Local notification tapped');
      debugPrint('   Payload: ${response.payload}');
    }

    if (response.payload == null || response.payload!.isEmpty) return;

    try {
      final data = jsonDecode(response.payload!) as Map<String, dynamic>;
      final payload = _parser.parseFromMap(data);
      const context = NotificationContext(
        isFromTap: true,
        isColdStart: false,
        isAppInForeground: true,
      );

      _dispatcher.dispatch(payload, context);
    } catch (e) {
      if (kDebugMode) {
        debugPrint('🔴 NotificationService: Error parsing tap payload: $e');
      }
    }
  }
}

/// Background notification tap handler (must be top-level).
@pragma('vm:entry-point')
void onBackgroundNotificationTap(NotificationResponse response) {
  if (kDebugMode) {
    debugPrint('📬 Background notification tap: ${response.payload}');
  }
  // Background taps are handled when app resumes via initialMessage/onMessageOpenedApp
}
