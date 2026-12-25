import 'package:dgputt/models/valid_rounds_share.dart';
import 'package:dgputt/models/points_system.dart';

import 'dart:async';

import 'package:dgputt/models/league_models.dart';
import 'package:dgputt/models/season_mode.dart';
import 'package:dgputt/services/league/event_summary_mirror.dart';
import 'package:dgputt/services/league/season_service.dart';
import 'package:dgputt/services/league/league_event_service.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart';
import 'package:dgputt/models/league_event_enums.dart';
import 'package:dgputt/services/league/event_pin_service.dart';

/// Provider som håndterer aktiv liga og dens data.
class ActiveLeagueProvider extends ChangeNotifier {
  static const String standaloneSingleEventsLeagueId = '__single_events__';

  // Late, so a league can be added up without a database behind it.
  late final LeagueEventService _eventService = LeagueEventService();

  // Aktive liga-relaterte variabler
  LeagueInstance? activeLeague;

  /// The active league's events, as the short summary each one carries.
  ///
  /// What the Events tab is drawn from. Null until the first load, so a league
  /// that genuinely has no events can be told apart from one whose events have
  /// not arrived yet, and the page does not flash "No events yet" on the way
  /// in.
  List<LeagueEvent>? eventSummaries;

  /// The raw `matches` node of each event, by event id. Filled together with
  /// the full events, which leave it out, so that adding up Cornhole and
  /// bracket putts takes no further reads.
  Map<String, Object?> eventMatches = const <String, Object?>{};

  /// Whether the last attempt to load them failed.
  ///
  /// Kept apart from an empty list on purpose. This first shipped without it,
  /// and a missing database rule denied every read: the failure arrived as an
  /// empty list and every league in the app reported having no events. A load
  /// that could not happen is not the same answer as a league with nothing in
  /// it, and must not read like one.
  bool eventSummariesFailed = false;

  DatabaseReference? leagueRef;
  DatabaseReference? leaguesDataRef;
  bool isAdmin = false;

  /// Bumped every time a league is opened.
  ///
  /// Every read here is asynchronous and none of them can be cancelled, so a
  /// load started for one league can land after the player has opened
  /// another. Without this, opening A, going back, and opening B showed A's
  /// events, admin rights and logo under B's name, and the details loader
  /// built a league out of B's id and A's fields, which then aimed writes at
  /// the wrong league. Each loader captures the generation it was started
  /// with and drops its result if it is no longer the current one.
  int _loadGeneration = 0;

  /// Whether the load that captured [generation] has been superseded.
  bool _isStale(int generation) => generation != _loadGeneration;

  // Tilstandsvariabler for lasting og feil
  bool loadingLeague = false;
  bool hasError = false;
  String? errorMessage;

  /// Returns true if the active league’s competition type (or first event) is Flex.
  bool get isFlexEvent {
    final EventType? leagueType = activeLeague?.competitionType;
    // From a summary: the events themselves are no longer loaded on open.
    final EventType? eventType = eventSummaries?.isNotEmpty == true
        ? eventSummaries!.first.eventType
        : null;
    return (eventType ?? leagueType) == EventType.flex;
  }

  bool get isStandaloneSingleEventContext =>
      activeLeague?.id == standaloneSingleEventsLeagueId;

  /// Where the PIN of the active league (or standalone event) is kept.
  PinScope? get pinScope {
    final String? id = isStandaloneSingleEventContext
        ? leagueRef?.key
        : activeLeague?.id;
    if (id == null) return null;
    return isStandaloneSingleEventContext
        ? PinScope.singleEvent(id)
        : PinScope.league(id);
  }

  /// The PIN for admins to see and edit.
  Future<String> loadPinForAdmin() async {
    final PinScope? scope = pinScope;
    if (scope == null) return activeLeague?.pin ?? '';
    return const EventPinService().readForAdmin(
      scope,
      publicPin: activeLeague?.pin,
    );
  }

  // Liga-detaljer

  /// Setter aktiv liga og laster nødvendige detaljer.
  Future<void> setActiveLeague(LeagueInstance league) async {
    if (kDebugMode) {
      print('Setter aktiv liga: ${league.id}');
    }

    final int generation = ++_loadGeneration;

    loadingLeague = true;
    hasError = false;
    notifyListeners();

    activeLeague = league;
    leagueRef = FirebaseDatabase.instance
        .ref('_leagues')
        .child(activeLeague!.id!);
    leaguesDataRef = FirebaseDatabase.instance
        .ref('_leaguesData')
        .child(activeLeague!.id!);

    eventSummaries = null;
    eventSummariesFailed = false;
    _fullEventsLoad = null;

    try {
      // Together: the summaries do not depend on the league's own details.
      await Future.wait<void>(<Future<void>>[
        fetchActiveLeagueDetails(generation: generation),
        fetchEventSummaries(generation: generation),
      ]);
    } catch (error) {
      if (_isStale(generation)) return;
      hasError = true;
      errorMessage = error.toString();
    }

    // A newer league is already loading and owns these flags. Clearing
    // loadingLeague here would uncover its half-filled state.
    if (_isStale(generation)) return;

    loadingLeague = false;
    notifyListeners();
  }

  /// Loads every event of the active league in full, once.
  ///
  /// Only the Leaderboard and Your Rounds need this: they add up scores across
  /// every event, which no summary can answer. Everything else reads
  /// [eventSummaries]. Opening a league no longer pays for this, so the tabs
  /// that want it ask for it when they are opened.
  /// Every event of the active league, in full, loading them if needed.
  ///
  /// Prefer this over reading [activeLeague].events directly. The events are
  /// no longer loaded when a league opens, so that field is null until
  /// something asks; reading it without asking silently yields nothing, which
  /// is how the leaderboard shipped showing an empty table until you visited
  /// another tab and came back.
  Future<List<LeagueEvent>> fullEvents() async {
    await ensureFullEventsLoaded();
    return activeLeague?.events ?? const <LeagueEvent>[];
  }

  Future<void> ensureFullEventsLoaded() async {
    if (activeLeague?.events != null) return;
    final DatabaseReference? ref = leagueRef;
    if (ref == null) return;

    if (_fullEventsLoad != null) return _fullEventsLoad;
    final int generation = _loadGeneration;
    _fullEventsLoad = _loadFullEvents(ref, generation);
    try {
      await _fullEventsLoad;
    } finally {
      _fullEventsLoad = null;
    }
    if (_isStale(generation)) return;
    notifyListeners();
  }

  Future<void>? _fullEventsLoad;

  Future<void> _loadFullEvents(DatabaseReference ref, int generation) async {
    try {
      final DataSnapshot snapshot = await ref.child('events').get();
      if (snapshot.value is! Map || activeLeague == null) return;
      // These are the events of whichever league was open when the read
      // started. Writing them onto a league opened since would give it
      // another league's rounds and scores to add up.
      if (_isStale(generation)) return;
      final Map<dynamic, dynamic> raw = snapshot.value as Map<dynamic, dynamic>;
      eventMatches = <String, Object?>{
        for (final MapEntry<dynamic, dynamic> entry in raw.entries)
          if (entry.value case {'matches': final Object matches})
            entry.key.toString(): matches,
      };
      activeLeague!.events = <LeagueEvent>[
        for (final MapEntry<dynamic, dynamic> entry in raw.entries)
          if (entry.value is Map)
            LeagueEvent.fromJson(<String, dynamic>{
              ...Map<String, dynamic>.from(entry.value as Map),
              'id': entry.key.toString(),
            }),
      ];
    } catch (error) {
      debugPrint('Could not load full events: $error');
    }
  }

  /// Loads the active league's event summaries.
  ///
  /// Never throws, so a failure here cannot stop the league opening. It is
  /// reported through [eventSummariesFailed] instead, so the page can say so
  /// rather than showing an empty list.
  Future<void> fetchEventSummaries({int? generation}) async {
    final int token = generation ?? _loadGeneration;
    final String? leagueId = activeLeague?.id;
    if (leagueId == null || leagueId.isEmpty) {
      eventSummaries = const <LeagueEvent>[];
      eventSummariesFailed = false;
      return;
    }
    try {
      final List<LeagueEvent> loaded = await _eventService.fetchEventSummaries(
        leagueId,
      );
      if (_isStale(token)) return;
      eventSummaries = loaded;
      eventSummariesFailed = false;
    } catch (error) {
      debugPrint('Could not load event summaries for $leagueId: $error');
      if (_isStale(token)) return;
      eventSummaries = const <LeagueEvent>[];
      eventSummariesFailed = true;
    }
  }

  /// Henter detaljer om aktiv liga.
  /// The fields a league record carries, other than its events.
  ///
  /// Read by name rather than reading the league node, because that node also
  /// holds every event the league has ever run, with every roster, match and
  /// score in them. For the busiest league here that is 740KB against under a
  /// kilobyte of these, and it grows with every event the league runs.
  static const List<String> _leagueFields = <String>[
    'title',
    'pin',
    'usePin',
    'location',
    'contactEmail',
    'admins',
    'isFeatured',
    'validRoundsShare',
    'pointsSystem',
    'format',
    'competitionType',
    'divisions',
    'seasonsEnabled',
    'seasons',
    'activeSeasonId',
    'seasonMode',
    'imagePath',
  ];

  Future<void> fetchActiveLeagueDetails({int? generation}) async {
    final user = FirebaseAuth.instance.currentUser!.uid;
    // Captured, not re-read after the await. The id has to be the one these
    // fields were read from: pairing the league open now with the fields of
    // the one open when the read started produced a league whose title and
    // admins belonged to another, and aimed every later write at it.
    final DatabaseReference? ref = leagueRef;
    final String? leagueId = activeLeague?.id;
    final int token = generation ?? _loadGeneration;
    if (ref == null || leagueId == null) return;

    // All at once: sixteen small reads in one round trip.
    final List<DataSnapshot> snapshots = await Future.wait<DataSnapshot>(
      _leagueFields.map((String field) => ref.child(field).get()),
    );
    if (_isStale(token)) return;

    final Map<String, dynamic> leagueData = <String, dynamic>{};
    for (int i = 0; i < _leagueFields.length; i++) {
      final Object? value = snapshots[i].value;
      if (value != null) leagueData[_leagueFields[i]] = value;
    }

    if (leagueData.isNotEmpty) {
      activeLeague = LeagueInstance.fromJson({'id': leagueId, ...leagueData});

      isAdmin =
          (activeLeague!.admins?.contains(user) ?? false) ||
          user == 'LvbYJaD4w3Uu3hCkfDQSQMvhdcA3' ||
          user == '2D2S7JrrhrVro16Rs2pIkGP5H8G3';

      // IMPORTANT: Await here so the image is fetched before returning
      await _initializeImage(leagueId, token);
    }
  }

  /// Initialiserer liga-detajer fra aktivLiga-objektet.
  Future<void> _initializeImage(String leagueId, int generation) async {
    // Step 1: Reference the file in Firebase Storage
    final ref = FirebaseStorage.instance
        .ref()
        .child('leagues')
        .child(leagueId)
        .child('logo.jpg');
    // Step 2: Attempt to get a download URL (this will include the token)
    String imagePath;
    try {
      imagePath = await ref.getDownloadURL();
    } catch (e) {
      // If the file is missing, you could set a placeholder path
      imagePath = ''; // or a default fallback
    }
    // The slowest read of the three, so the likeliest to land on a league
    // that is no longer open and give it another league's logo.
    if (_isStale(generation) || activeLeague == null) return;
    activeLeague!.imagePath = imagePath;
    notifyListeners();
  }

  Future<void> updateLeagueFields({
    required String title,
    required String pin,
    required bool usePin,
    required ValidRoundsShare validRoundsShare,
    required PointsSystem pointsSystem,
    required String contactEmail,
    required String location,
    bool? seasonsEnabled,
    List<LeagueSeason>? seasons,
    String? activeSeasonId,
    SeasonMode? seasonMode,
    List<String>? divisions,
  }) async {
    if (leagueRef == null || leaguesDataRef == null || activeLeague == null) {
      return;
    }

    // 1) Prepare the map of updates
    Map<String, dynamic> updatedData = {
      'title': title,
      'pin': pin,
      'usePin': usePin,
      'validRoundsShare': validRoundsShare.key,
      'pointsSystem': pointsSystem.toJson(),
      'contactEmail': contactEmail,
      'location': location,
      'seasonsEnabled': ?seasonsEnabled,
      if (seasons != null) 'seasons': seasons.map((s) => s.toJson()).toList(),
      'activeSeasonId': ?activeSeasonId,
      if (seasonMode != null) 'seasonMode': seasonMode.key,
      'divisions': ?divisions,
    };

    // 2) Update Realtime Database under `_leagues/<leagueId>`
    await leagueRef!.update(updatedData);
    final PinScope? scope = pinScope;
    if (scope != null) await const EventPinService().save(scope, pin);

    // 3) Also update fields in `_leaguesData/<leagueId>` if desired.
    //    Adjust this according to which fields you actually store there.
    await leaguesDataRef!.update({
      'title': title,
      'contactEmail': contactEmail,
      'location': location,
      'seasonsEnabled': ?seasonsEnabled,
      'activeSeasonId': ?activeSeasonId,
      'divisions': ?divisions,
      // If you keep other fields in _leaguesData, add them here too
    });

    // 4) Update the local activeLeague model so the UI sees the changes immediately
    activeLeague!
      ..title = title
      ..pin = pin
      ..usePin = usePin
      ..validRoundsShare = validRoundsShare
      ..pointsSystem = pointsSystem
      ..contactEmail = contactEmail
      ..location = location
      ..seasonsEnabled = seasonsEnabled ?? activeLeague!.seasonsEnabled
      ..seasons = seasons ?? activeLeague!.seasons
      ..activeSeasonId = activeSeasonId ?? activeLeague!.activeSeasonId
      ..seasonMode = seasonMode ?? activeLeague!.seasonMode
      ..divisions = divisions ?? activeLeague!.divisions;

    await _initializeImage(activeLeague!.id!, _loadGeneration);

    // 5) Notify listeners so any consumers rebuild
    notifyListeners();
  }

  /// Saves [plan] on the active league: its seasons, its active season, the
  /// chosen [mode], and the season of every event the plan changes (a null
  /// season clears the event's).
  ///
  /// Each tag is written to the event and to its summary in the same update,
  /// since the Events list reads the summary. Written in chunks to keep each
  /// update small.
  Future<void> applyAutoSeasons(
    SeasonMode mode,
    SeasonAssignmentPlan plan,
  ) async {
    if (leagueRef == null || leaguesDataRef == null || activeLeague == null) {
      return;
    }
    final Map<String, Object?> leaguePatch = {
      'seasonsEnabled': true,
      'seasonMode': mode.key,
      'seasons': plan.seasons.map((s) => s.toJson()).toList(),
      if (plan.activeSeasonId != null) 'activeSeasonId': plan.activeSeasonId,
    };
    await leagueRef!.update(leaguePatch);
    await leaguesDataRef!.update({
      'seasonsEnabled': true,
      if (plan.activeSeasonId != null) 'activeSeasonId': plan.activeSeasonId,
    });

    final List<MapEntry<String, String?>> entries = plan.assignments.entries
        .toList();
    const int perChunk = 200;
    for (int i = 0; i < entries.length; i += perChunk) {
      final Map<String, Object?> updates = {};
      for (final MapEntry<String, String?> entry
          in entries.skip(i).take(perChunk)) {
        final String eventPath = '${leagueRef!.path}/events/${entry.key}';
        updates['$eventPath/seasonId'] = entry.value;
        final String? summaryPath = EventSummaryMirror.summaryPathFor(
          eventPath,
        );
        if (summaryPath != null) updates['$summaryPath/seasonId'] = entry.value;
      }
      await FirebaseDatabase.instance.ref().update(updates);
    }

    activeLeague!
      ..seasonsEnabled = true
      ..seasonMode = mode
      ..seasons = plan.seasons
      ..activeSeasonId = plan.activeSeasonId ?? activeLeague!.activeSeasonId;
    for (final LeagueEvent event in <LeagueEvent>[
      ...?eventSummaries,
      ...?activeLeague!.events,
    ]) {
      if (plan.assignments.containsKey(event.id)) {
        event.seasonId = plan.assignments[event.id];
      }
    }
    notifyListeners();
  }

  /// The season a new or re-dated event belongs in, for a league that keeps
  /// its seasons automatically. Adds the season to the league when it is the
  /// first event in it. Null for a manual league.
  Future<String?> autoSeasonIdFor(DateTime date) async {
    final LeagueInstance? league = activeLeague;
    if (league == null ||
        leagueRef == null ||
        league.seasonsEnabled != true ||
        !league.seasonMode.isAuto) {
      return null;
    }
    final seasons = List<LeagueSeason>.from(league.seasons ?? const []);
    final result = SeasonService.seasonFor(date, league.seasonMode, seasons);
    if (!identical(result.seasons, seasons) &&
        result.seasons.length != seasons.length) {
      await leagueRef!.update({
        'seasons': result.seasons.map((s) => s.toJson()).toList(),
      });
      league.seasons = result.seasons;
      notifyListeners();
    }
    return result.season.id;
  }

  Future<void> updateLeagueDivisions(List<String> divisions) async {
    if (leagueRef == null || leaguesDataRef == null || activeLeague == null) {
      return;
    }
    await leagueRef!.update({'divisions': divisions});
    await leaguesDataRef!.update({'divisions': divisions});
    activeLeague!.divisions = divisions;
    notifyListeners();
  }

  /// Sletter aktiv liga fra databasen OG sletter alt av filer i Storage.
  ///
  /// Returns whether the league was removed, so the caller can tell the user
  /// instead of closing a loading dialog on a delete that failed.
  Future<bool> deleteLeague() async {
    try {
      if (leagueRef == null || leaguesDataRef == null || activeLeague == null) {
        return false;
      }

      final String? leagueId = activeLeague!.id;
      if (leagueId == null) {
        return false;
      }

      // 1) Remove all data from Realtime Database
      await leagueRef!.remove();
      await leaguesDataRef!.remove();

      // The event summaries live under their own root and would otherwise
      // stay behind as rows nothing can open.
      try {
        await FirebaseDatabase.instance
            .ref('_leagueEventsData')
            .child(leagueId)
            .remove();
      } catch (e) {
        debugPrint('Could not remove league event summaries: $e');
      }

      // 2) Remove the folder (and all files inside) from Firebase Storage.
      // The league is already gone, so a Storage failure must not read as a
      // failed delete.
      try {
        await _deleteLeagueFolder(leagueId);
      } catch (e) {
        debugPrint('Could not remove league storage folder: $e');
      }

      // Local state is cleared by [clearDeletedLeague] once the league screens
      // are closed. Clearing it here rebuilt those still-open screens against
      // a null league and threw on `activeLeague!`.
      return true;
    } catch (e) {
      debugPrint('Could not delete league: $e');
      return false;
    }
  }

  /// Drops the deleted league from local state. Call after its screens have
  /// been popped. Does not notify: nothing should be left showing it.
  void clearDeletedLeague() {
    activeLeague = null;
  }

  /// Recursively deletes the folder (and all files/subfolders) at `leagues/<leagueId>`.
  Future<void> _deleteLeagueFolder(String leagueId) async {
    final folderRef = FirebaseStorage.instance
        .ref()
        .child('leagues')
        .child(leagueId);

    await _deleteAllInFolder(folderRef);
  }

  /// Helper method that lists all files/subfolders in [folderRef],
  /// deletes the files, and recurses into subfolders.
  Future<void> _deleteAllInFolder(Reference folderRef) async {
    final ListResult listResult = await folderRef.listAll();

    // Delete all the files in this folder
    for (Reference fileRef in listResult.items) {
      try {
        await fileRef.delete();
      } catch (e) {
        // Error caught but no logging/output
      }
    }

    // Recurse into subfolders
    for (Reference prefix in listResult.prefixes) {
      try {
        await _deleteAllInFolder(prefix);
      } catch (e) {
        // Error caught but no logging/output
      }
    }

    // Optionally try deleting the (now-empty) folderRef itself.
    // Some Firebase Storage implementations won't let you remove "folders"
    // because they are implicitly created by the presence of files.
    // So it's okay if this fails or is skipped.
    try {
      await folderRef.delete();
    } catch (e) {
      // If it fails because the "directory" concept doesn't exist, just ignore.
    }
  }

  /// Updates PIN settings for a standalone single event.
  Future<void> updateStandaloneEventPin({
    required bool usePin,
    required String pin,
  }) async {
    if (leagueRef == null || activeLeague == null) return;
    await leagueRef!.update({'usePin': usePin, 'pin': pin});
    final PinScope? scope = pinScope;
    if (scope != null) await const EventPinService().save(scope, pin);
    activeLeague!.usePin = usePin;
    activeLeague!.pin = pin;
    notifyListeners();
  }

  /// Legger til en administrator-bruker for ligaen.
  Future<void> addAdmin(String adminId) async {
    if (leagueRef == null) return;

    activeLeague!.admins!.add(adminId);
    await leagueRef!.child('admins').set(activeLeague!.admins);
    notifyListeners();
  }

  /// Fjerner en administrator-bruker fra ligaen.
  Future<void> removeAdmin(String adminId) async {
    if (leagueRef == null) return;

    activeLeague!.admins!.remove(adminId);
    await leagueRef!.child('admins').set(activeLeague!.admins);
    notifyListeners();
  }

  dynamic toggleLoading() {
    loadingLeague = !loadingLeague;
    notifyListeners();
  }

  /// Oppdaterer liga-data på nytt.
  Future<void> refreshLeagueData(bool withLoading) async {
    if (activeLeague != null) {
      if (withLoading) toggleLoading();
      await Future.wait<void>(<Future<void>>[
        fetchActiveLeagueDetails(),
        fetchEventSummaries(),
      ]);
      if (withLoading) toggleLoading();
    }
  }

  void setStandaloneLeagueContext({
    required String title,
    EventFormat? format,
    EventType? competitionType,
    List<String>? admins,
    List<String>? divisions,
    bool usePin = false,
    String pin = '',
    DatabaseReference? singleEventRef,
  }) {
    final String user = FirebaseAuth.instance.currentUser!.uid;
    activeLeague = LeagueInstance(
      id: standaloneSingleEventsLeagueId,
      title: title,
      format: format,
      competitionType: competitionType,
      admins: admins ?? <String>[user],
      divisions: divisions ?? const <String>[],
      usePin: usePin,
      pin: pin,
      seasonsEnabled: false,
      events: const <LeagueEvent>[],
    );
    leagueRef = singleEventRef;
    leaguesDataRef = null;
    isAdmin =
        activeLeague!.admins!.contains(user) ||
        user == 'LvbYJaD4w3Uu3hCkfDQSQMvhdcA3' ||
        user == '2D2S7JrrhrVro16Rs2pIkGP5H8G3';
    loadingLeague = false;
    hasError = false;
    errorMessage = null;
    notifyListeners();
  }

  @override
  void dispose() {
    activeLeague = null;
    super.dispose();
  }
}
