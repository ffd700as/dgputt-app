import 'dart:convert';

import 'package:dgputt/constants/constants.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:dgputt/models/settings/round_type_def.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';

class RoundTypeProvider with ChangeNotifier {
  static const _storageKey = 'roundTypes';

  final List<RoundTypeDef> _types = [];
  final Map<String, bool> _enabledMap = {};

  List<RoundTypeDef> get types => List.unmodifiable(_types);
  List<RoundTypeDef> get visibleTypes =>
      _types.where((t) => t.enabled).toList(growable: false);

  static const _defaultIds = {'casual', 'weekly', 'nonPDGA', 'pdga'};

  RoundTypeProvider() {
    FirebaseAuth.instance.authStateChanges().listen((User? user) {
      if (user != null) {
        _load();
      } else {
        _types.clear();
        _loadLocal();
      }
    });
    _load();
  }

  Future<void> _load() async {
    await _loadLocal();

    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    final snap = await FirebaseDatabase.instance
        .ref('_users/${user.uid}/roundTypes')
        .get();
    if (!snap.exists || snap.value == null) return;

    final val = snap.value;
    List<dynamic> data = [];
    if (val is List) {
      data = val.where((e) => e != null).toList();
    } else if (val is Map) {
      data = Map<String, dynamic>.from(val).values.toList();
    }

    bool changed = false;
    for (final e in data) {
      final def = RoundTypeDef.fromJson(Map<String, dynamic>.from(e as Map));
      final idx = _types.indexWhere((t) => t.id == def.id);
      final enabled = idx >= 0
          ? _types[idx].enabled
          : (_enabledMap[def.id] ?? true);
      if (idx >= 0) {
        _types[idx] = def.copyWith(enabled: enabled);
      } else {
        _types.add(def.copyWith(enabled: enabled));
      }
      changed = true;
    }

    if (changed) {
      await _saveLocal();
      notifyListeners();
    }
  }

  Future<void> _saveLocal() async {
    final prefs = await SharedPreferences.getInstance();
    final data = _types.map((e) => {'id': e.id, 'enabled': e.enabled}).toList();
    prefs.setString(_storageKey, json.encode(data));
  }

  Future<void> _saveRemote() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    final ref = FirebaseDatabase.instance.ref('_users/${user.uid}/roundTypes');
    final data = _types.where((t) => !_defaultIds.contains(t.id)).map((e) {
      final json = Map<String, dynamic>.from(e.toJson());
      json.remove('enabled');
      return json;
    }).toList();
    await ref.set(data);
  }

  Future<void> _save() async {
    await _saveLocal();
    await _saveRemote();
  }

  Future<void> _loadLocal() async {
    final prefs = await SharedPreferences.getInstance();
    final jsonStr = prefs.getString(_storageKey);
    _types
      ..clear()
      ..addAll(_defaultTypes());
    _enabledMap.clear();
    if (jsonStr != null) {
      final data = json.decode(jsonStr) as List;
      for (final e in data) {
        final map = Map<String, dynamic>.from(e as Map);
        final id = map['id'] as String;
        final enabled = (map['enabled'] as bool?) ?? true;
        final idx = _types.indexWhere((t) => t.id == id);
        if (idx >= 0) {
          _types[idx] = _types[idx].copyWith(enabled: enabled);
        } else {
          _enabledMap[id] = enabled;
        }
      }
    }
    notifyListeners();
  }

  void addType(RoundTypeDef def) {
    _types.add(def);
    _enabledMap[def.id] = def.enabled;
    _save();
    notifyListeners();
  }

  void updateType(RoundTypeDef def) {
    final idx = _types.indexWhere((t) => t.id == def.id);
    if (idx >= 0) {
      _types[idx] = def;
      _enabledMap[def.id] = def.enabled;
      _save();
      notifyListeners();
    }
  }

  void removeType(String id) {
    _types.removeWhere((t) => t.id == id);
    _enabledMap.remove(id);
    _save();
    notifyListeners();
  }

  List<RoundTypeDef> _defaultTypes() {
    return [
      const RoundTypeDef(
        id: 'casual',
        title: 'Casual',
        icon: Icons.mood,
        color1: Color(0xFF7BC7FF),
        color2: Color(0xFF2979FF),
      ),
      const RoundTypeDef(
        id: 'weekly',
        title: 'Weekly',
        icon: Icons.event,
        color1: Color(0xFF4CAF50),
        color2: Color(0xFF0F9D58),
      ),
      const RoundTypeDef(
        id: 'nonPDGA',
        title: 'Non PDGA',
        icon: Icons.emoji_events,
        color1: Color(0xFFFF9800),
        color2: Color(0xFFF44336),
      ),
      const RoundTypeDef(
        id: 'pdga',
        title: 'PDGA',
        icon: Icons.insights,
        color1: kPdgaGreenC,
        color2: kPdgaBlueC,
      ),
    ];
  }
}
