import 'package:shared_preferences/shared_preferences.dart';

/// Local (on-device) bookkeeping for push registration.
///
/// Keeps:
/// - when this device's Firebase Installation ID (FID) was last saved to
///   Firestore, and for which user, so app start and login skip the write
///   when it was saved within [resaveInterval];
/// - the last legacy FCM registration token, if one is known, so its docs
///   can be deleted once the FID is saved.
class PushRegistrationStore {
  PushRegistrationStore({DateTime Function()? clock})
    : _clock = clock ?? DateTime.now;

  /// How long a saved FID counts as fresh.
  static const Duration resaveInterval = Duration(days: 7);

  static const String _kSavedFid = 'push.savedFid';
  static const String _kSavedUserId = 'push.savedFidUserId';
  static const String _kSavedAtMs = 'push.savedFidAtMs';
  static const String _kLegacyToken = 'push.legacyFcmToken';
  static const String _kLegacyChecked = 'push.legacyTokenChecked';

  final DateTime Function() _clock;

  Future<SharedPreferences> get _prefs => SharedPreferences.getInstance();

  /// True when [fid] was saved for [userId] within [resaveInterval].
  Future<bool> isFresh({required String fid, required String userId}) async {
    final prefs = await _prefs;
    if (prefs.getString(_kSavedFid) != fid) return false;
    if (prefs.getString(_kSavedUserId) != userId) return false;
    final savedAtMs = prefs.getInt(_kSavedAtMs);
    if (savedAtMs == null) return false;
    final age = _clock().difference(
      DateTime.fromMillisecondsSinceEpoch(savedAtMs),
    );
    return !age.isNegative && age < resaveInterval;
  }

  /// The FID last saved to Firestore, if any.
  Future<String?> savedFid() async => (await _prefs).getString(_kSavedFid);

  Future<void> markSaved({required String fid, required String userId}) async {
    final prefs = await _prefs;
    await prefs.setString(_kSavedFid, fid);
    await prefs.setString(_kSavedUserId, userId);
    await prefs.setInt(_kSavedAtMs, _clock().millisecondsSinceEpoch);
  }

  /// Forget the saved FID so the next login saves it again.
  Future<void> clearSaved() async {
    final prefs = await _prefs;
    await prefs.remove(_kSavedFid);
    await prefs.remove(_kSavedUserId);
    await prefs.remove(_kSavedAtMs);
  }

  Future<String?> legacyToken() async =>
      (await _prefs).getString(_kLegacyToken);

  Future<void> setLegacyToken(String token) async =>
      (await _prefs).setString(_kLegacyToken, token);

  Future<void> clearLegacyToken() async => (await _prefs).remove(_kLegacyToken);

  /// Whether the app has already tried to read a legacy token once.
  Future<bool> legacyTokenChecked() async =>
      (await _prefs).getBool(_kLegacyChecked) ?? false;

  Future<void> markLegacyTokenChecked() async =>
      (await _prefs).setBool(_kLegacyChecked, true);
}
