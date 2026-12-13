import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:dgputt/models/format_config.dart';
import 'package:dgputt/models/league_models.dart';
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

/// Signature for a function that can determine if any scores
/// have been saved for an event. Return true if scores exist.
typedef HasScoresCheck =
    Future<bool> Function(
      FirebaseFirestore db,
      String leagueId,
      String eventId,
    );

/// Service for validating and persisting Stations `FormatConfig` to Firestore,
/// and managing reusable templates under the global/user scopes.
class FormatConfigService {
  FormatConfigService({
    FirebaseFirestore? firestore,
    FirebaseDatabase? realtimeDb,
  }) : _db = firestore ?? FirebaseFirestore.instance,
       _rt = realtimeDb ?? FirebaseDatabase.instance;

  final FirebaseFirestore _db;
  final FirebaseDatabase _rt;

  static const List<String> _defaultGlobalTags = <String>[
    'Elevated',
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

  /// Save Stations format to an event document. This will refuse to write
  /// if scores exist unless [allowStructuralOverride] is true.
  Future<void> saveEventConfig({
    required String leagueId,
    required String eventId,
    required FormatConfig config,
    HasScoresCheck? hasScoresCheck,
    bool allowStructuralOverride = false,
    Map<int, FormatConfig>? roundFormats,
  }) async {
    // Guard: block saving if any scores exist (unless explicitly allowed).
    // A per-round change passes a check for the newest round only.
    if (!allowStructuralOverride) {
      final bool hasScores = await _hasScores(
        leagueId: leagueId,
        eventId: eventId,
        hasScoresCheck: hasScoresCheck,
      );
      if (hasScores) {
        throw StateError(
          'Stations structure is locked after scoring begins. '
          'Use an explicit override that resets scores if you really need to.',
        );
      }
    }

    // Update Realtime Database (source of truth for events)
    final DatabaseReference rtdbEventRef = _rt
        .ref('_leagues')
        .child(leagueId)
        .child('events')
        .child(eventId);
    await rtdbEventRef.update({
      'format': 'stations',
      'formatConfig': config.toJson(),
      // Formats of earlier rounds that play other stations: an empty map
      // clears them, null leaves them as they are.
      if (roundFormats != null)
        'roundFormats': roundFormats.isEmpty
            ? null
            : LeagueEvent.roundFormatsToJson(roundFormats),
    });
  }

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

  /// Load globally available station tags. Seeds defaults if none exist.
  Future<List<String>> loadGlobalTags() async {
    final snap = await _globalTagsCol.orderBy('name').get();
    if (snap.docs.isEmpty) {
      await _seedDefaultGlobalTags();
      final seeded = await _globalTagsCol.orderBy('name').get();
      return seeded.docs
          .map((d) => (d.data()['name'] as String?)?.trim())
          .whereType<String>()
          .where((name) => name.isNotEmpty)
          .toList();
    }
    return snap.docs
        .map((d) => (d.data()['name'] as String?)?.trim())
        .whereType<String>()
        .where((name) => name.isNotEmpty)
        .toList();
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

  /// Load templates owned by a specific user.
  Future<List<FormatTemplate>> loadUserTemplates(String uid) async {
    final flatSnap = await _userFlatCol(uid).get();
    return flatSnap.docs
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
      await _userFlatCol(
        uid,
      ).doc(templateId).set(data, SetOptions(merge: true));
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

  // ---------------------------------------------------------------------------
  // Internals
  // ---------------------------------------------------------------------------

  Future<bool> _hasScores({
    required String leagueId,
    required String eventId,
    HasScoresCheck? hasScoresCheck,
  }) async {
    if (hasScoresCheck != null) {
      return hasScoresCheck(_db, leagueId, eventId);
    }

    // Default slow-path: read all players and look for any putts > 0.
    final playersSnap = await _db
        .collection('_leagues')
        .doc(leagueId)
        .collection('events')
        .doc(eventId)
        .collection('_players')
        .get();

    for (final doc in playersSnap.docs) {
      final data = doc.data();
      final rounds = data['rounds'];
      if (rounds is List) {
        for (final r in rounds) {
          if (r is Map && (r['putts'] is num) && (r['putts'] as num) > 0) {
            return true;
          }
        }
      }
    }
    return false;
  }
}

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
