/// Defines all supported notification types in the app.
///
/// To add a new notification type:
/// 1. Add the type to this enum
/// 2. Create a handler class implementing [NotificationHandler]
/// 3. Register the handler in [NotificationRegistry]
enum NotificationType {
  /// Generic notification with no special handling
  generic('generic'),

  /// Deep link notification that navigates to a specific route
  deepLink('deep_link'),

  /// League-related notifications (events, updates)
  leagueUpdate('league_update'),

  /// Round/game related notifications
  roundUpdate('round_update'),

  /// Friend activity notifications
  friendActivity('friend_activity'),

  /// Achievement/milestone notifications
  achievement('achievement'),

  /// Promotional/marketing notifications
  promo('promo'),

  /// System notifications (maintenance, updates)
  system('system');

  const NotificationType(this.value);

  /// The string value used in the payload
  final String value;

  /// Parse a string to [NotificationType], returns [generic] if unknown.
  static NotificationType fromString(String? value) {
    if (value == null || value.isEmpty) return NotificationType.generic;

    return NotificationType.values.firstWhere(
      (type) => type.value == value,
      orElse: () => NotificationType.generic,
    );
  }

  /// Check if this type is a known/registered type
  bool get isKnown => this != NotificationType.generic;
}
