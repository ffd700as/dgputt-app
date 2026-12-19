import 'dart:io';

/// Repository interface for this device's push registration.
///
/// The device is identified by its Firebase Installation ID (FID). Legacy FCM
/// registration tokens, written by older app versions, are only ever deleted.
abstract class NotificationTokenRepository {
  /// Save or update this device's FID for [userId].
  Future<void> saveFid({required String fid, required String userId});

  /// Delete this device's FID docs (on logout).
  Future<void> deleteFid({required String fid, required String userId});

  /// Delete the docs of a legacy registration token once the FID is saved.
  Future<void> deleteLegacyToken({
    required String token,
    required String userId,
  });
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
