import 'package:cloud_functions/cloud_functions.dart';
import 'package:dgputt/components/success_snackbar.dart';
import 'package:dgputt/models/dgpuser.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:material_ui/material_ui.dart';

import 'dart:math';

class PdgaProvider extends ChangeNotifier {
  String _pdgaNumber = '';
  String get pdgaNumber => _pdgaNumber;
  String _displayName = '';
  String get displayName => _displayName;
  bool _isPdgaLinked = false;
  bool get isPdgaLinked => _isPdgaLinked;
  String _verificationCode = '';
  String get verificationCode => _verificationCode;

  bool isLoading = false;
  bool isSendingEmail = false;

  void setPdgaLinked(bool value) {
    _isPdgaLinked = value;
    notifyListeners();
  }

  void setPdgaNumber(String value) {
    _pdgaNumber = value;
    notifyListeners();
  }

  void setDisplayName(String value) {
    _displayName = value;
    notifyListeners();
  }

  void resetVerificationCode() {
    _verificationCode = '';
    notifyListeners();
  }

  PdgaProvider() {
    checkPdgaLinked();
  }

  Future checkPdgaLinked() async {
    isLoading = true;
    notifyListeners();
    String uid = FirebaseAuth.instance.currentUser!.uid;
    DatabaseReference dbRef = FirebaseDatabase.instance.ref('_users/$uid');
    DatabaseEvent event = await dbRef.once();
    DgpUser user = DgpUser.fromJson(event.snapshot.value as Map);
    _pdgaNumber = user.pdgaNumber ?? '';
    _displayName = user.displayName ?? '';
    if (pdgaNumber == '') {
      setPdgaLinked(false);
    } else {
      setPdgaLinked(true);
    }
    setDisplayName(displayName);
    setPdgaNumber(pdgaNumber);
    isLoading = false;
    notifyListeners();
  }

  String generateVerificationCode() {
    var rng = Random();
    String code = '';
    for (int i = 0; i < 6; i++) {
      code += rng.nextInt(10).toString();
    }
    return code;
  }

  Future<void> sendVerificationCode(String email, BuildContext context) async {
    isSendingEmail = true;
    notifyListeners();
    _verificationCode = generateVerificationCode();
    FirebaseFunctions functions = FirebaseFunctions.instance;
    HttpsCallable callable = functions.httpsCallable('sendVerificationEmail');
    await callable.call(<String, dynamic>{
      'email': email,
      'code': verificationCode,
    });
    isSendingEmail = false;
    notifyListeners();
    if (context.mounted) {
      showSuccessSnackbar(
        'Check your mail',
        'We sent you an email with a verfication code.',
        context,
      );
    }
  }

  Future<void> linkPdga(
    String pdgaNumber,
    verificationCode,
    BuildContext context,
  ) async {
    String uid = FirebaseAuth.instance.currentUser!.uid;
    DatabaseReference dbRef = FirebaseDatabase.instance.ref('_users/$uid');
    await dbRef.update({'pdgaNumber': pdgaNumber});
    setPdgaNumber(pdgaNumber);
    setPdgaLinked(true);

    resetVerificationCode();
  }

  Future<void> unlinkPdga(BuildContext context) async {
    String uid = FirebaseAuth.instance.currentUser!.uid;
    DatabaseReference dbRef = FirebaseDatabase.instance.ref('_users/$uid');
    await dbRef.update({'pdgaNumber': ''});
    setPdgaNumber('');
    setPdgaLinked(false);
  }
}
