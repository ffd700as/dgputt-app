import 'dart:async';

import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/foundation.dart';
import 'package:package_info_plus/package_info_plus.dart';

/// What the app needs to know to decide whether it must be updated.
class AppVersionStatus {
  const AppVersionStatus({required this.updateRequired, this.storeUrl});

  final bool updateRequired;
  final String? storeUrl;

  static const AppVersionStatus ok = AppVersionStatus(updateRequired: false);
}

/// Reads the minimum supported app version from `/_appConfig`:
///
/// ```json
/// { "minVersion": { "ios": "5.9.18", "android": "5.9.18" },
///   "storeUrl":   { "ios": "https://apps.apple.com/…", "android": "https://play.google.com/…" } }
/// ```
///
/// Anything that goes wrong (offline, missing config, unknown platform) lets
/// the user in: a forced update must never lock people out.
class AppVersionService {
  const AppVersionService();

  static const Duration _timeout = Duration(seconds: 5);

  Future<AppVersionStatus> check() async {
    final String? platform = _platformKey();
    if (platform == null) return AppVersionStatus.ok;

    try {
      final DataSnapshot snapshot = await FirebaseDatabase.instance
          .ref('_appConfig')
          .get()
          .timeout(_timeout);
      final Object? config = snapshot.value;
      if (config is! Map) return AppVersionStatus.ok;

      final String? minVersion = _platformValue(config['minVersion'], platform);
      if (minVersion == null) return AppVersionStatus.ok;

      final PackageInfo info = await PackageInfo.fromPlatform();
      if (compareVersions(info.version, minVersion) >= 0) {
        return AppVersionStatus.ok;
      }
      return AppVersionStatus(
        updateRequired: true,
        storeUrl: _platformValue(config['storeUrl'], platform),
      );
    } catch (e) {
      debugPrint('App version check skipped: $e');
      return AppVersionStatus.ok;
    }
  }

  static String? _platformKey() {
    if (kIsWeb) return null;
    switch (defaultTargetPlatform) {
      case TargetPlatform.iOS:
        return 'ios';
      case TargetPlatform.android:
        return 'android';
      default:
        return null;
    }
  }

  static String? _platformValue(Object? values, String platform) {
    if (values is! Map) return null;
    final Object? value = values[platform];
    return value is String && value.trim().isNotEmpty ? value.trim() : null;
  }

  /// Compares two versions like `5.9.17` (any `+build` part is ignored).
  /// Returns a negative number if [a] is older than [b], 0 if equal,
  /// and a positive number if [a] is newer.
  @visibleForTesting
  static int compareVersions(String a, String b) {
    final List<int> pa = _parts(a);
    final List<int> pb = _parts(b);
    for (int i = 0; i < 3; i++) {
      final int diff = pa[i] - pb[i];
      if (diff != 0) return diff;
    }
    return 0;
  }

  static List<int> _parts(String version) {
    final List<String> raw = version.split('+').first.trim().split('.');
    return List<int>.generate(
      3,
      (int i) => i < raw.length ? int.tryParse(raw[i]) ?? 0 : 0,
    );
  }
}
