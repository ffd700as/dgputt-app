// ignore_for_file: depend_on_referenced_packages
import 'package:firebase_auth_platform_interface/firebase_auth_platform_interface.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';

/// Makes [uid] the signed-in user.
void signInAs(String uid) => FirebaseAuthPlatform.instance = _FakeAuth(uid);

class _FakeAuth extends Fake
    with MockPlatformInterfaceMixin
    implements FirebaseAuthPlatform {
  _FakeAuth(this.uid);

  final String uid;

  @override
  UserPlatform? get currentUser => _FakeUser(uid);

  @override
  FirebaseAuthPlatform delegateFor({required FirebaseApp app}) => this;

  @override
  FirebaseAuthPlatform setInitialValues({
    InternalUserDetails? currentUser,
    String? languageCode,
  }) => this;
}

class _FakeUser extends Fake
    with MockPlatformInterfaceMixin
    implements UserPlatform {
  _FakeUser(this.uid);

  @override
  final String uid;
}
