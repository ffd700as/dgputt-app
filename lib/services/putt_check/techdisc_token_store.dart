import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Keeps the player's TechDisc token on this phone only, in the Keychain or
/// Keystore. It gives access to their TechDisc account, so it is never sent to
/// our own backend. One per dgputt account, so a shared phone keeps them apart.
class TechDiscTokenStore {
  const TechDiscTokenStore(this._uid);

  static const FlutterSecureStorage _storage = FlutterSecureStorage();

  final String _uid;

  String get _key => 'techdisc_token_$_uid';

  Future<String?> read() => _storage.read(key: _key);

  Future<void> write(String token) => _storage.write(key: _key, value: token);

  Future<void> delete() => _storage.delete(key: _key);
}
