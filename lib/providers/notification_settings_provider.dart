import 'package:dgputt/models/notification_settings.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/foundation.dart';

/// Provider for managing global notification settings.
///
/// Settings are stored in Firebase at:
/// `_userNotificationSettings/{userId}` with structure:
/// ```json
/// {
///   "newEventsInFavorites": true,
///   "newRoundsInEvents": true,
///   "tdMessages": true
/// }
/// ```
class NotificationSettingsProvider extends ChangeNotifier {
  NotificationSettings _settings = const NotificationSettings();
  bool _isLoading = false;
  String? _errorMessage;

  /// Current notification settings.
  NotificationSettings get settings => _settings;

  /// Whether data is currently loading.
  bool get isLoading => _isLoading;

  /// Error message if loading failed.
  String? get errorMessage => _errorMessage;

  /// Current user ID.
  String? get _userId => FirebaseAuth.instance.currentUser?.uid;

  /// Firebase reference for user settings.
  DatabaseReference? get _settingsRef {
    final userId = _userId;
    if (userId == null) return null;
    return FirebaseDatabase.instance.ref('_userNotificationSettings/$userId');
  }

  /// Load notification settings from Firebase.
  Future<void> loadSettings() async {
    if (_userId == null) return;

    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final snapshot = await _settingsRef!.get();

      if (snapshot.exists && snapshot.value != null) {
        _settings = NotificationSettings.fromFirebase(snapshot.value);
      } else {
        // No settings stored yet, use defaults
        _settings = const NotificationSettings();
      }

      _isLoading = false;
      notifyListeners();

      if (kDebugMode) {
        debugPrint(
          '🔔 Loaded notification settings: ${_settings.toFirebase()}',
        );
      }
    } catch (e) {
      _isLoading = false;
      _errorMessage = e.toString();
      notifyListeners();

      if (kDebugMode) {
        debugPrint('🔴 Error loading notification settings: $e');
      }
    }
  }

  /// Update a specific setting.
  Future<void> updateSetting({
    bool? newEventsInFavorites,
    bool? newRoundsInEvents,
    bool? tdMessages,
  }) async {
    if (_userId == null) return;

    final previous = _settings;
    _settings = _settings.copyWith(
      newEventsInFavorites: newEventsInFavorites,
      newRoundsInEvents: newRoundsInEvents,
      tdMessages: tdMessages,
    );
    notifyListeners();

    try {
      await _settingsRef!.set(_settings.toFirebase());

      if (kDebugMode) {
        debugPrint(
          '🔔 Updated notification settings: ${_settings.toFirebase()}',
        );
      }
    } catch (e) {
      // Revert on error
      _settings = previous;
      notifyListeners();

      if (kDebugMode) {
        debugPrint('🔴 Error updating notification settings: $e');
      }
      rethrow;
    }
  }

  /// Toggle newEventsInFavorites setting.
  Future<void> toggleNewEventsInFavorites() async {
    await updateSetting(newEventsInFavorites: !_settings.newEventsInFavorites);
  }

  /// Toggle newRoundsInEvents setting.
  Future<void> toggleNewRoundsInEvents() async {
    await updateSetting(newRoundsInEvents: !_settings.newRoundsInEvents);
  }

  /// Toggle tdMessages setting.
  Future<void> toggleTdMessages() async {
    await updateSetting(tdMessages: !_settings.tdMessages);
  }
}
