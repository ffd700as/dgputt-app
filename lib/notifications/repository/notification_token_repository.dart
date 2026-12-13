import 'dart:io';

/// Repository interface for managing FCM tokens.
///
/// Implement this to persist tokens to your backend.
/// The token should be associated with the user (if logged in)
/// or the device (if not logged in).
abstract class NotificationTokenRepository {
  /// Save or update the FCM token.
  ///
  /// [token] - The FCM registration token
  /// [userId] - The current user's ID (null if not logged in)
  Future<void> saveToken({required String token, String? userId});

  /// Delete the token (e.g., on logout or token invalidation).
  Future<void> deleteToken(String token);

  /// Get all tokens for a user (for backend use).
  Future<List<String>> getTokensForUser(String userId);
}

/// Device info helper for token registration.
class DeviceInfo {
  final String platform;
  final String? deviceId;

  DeviceInfo({required this.platform, this.deviceId});

  factory DeviceInfo.current() {
    return DeviceInfo(
      platform: Platform.isIOS ? 'ios' : 'android',
      deviceId: null, // Can be populated with device_info_plus if needed
    );
  }

  Map<String, dynamic> toMap() {
    return {'platform': platform, if (deviceId != null) 'deviceId': deviceId};
  }
}
