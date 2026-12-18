import 'package:material_ui/material_ui.dart';
import 'package:dgputt/services/data/db_service.dart';

class ProgressGamesProvider extends ChangeNotifier {
  String _selectedGame;
  String _selectedPeriod;
  List<String> _variantSuffixes;
  Map<String, Map<String, dynamic>> userProfiles = {};

  ProgressGamesProvider({
    required String initialGame,
    String initialPeriod = 'all',
    List<String> initialVariants = const [''],
  }) : _selectedGame = initialGame,
       _selectedPeriod = initialPeriod,
       _variantSuffixes = initialVariants;

  String get selectedGame => _selectedGame;
  String get selectedPeriod => _selectedPeriod;
  List<String> get variantSuffixes => _variantSuffixes;

  void setGame(String game, List<String> variants) {
    _selectedGame = game;
    _variantSuffixes = variants;
    notifyListeners();
  }

  void setPeriod(String period) {
    _selectedPeriod = period;
    notifyListeners();
  }

  Future<void> fetchJylyTableUsers(Set<String> uids) async {
    for (final uid in uids) {
      userProfiles[uid] = await DbService().fetchUserProfile(uid);
    }
    notifyListeners();
  }

  void ensureDefaultGame() {
    if (_selectedGame.isEmpty) {
      _selectedGame = 'stormputt';
      notifyListeners();
    }
  }
}
