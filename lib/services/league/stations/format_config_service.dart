import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:dgputt/models/format_config.dart';
import 'package:dgputt/models/league_models.dart';
import 'package:dgputt/services/league/stations/station_guide_service.dart';
import 'package:firebase_database/firebase_database.dart';

/// Converts a FormatConfig into a flat document for Firestore.
/// Note: 'key' is the technical station id (e.g., S1),
/// 'label' is a human-friendly optional name (from labelOverride).
/// Model fields a template document writes its own way (or not at all):
/// the id and version belong to the model, the name and stations are
/// written by [formatConfigToFlatDoc] itself.
const Set<String> _flatDocOwnKeys = {'id', 'version', 'name', 'stations'};

Map<String, dynamic> formatConfigToFlatDoc({
  required String name,
  required FormatConfig config,
  String formatId = 'stations',
}) {
  final cfgJson = config.toJson();
  final rawStations = (cfgJson['stations'] as List<dynamic>? ?? const [])
      .whereType<Map<String, dynamic>>()
      .toList(growable: false);

  return <String, dynamic>{
    // Every format-wide setting the model saves (win condition and all its
    // options), so a template never drops one a newer format added.
    for (final MapEntry<String, dynamic> e in cfgJson.entries)
      if (!_flatDocOwnKeys.contains(e.key)) e.key: e.value,
    'name': name,
    'formatId': formatId,
    'stationCount': rawStations.length,
    'stations': rawStations
        .map(
          (m) => <String, dynamic>{
            if (m['key'] != null) 'key': m['key'],
            if (m['putts'] != null) 'putts': m['putts'],
            if (m['distanceIndex'] != null) 'distanceIndex': m['distanceIndex'],
            'maxDistanceIndex': ?m['maxDistanceIndex'],
            'choosesDistance': ?m['choosesDistance'],
            if (m['customDistance'] != null)
              'customDistance': m['customDistance'],
            // Persist human label under 'label' (model uses labelOverride)
            if (m['labelOverride'] != null) 'label': m['labelOverride'],
            if (m['metadata'] != null) 'metadata': m['metadata'],
            if (m['weight'] != null) 'weight': m['weight'],
            if (m['tags'] != null) 'tags': m['tags'],
            if (m['points'] != null) 'points': m['points'],
          },
        )
        .toList(growable: false),
  };
}

/// Converts a flat Firestore document into a FormatConfig.
/// Note: 'key' is the technical station id (e.g., S1),
/// 'label' is a human-friendly optional name (mapped into labelOverride).
FormatConfig formatConfigFromFlatDoc(Map<String, dynamic> data) {
  final stations = (data['stations'] as List<dynamic>? ?? const [])
      .whereType<Map<String, dynamic>>()
      .map(
        (m) => {
          // Model fields expected by FormatConfig/StationDef
          'key': m['key'],
          'putts': m['putts'],
          'distanceIndex': m['distanceIndex'],
          'maxDistanceIndex': m['maxDistanceIndex'],
          'choosesDistance': m['choosesDistance'],
          'customDistance': m['customDistance'],
          // Accept legacy 'label' or 'labelOverride', map into labelOverride
          'labelOverride': (m['label'] ?? m['labelOverride']),
          'metadata': m['metadata'],
          'weight': m['weight'],
          'tags': m['tags'],
          'points': m['points'],
        },
      )
      .toList();

  // Every format-wide setting in the document goes to the model, which
  // reads what it knows (an absent one gets its default, as on templates
  // saved before it existed) and ignores the rest (timestamps, counts).
  return FormatConfig.fromJson(<String, dynamic>{
    ...data,
    'id': null,
    'version': null,
    'name': data['name'] ?? 'Stations',
    'distanceUnit': data['distanceUnit'] ?? 'feet',
    'stations': stations,
  });
}

/// Signature for a function that validates a distance index against
/// the app's SettingsProvider list.
/// Return true when the index is valid.
typedef DistanceIndexValidator = bool Function(int index);

/// Service for validating and persisting Stations `FormatConfig` to Firestore,
/// and managing reusable templates under the global/user scopes.
class FormatConfigService {
  FormatConfigService({FirebaseFirestore? firestore})
    : _db = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;

  static const List<String> _defaultGlobalTags = <String>[
    'Elevated',
    'Uphill',
    'Downhill',
    'Marksman',
    'ChampCap',
    'Obstacle',
  ];

  CollectionReference<Map<String, dynamic>> get _globalTagsCol =>
      _db.collection('_leaguestations').doc('globalTags').collection('items');

  // ---------------------------------------------------------------------------
  // Validation
  // ---------------------------------------------------------------------------

  /// Validates the config using model rules and optional distance index guard.
  /// Returns a list of human-readable errors. Empty list means valid.
  List<String> validate(
    FormatConfig cfg, {
    DistanceIndexValidator? isDistanceIndexValid,
  }) {
    final errors = <String>[];

    // Model-level validation (bounds, presence, totals, keys, weights).
    final modelError = cfg.validate();
    if (modelError != null) errors.add(modelError);

    // Distance semantics override:
    //  - null  => custom distance (ok)
    //  - -1    => Not defined (ok)
    //  - >= 0  => standard index (ok), even if outside current Settings list
    //  - < -1  => invalid
    for (var i = 0; i < cfg.stations.length; i++) {
      final di = cfg.stations[i].distanceIndex;
      if (di != null && di < -1) {
        errors.add('Station ${i + 1}: distance index invalid (< -1).');
      }
      // If callers still want to warn when index is not in Settings, they
      // can supply isDistanceIndexValid; we only surface a *warning* here if desired.
      if (isDistanceIndexValid != null && di != null && di >= 0) {
        // Do not hard-fail; convert to a soft warning by appending a hint.
        if (!isDistanceIndexValid(di)) {
          // Commented out hard error; keep optional notice if you later surface warnings.
          // errors.add('Station ${i + 1}: distance index not in current Settings list.');
        }
      }
    }

    return errors;
  }

  // ---------------------------------------------------------------------------
  // Event persistence (UNCHANGED semantics)
  // ---------------------------------------------------------------------------

  /// Saves the station formats of the event at [eventRef]: [format] for the
  /// newest round, [roundFormats] for the rounds that play another one.
  Future<void> saveEventFormats(
    DatabaseReference eventRef, {
    required FormatConfig format,
    required Map<int, FormatConfig> roundFormats,
  }) => eventRef.update(<String, Object?>{
    'formatConfig': format.toJson(),
    'roundFormats': roundFormats.isEmpty
        ? null
        : LeagueEvent.roundFormatsToJson(roundFormats),
  });

  // ---------------------------------------------------------------------------
  // Templates storage
  //   /_leaguestations/globalTemplates/items/{templateId}
  //   /_leaguestations/users/{uid}/{templateId}
  // ---------------------------------------------------------------------------

  CollectionReference<Map<String, dynamic>> get _globalCol => _db
      .collection('_leaguestations')
      .doc('globalTemplates')
      .collection('items');

  CollectionReference<Map<String, dynamic>> _userFlatCol(String uid) =>
      _db.collection('_leaguestations').doc('users').collection(uid);

  /// Load globally available station tags, always with the ones that change the
  /// station drawing. Seeds defaults if none exist.
  Future<List<String>> loadGlobalTags() async {
    var snap = await _globalTagsCol.orderBy('name').get();
    if (snap.docs.isEmpty) {
      await _seedDefaultGlobalTags();
      snap = await _globalTagsCol.orderBy('name').get();
    }
    return StationGuideService.withDrawingTags(
      snap.docs
          .map((d) => (d.data()['name'] as String?)?.trim())
          .whereType<String>()
          .where((name) => name.isNotEmpty)
          .toList(),
    );
  }

  Future<void> _seedDefaultGlobalTags() async {
    String sanitizeTagId(String value) {
      final String lower = value.toLowerCase();
      final StringBuffer out = StringBuffer();
      bool previousUnderscore = false;
      for (final int code in lower.codeUnits) {
        final bool isLetter = code >= 97 && code <= 122; // a-z
        final bool isDigit = code >= 48 && code <= 57; // 0-9
        if (isLetter || isDigit) {
          out.writeCharCode(code);
          previousUnderscore = false;
        } else if (!previousUnderscore) {
          out.write('_');
          previousUnderscore = true;
        }
      }
      final String sanitized = out.toString();
      if (sanitized.isEmpty) return '_';
      return sanitized;
    }

    final batch = _db.batch();
    for (final tag in _defaultGlobalTags) {
      final id = sanitizeTagId(tag);
      batch.set(_globalTagsCol.doc(id), {'name': tag});
    }
    await batch.commit();
  }

  /// Load globally available templates (public read).
  Future<List<FormatTemplate>> loadGlobalTemplates() async {
    final snap = await _globalCol.get();
    return snap.docs
        .map((d) => FormatTemplate.fromDoc(d, isGlobal: true))
        .toList();
  }

  /// Load templates owned by a specific user, without the practice games kept
  /// in the same place (see [isPracticeGame]).
  Future<List<FormatTemplate>> loadUserTemplates(String uid) async {
    final flatSnap = await _userFlatCol(uid).get();
    return flatSnap.docs
        .where((d) => !isPracticeGame(d.data()))
        .map((d) => FormatTemplate.fromDoc(d, isUser: true))
        .toList();
  }

  /// Convenience: load global + user templates.
  Future<List<FormatTemplate>> loadAllVisibleTemplates(String uid) async {
    final global = await loadGlobalTemplates();
    final mine = await loadUserTemplates(uid);
    return <FormatTemplate>[...global, ...mine];
  }

  /// Save (create/update) a GLOBAL template. Admins only per rules.
  Future<String> saveGlobalTemplate({
    String? templateId,
    required String name,
    required FormatConfig config,
  }) async {
    await _ensureUniqueTemplateName(
      scope: _TemplateScope.global,
      ownerId: null,
      candidateName: name,
      ignoreId: templateId,
      candidateConfig: config,
    );

    final data = formatConfigToFlatDoc(name: name, config: config);

    if (templateId == null) {
      final doc = await _globalCol.add(data);
      return doc.id;
    } else {
      await _globalCol.doc(templateId).set(data, SetOptions(merge: true));
      return templateId;
    }
  }

  /// Save (create/update) a USER template.
  Future<String> saveUserTemplate({
    required String uid,
    String? templateId,
    required String name,
    required FormatConfig config,
  }) async {
    await _ensureUniqueTemplateName(
      scope: _TemplateScope.user,
      ownerId: uid,
      candidateName: name,
      ignoreId: templateId,
      candidateConfig: config,
    );

    final data = formatConfigToFlatDoc(name: name, config: config);

    if (templateId == null) {
      final doc = await _userFlatCol(uid).add(data);
      return doc.id;
    } else {
      await _userFlatCol(uid)
          .doc(templateId)
          .set(data, SetOptions(merge: true));
      return templateId;
    }
  }

  /// Delete a GLOBAL template.
  Future<void> deleteGlobalTemplate({required String templateId}) async {
    await _globalCol.doc(templateId).delete();
  }

  /// Delete a USER template.
  Future<void> deleteUserTemplate({
    required String uid,
    required String templateId,
  }) async {
    await _userFlatCol(uid).doc(templateId).delete();
  }

  Future<void> _ensureUniqueTemplateName({
    required _TemplateScope scope,
    required String? ownerId,
    required String candidateName,
    required String? ignoreId,
    required FormatConfig candidateConfig,
  }) async {
    final String needle = candidateName.trim().toLowerCase();
    if (needle.isEmpty) {
      return;
    }

    bool conflictFound = false;

    void scan(Iterable<QueryDocumentSnapshot<Map<String, dynamic>>> docs) {
      for (final doc in docs) {
        final data = doc.data();
        if (isPracticeGame(data)) continue;
        final String otherName =
            (data['name'] as String?)?.trim().toLowerCase() ?? '';
        if (otherName.isEmpty) {
          continue;
        }

        if (ignoreId != null && doc.id == ignoreId) {
          continue;
        }

        if (otherName == needle) {
          conflictFound = true;
          return;
        }
      }
    }

    switch (scope) {
      case _TemplateScope.global:
        final snap = await _globalCol.get();
        scan(snap.docs);
        break;
      case _TemplateScope.user:
        if (ownerId == null || ownerId.isEmpty) {
          break;
        }
        final flatSnap = await _userFlatCol(ownerId).get();
        scan(flatSnap.docs);
        break;
    }

    if (conflictFound) {
      throw StateError(
        'A format named "$candidateName" already exists. Choose a different name.',
      );
    }
  }
}

/// Field on a stored format that is one of the player's own practice games.
const String practiceGameField = 'practiceGame';

/// Whether a stored format is a practice game. Those have nothing to do with
/// the formats station events are set up with: neither shows up among the
/// other, and they can have the same name.
bool isPracticeGame(Map<String, dynamic> data) =>
    data[practiceGameField] == true;

enum _TemplateScope { global, user }

/// A stored format template (global or user scope).
class FormatTemplate {
  const FormatTemplate({
    required this.id,
    required this.name,
    required this.config,
    this.updatedAt,
    this.isGlobal = false,
    this.isUser = false,
  });

  final String id;
  final String name;
  final FormatConfig config;
  final DateTime? updatedAt;
  final bool isGlobal;
  final bool isUser;

  factory FormatTemplate.fromDoc(
    DocumentSnapshot<Map<String, dynamic>> doc, {
    bool isGlobal = false,
    bool isUser = false,
  }) {
    final data = doc.data() ?? const <String, dynamic>{};
    final FormatConfig cfg;
    if (data.containsKey('stations')) {
      cfg = formatConfigFromFlatDoc(data);
    } else {
      final cfgJson = data['config'] as Map<String, dynamic>?;
      cfg = cfgJson != null
          ? FormatConfig.fromJson(cfgJson)
          : FormatConfig.empty(name: 'Empty');
    }

    final String name = (data['name'] as String?)?.trim().isNotEmpty == true
        ? (data['name'] as String).trim()
        : 'Template';

    return FormatTemplate(
      id: doc.id,
      name: name,
      config: cfg,
      updatedAt: null,
      isGlobal: isGlobal,
      isUser: isUser,
    );
  }
}
