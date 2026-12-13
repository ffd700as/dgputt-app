/// Global notification settings for the user.
///
/// Stored at `_userNotificationSettings/{userId}` in Firebase RTDB.
class NotificationSettings {
  final bool newEventsInFavorites;
  final bool newRoundsInEvents;
  final bool tdMessages;

  const NotificationSettings({
    this.newEventsInFavorites = true,
    this.newRoundsInEvents = true,
    this.tdMessages = true,
  });

  /// Create from Firebase value.
  factory NotificationSettings.fromFirebase(dynamic value) {
    if (value == null || value is! Map) {
      return const NotificationSettings();
    }
    return NotificationSettings(
      newEventsInFavorites: value['newEventsInFavorites'] ?? true,
      newRoundsInEvents: value['newRoundsInEvents'] ?? true,
      tdMessages: value['tdMessages'] ?? true,
    );
  }

  /// Convert to Firebase-storable map.
  Map<String, dynamic> toFirebase() {
    return {
      'newEventsInFavorites': newEventsInFavorites,
      'newRoundsInEvents': newRoundsInEvents,
      'tdMessages': tdMessages,
    };
  }

  /// Create a copy with updated values.
  NotificationSettings copyWith({
    bool? newEventsInFavorites,
    bool? newRoundsInEvents,
    bool? tdMessages,
  }) {
    return NotificationSettings(
      newEventsInFavorites: newEventsInFavorites ?? this.newEventsInFavorites,
      newRoundsInEvents: newRoundsInEvents ?? this.newRoundsInEvents,
      tdMessages: tdMessages ?? this.tdMessages,
    );
  }
}
