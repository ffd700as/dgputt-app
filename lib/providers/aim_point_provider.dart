import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:material_ui/material_ui.dart';

class AimPointProvider with ChangeNotifier {
  static const Offset _defaultPoint = Offset(0.5, 0.35);

  Offset? _aimPoint = _defaultPoint;
  Offset? get aimPoint => _aimPoint;

  AimPointProvider() {
    FirebaseAuth.instance.authStateChanges().listen((user) {
      if (user == null) {
        _aimPoint = _defaultPoint;
        notifyListeners();
      } else {
        loadAimPoint(user.uid);
      }
    });
  }

  Future<void> loadAimPoint(String uid) async {
    final snap = await FirebaseDatabase.instance
        .ref('_users/$uid/aimPoint')
        .get();
    if (snap.exists) {
      final x = (snap.child('x').value as num?)?.toDouble();
      final y = (snap.child('y').value as num?)?.toDouble();
      if (x != null && y != null) {
        _aimPoint = Offset(x, y);
        notifyListeners();
        return;
      }
    }
    _aimPoint = _defaultPoint;
    notifyListeners();
  }

  Future<void> setAimPoint(String uid, Offset point) async {
    _aimPoint = point;
    notifyListeners();
    await FirebaseDatabase.instance.ref('_users/$uid/aimPoint').set({
      'x': point.dx,
      'y': point.dy,
    });
  }
}
