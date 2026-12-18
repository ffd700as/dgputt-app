import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

class UserFlowProvider extends ChangeNotifier {
  bool? _seenLanding;

  UserFlowProvider() {
    _seenLanding = false;
    loadLandingStatus();
  }

  // Getters
  bool? get seenLanding => _seenLanding;

  // Setters
  void changeLandingStatus() {
    _seenLanding = true;
    notifyListeners();
    saveLandingStatus();
  }

  void saveLandingStatus() async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    prefs.setBool('seenLanding', true);
  }

  void loadLandingStatus() async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    bool? seenLoadingStatus = prefs.getBool('seenLanding');

    if (seenLoadingStatus != null) changeLandingStatus();
  }
}
