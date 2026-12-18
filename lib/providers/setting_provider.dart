import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:dgputt/models/round/round.dart';

class SettingsProvider with ChangeNotifier {
  String? _units;

  String? _vibrate;
  ThemeMode _themeMode = ThemeMode.system;

  bool _showStance = true;
  bool _showStyle = true;
  bool _showWind = true;
  bool _showElevation = true;
  bool _showObstacles = true;
  bool _showTension = true;
  bool _showFooting = true;

  Stance? _defaultStance;
  Style? _defaultStyle;

  final List<String> _meterDstNormal = ['5m', '6m', '7m', '8m', '9m', '10m'];
  final List<double> _meterDstNormalValues = [5, 6, 7, 8, 9, 10];

  List<String> get meterDstNormal {
    return _meterDstNormal;
  }

  List<double> get meterDstNormalValues {
    return _meterDstNormalValues;
  }

  final List<String> _feetDstNormal = [
    '16ft',
    '20ft',
    '23ft',
    '26ft',
    '30ft',
    '33ft',
  ];

  List<String> get feetDstNormal {
    return _feetDstNormal;
  }

  final List<String> _meterDstLong = ['10m', '11m', '12m', '13m', '14m', '15m'];
  final List<double> _meterDstLongValues = [10, 11, 12, 13, 14, 15];

  List<String> get meterDstLong {
    return _meterDstLong;
  }

  List<double> get meterDstLongValues {
    return _meterDstLongValues;
  }

  final List<String> _feetDstLong = [
    '33ft',
    '36ft',
    '40ft',
    '43ft',
    '46ft',
    '50ft',
  ];

  List<String> get feetDstLong {
    return _feetDstLong;
  }

  /// Returns the current distance list based on the selected units.
  List<String> get dst => units == 'Meter' ? meterDstFull : feetDstFull;

  /// The normal and long practice ranges in the selected units, so a caller
  /// picking a distance list never has to know which unit it is in.
  List<String> get dstNormal =>
      units == 'Meter' ? meterDstNormal : feetDstNormal;
  List<String> get dstLong => units == 'Meter' ? meterDstLong : feetDstLong;

  /// The round-scoring distance list in the selected units.
  List<String> get roundDst => units == 'Meter' ? roundDstMeter : roundDstFeet;

  final List<String> _meterDstFull = [
    '4m',
    '5m',
    '6m',
    '7m',
    '8m',
    '9m',
    '10m',
    '11m',
    '12m',
    '13m',
    '14m',
    '15m',
  ];
  final List<double> _meterDstFullValues = [
    4,
    5,
    6,
    7,
    8,
    9,
    10,
    11,
    12,
    13,
    14,
    15,
  ];

  List<String> get meterDstFull {
    return _meterDstFull;
  }

  List<double> get meterDstFullValues {
    return _meterDstFullValues;
  }

  final List<String> _feetDstFull = [
    '13ft',
    '16ft',
    '20ft',
    '23ft',
    '26ft',
    '30ft',
    '33ft',
    '36ft',
    '40ft',
    '43ft',
    '46ft',
    '50ft',
  ];

  List<String> get feetDstFull {
    return _feetDstFull;
  }

  final List<String> _roundDstMeter = [
    'Tap-in',
    '1-3m',
    '3-5m',
    '5-7m',
    '7-10m',
    '10-15m',
    '15-20m',
    '20m+',
  ];

  List<String> get roundDstMeter {
    return _roundDstMeter;
  }

  final List<String> _roundDstFeet = [
    'Tap-in',
    '3-10ft',
    '10-16ft',
    '16-23ft',
    '23-33ft',
    '33-50ft',
    '50-63ft',
    '63ft+',
  ];

  List<String> get roundDstFeet {
    return _roundDstFeet;
  }

  SettingsProvider() {
    _units = 'Meter';
    _vibrate = 'light';
    loadUnits();
    loadVibration();
    loadPuttSettings();
    loadThemeMode();
  }

  //Getters
  String? get units => _units;

  String? get vibrate => _vibrate;
  bool get showStance => _showStance;
  bool get showStyle => _showStyle;
  bool get showWind => _showWind;
  bool get showElevation => _showElevation;
  bool get showObstacles => _showObstacles;
  bool get showTension => _showTension;
  bool get showFooting => _showFooting;
  Stance? get defaultStance => _defaultStance;
  Style? get defaultStyle => _defaultStyle;
  ThemeMode get themeMode => _themeMode;

  double meterDistanceForNormalIndex(int index) {
    final int safeIndex = index.clamp(0, _meterDstNormalValues.length - 1);
    return _meterDstNormalValues[safeIndex];
  }

  double meterDistanceForLongIndex(int index) {
    final int safeIndex = index.clamp(0, _meterDstLongValues.length - 1);
    return _meterDstLongValues[safeIndex];
  }

  double meterDistanceForFullIndex(int index) {
    final int safeIndex = index.clamp(0, _meterDstFullValues.length - 1);
    return _meterDstFullValues[safeIndex];
  }

  //Setters
  dynamic setNormalDstListInGame(List<String> dstList) {
    if (_units == 'Meter') {
      dstList = meterDstNormal;
    } else {
      dstList = feetDstNormal;
    }
  }

  void setUnits(String units) {
    _units = units;
    notifyListeners();
    saveUnits();
  }

  void setThemeMode(ThemeMode mode) {
    if (_themeMode == mode) {
      return;
    }
    _themeMode = mode;
    notifyListeners();
    _saveThemeMode();
  }

  dynamic saveUnits() async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    prefs.setString('units', _units!);
  }

  dynamic loadUnits() async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    String? units = prefs.getString('units');

    if (units != null) setUnits(units);
  }

  Future<void> loadThemeMode() async {
    final prefs = await SharedPreferences.getInstance();
    final stored = prefs.getString('themeMode');
    if (stored == null) {
      return;
    }

    switch (stored) {
      case 'light':
        _themeMode = ThemeMode.light;
        break;
      case 'dark':
        _themeMode = ThemeMode.dark;
        break;
      default:
        _themeMode = ThemeMode.system;
    }
    notifyListeners();
  }

  Future<void> _saveThemeMode() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('themeMode', _themeMode.name);
  }

  void changeVibration(dynamic vibrate) {
    _vibrate = vibrate;
    notifyListeners();
    saveVibration();
  }

  void saveVibration() async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    prefs.setString('vibrate', _vibrate!);
  }

  void loadVibration() async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    String? vibrate = prefs.getString('vibrate');
    if (vibrate != null) changeVibration(vibrate);
  }

  // ----- Putt detail settings -----
  void setShowStance(bool value) {
    _showStance = value;
    notifyListeners();
    _saveBool('showStance', value);
  }

  void setShowStyle(bool value) {
    _showStyle = value;
    notifyListeners();
    _saveBool('showStyle', value);
  }

  void setShowWind(bool value) {
    _showWind = value;
    notifyListeners();
    _saveBool('showWind', value);
  }

  void setShowElevation(bool value) {
    _showElevation = value;
    notifyListeners();
    _saveBool('showElevation', value);
  }

  void setShowObstacles(bool value) {
    _showObstacles = value;
    notifyListeners();
    _saveBool('showObstacles', value);
  }

  void setShowTension(bool value) {
    _showTension = value;
    notifyListeners();
    _saveBool('showTension', value);
  }

  void setShowFooting(bool value) {
    _showFooting = value;
    notifyListeners();
    _saveBool('showFooting', value);
  }

  void setDefaultStance(Stance? stance) {
    _defaultStance = stance;
    notifyListeners();
    _saveString('defaultStance', stance?.name);
  }

  void setDefaultStyle(Style? style) {
    _defaultStyle = style;
    notifyListeners();
    _saveString('defaultStyle', style?.name);
  }

  Future<void> _saveBool(String key, bool value) async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    prefs.setBool(key, value);
  }

  Future<void> _saveString(String key, String? value) async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    if (value == null) {
      prefs.remove(key);
    } else {
      prefs.setString(key, value);
    }
  }

  void loadPuttSettings() async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    _showStance = prefs.getBool('showStance') ?? true;
    _showStyle = prefs.getBool('showStyle') ?? true;
    _showWind = prefs.getBool('showWind') ?? true;
    _showElevation = prefs.getBool('showElevation') ?? true;
    _showObstacles = prefs.getBool('showObstacles') ?? true;
    _showTension = prefs.getBool('showTension') ?? true;
    _showFooting = prefs.getBool('showFooting') ?? true;
    final ds = prefs.getString('defaultStance');
    if (ds != null) {
      try {
        _defaultStance = Stance.values.firstWhere((e) => e.name == ds);
      } catch (_) {}
    }
    final sty = prefs.getString('defaultStyle');
    if (sty != null) {
      try {
        _defaultStyle = Style.values.firstWhere((e) => e.name == sty);
      } catch (_) {}
    }
    notifyListeners();
  }
}
