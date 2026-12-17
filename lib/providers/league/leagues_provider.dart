import 'dart:async';
import 'dart:io';

import 'package:dgputt/models/check_in_mode.dart';
import 'package:dgputt/models/event_location.dart';
import 'package:dgputt/models/league_models.dart';
import 'package:dgputt/models/leagues_enums.dart';
import 'package:dgputt/models/single_event_models.dart';
import 'package:dgputt/services/league/auto_check_in_service.dart';
import 'package:dgputt/services/league/league_activity_service.dart';
import 'package:dgputt/services/league/league_next_event_service.dart';
import 'package:dgputt/services/league/league_service.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart';
import 'package:dgputt/utils/upcoming_event_action.dart';
import 'package:geolocator/geolocator.dart';
import 'package:image/image.dart' as img;
import 'package:dgputt/services/league/event_pin_service.dart';

class LeaguesProvider extends ChangeNotifier {
  final LeagueService leagueService = LeagueService();

  bool isLoading = true;
  bool hasError = false;
  String? errorMessage;

  List<String> favouriteLeagueIds = [];
  List<LeagueInstance> leagues = [];

  /// Cached next event per league, keyed by league id, as stored in
  /// `_leaguesData/{leagueId}/nextEvent`.
  Map<String, SingleEventInstance> nextEventsByLeagueId = {};

  /// The signed-in user's registration on each cached next event, keyed by
  /// league id. A missing entry means not registered.
  final Map<String, UpcomingEventRegistration> _registrationByLeagueId = {};

  /// When each league's cached event was last checked against its events, as
  /// stored in `_leaguesData/{leagueId}/nextEventCheckedAt`.
  final Map<String, DateTime> _nextEventCheckedAt = <String, DateTime>{};

  final LeagueNextEventService _nextEventService = LeagueNextEventService();

  /// The next event of every followed league that has not happened yet,
  /// soonest first.
  ///
  /// Events count as upcoming for the whole day they are held on, matching
  /// [LeagueNextEventService.isUpcoming].
  List<UpcomingLeagueEvent> get upcomingFollowedEvents {
    final DateTime now = DateTime.now();
    final List<LeagueInstance> allLeagues = leagues;
    final List<UpcomingLeagueEvent> upcoming = [];

    for (final String leagueId in favouriteLeagueIds) {
      final SingleEventInstance? event = nextEventsByLeagueId[leagueId];
      final DateTime? date = event?.listDate();
      if (event == null ||
          date == null ||
          !LeagueNextEventService.isUpcoming(date, now)) {
        continue;
      }

      final int leagueIndex = allLeagues.indexWhere((l) => l.id == leagueId);
      if (leagueIndex == -1) continue;

      final UpcomingEventRegistration? registration =
          _registrationByLeagueId[leagueId];
      upcoming.add(
        UpcomingLeagueEvent(
          league: allLeagues[leagueIndex],
          event: event,
          date: date,
          registered: registration != null,
          checkedIn: registration?.checkedIn ?? false,
        ),
      );
    }

    upcoming.sort((a, b) => a.date.compareTo(b.date));
    return upcoming;
  }

  String _searchTerm = '';
  String get searchTerm => _searchTerm;

  /// Newest first by default, which only affects Other Leagues: everything
  /// running is lifted into Active Leagues above it and ordered by distance.
  /// What is left is the long tail, where a league created last month is a
  /// better guess at what someone is looking for than one starting with A.
  SortOption _sortOption = SortOption.creationNewest;
  SortOption get sortOption => _sortOption;

  String? _selectedLocation;
  String? get selectedLocation => _selectedLocation;

  /// The country on the player's profile, used to rank leagues we cannot
  /// measure a distance to. Read for free out of the user record that
  /// [LeagueService.fetchAndReturnFavouriteLeagueIds] already downloads.
  String? _playerCountry;

  double? _userLat;
  double? _userLng;
  bool _isLoadingLocation = false;
  bool _locationPermissionDeniedForever = false;
  String? _locationFetchError;

  bool get hasUserLocation => _userLat != null && _userLng != null;
  bool get isLoadingLocation => _isLoadingLocation;
  bool get locationPermissionDeniedForever => _locationPermissionDeniedForever;
  String? get locationFetchError => _locationFetchError;

  /// Guards a location fetch that can outlive the screen that asked for it.
  bool _disposed = false;

  @override
  void dispose() {
    _disposed = true;
    stopAutoCheckIn();
    super.dispose();
  }

  List<LeagueInstance> get filteredLeagues {
    List<LeagueInstance> filtered = leagues.where((league) {
      return league.title!.toLowerCase().contains(_searchTerm);
    }).toList();

    if (_selectedLocation != null && _selectedLocation!.isNotEmpty) {
      filtered = filtered
          .where((league) => league.location == _selectedLocation)
          .toList();
    }

    // Apply sorting
    filtered.sort((a, b) {
      switch (_sortOption) {
        case SortOption.titleA:
          return a.title!.toLowerCase().compareTo(b.title!.toLowerCase());
        case SortOption.titleZ:
          return b.title!.toLowerCase().compareTo(a.title!.toLowerCase());
        case SortOption.location:
          if (a.location!.isEmpty && b.location!.isEmpty) return 0;
          if (a.location!.isEmpty) return 1;
          if (b.location!.isEmpty) return -1;
          return a.location!.toLowerCase().compareTo(b.location!.toLowerCase());
        case SortOption.creationOldest:
          return a.id!.compareTo(b.id!);
        case SortOption.creationNewest:
          return b.id!.compareTo(a.id!);
      }
    });

    return filtered;
  }

  /// The leagues that are running: one with an event still to come, or one
  /// that held an event inside [LeagueActivityService.activeWindow].
  ///
  /// Nearest first, by the bands [LeagueActivityService.sortByDistance]
  /// explains. Answered entirely from the cached event each league already
  /// carries, so searching costs no reads.
  List<RankedLeague> get activeLeagues {
    final DateTime now = DateTime.now();
    final List<RankedLeague> ranked = <RankedLeague>[];

    for (final LeagueInstance league in filteredLeagues) {
      final SingleEventInstance? event = nextEventsByLeagueId[league.id];
      final DateTime? date = event?.listDate();
      if (event == null || !LeagueActivityService.isActive(date, now)) {
        continue;
      }

      ranked.add(
        RankedLeague(
          league: league,
          event: event,
          date: date!,
          distanceMeters: distanceToEvent(event),
          inPlayerCountry:
              _playerCountry != null && league.location == _playerCountry,
        ),
      );
    }

    return LeagueActivityService.sortByDistance(ranked);
  }

  /// The rest of the leagues, in whatever order the sort and
  /// country dropdowns ask for.
  ///
  /// Kept disjoint from [activeLeagues] so the same league is never listed
  /// twice, and so the count under each heading is honest.
  List<LeagueInstance> get dormantLeagues {
    final DateTime now = DateTime.now();
    return filteredLeagues.where((league) {
      final SingleEventInstance? event = nextEventsByLeagueId[league.id];
      return !LeagueActivityService.isActive(event?.listDate(), now);
    }).toList();
  }

  /// Asks for the player's position, prompting for permission if needed.
  ///
  /// Driven by the button on the search page, so it reports what went wrong
  /// rather than failing quietly the way [_refreshLocation] does.
  Future<void> fetchUserLocation() async {
    if (_isLoadingLocation) return;
    _isLoadingLocation = true;
    _locationFetchError = null;
    notifyListeners();

    try {
      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.deniedForever) {
        _locationPermissionDeniedForever = true;
      } else if (permission == LocationPermission.always ||
          permission == LocationPermission.whileInUse) {
        _locationPermissionDeniedForever = false;
        final Position position = await Geolocator.getCurrentPosition(
          locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.high,
            timeLimit: Duration(seconds: 10),
          ),
        );
        _userLat = position.latitude;
        _userLng = position.longitude;
      }
    } on LocationServiceDisabledException {
      _locationFetchError =
          'Location services are disabled. Enable them in Settings.';
    } on TimeoutException {
      _locationFetchError = 'Location timed out. Try again.';
    } catch (_) {
      _locationFetchError = 'Could not get your location. Try again.';
    }

    _isLoadingLocation = false;
    notifyListeners();
  }

  /// Picks up an already-granted position without holding the list up, and
  /// never prompts.
  ///
  /// Distance only reorders a list that is already on screen, so the leagues
  /// page must not wait on a GPS fix to draw. Leagues we cannot measure fall
  /// back to their country until the fix lands.
  Future<void> _refreshLocation() async {
    try {
      final LocationPermission permission = await Geolocator.checkPermission();
      if (permission != LocationPermission.always &&
          permission != LocationPermission.whileInUse) {
        return;
      }
      final Position position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 5),
        ),
      );
      _locationPermissionDeniedForever = false;
      _userLat = position.latitude;
      _userLng = position.longitude;
    } catch (_) {
      return;
    }

    if (_disposed) return;
    notifyListeners();
  }

  /// Metres from the player to [event], or null when either end is unknown.
  double? distanceToEvent(SingleEventInstance event) {
    final double? lat = _userLat;
    final double? lng = _userLng;
    if (lat == null || lng == null) return null;
    final EventLocation? location = event.locationData;
    if (location?.hasCoordinates != true) return null;
    return Geolocator.distanceBetween(lat, lng, location!.lat!, location.lng!);
  }

  LeaguesProvider() {
    FirebaseAuth.instance.authStateChanges().listen((User? user) {
      if (user == null) {
        _clearLocation();
        resetData();
      } else {
        initLeagues();
      }
    });
  }

  Future<void> initLeagues() async {
    resetData();
    if (FirebaseAuth.instance.currentUser == null) return;

    isLoading = true;
    hasError = false;
    _searchTerm = '';
    notifyListeners();

    try {
      // Started, not awaited. Where the player is only reorders the active
      // leagues, so the list must not sit behind a GPS fix to appear.
      unawaited(_refreshLocation());

      await leagueService.fetchAndReturnLeagues(
        leagues,
        nextEvents: nextEventsByLeagueId,
        nextEventCheckedAt: _nextEventCheckedAt,
      );
      await leagueService.fetchAndReturnFavouriteLeagueIds(favouriteLeagueIds);
      _playerCountry = leagueService.lastReadCountry;

      // Filter out favorite leagues that no longer exist
      favouriteLeagueIds.retainWhere(
        (id) => leagues.any((league) => league.id == id),
      );

      await _loadUpcomingRegistrations();
    } catch (error) {
      hasError = true;
      errorMessage = error.toString();
    }

    isLoading = false;
    notifyListeners();

    // After the list is on screen. Recomputing is reads and writes against
    // leagues whose cached event has gone by, and the rest of the page does
    // not depend on it, so it must not hold the leagues page on a spinner.
    unawaited(refreshStaleNextEvents());
  }

  /// Recomputes the cached event of every followed league whose cached one has
  /// already been and gone.
  ///
  /// The cache is only ever written forward, as events are created and edited.
  /// Nothing runs when a day rolls over, so a league whose event was yesterday
  /// kept pointing at yesterday: Upcoming filtered it out and the round next
  /// week never appeared. Opening the app is what notices now.
  ///
  /// Followed leagues only, and at most once a day each, so the cost is a
  /// couple of small reads for the leagues the player actually watches rather
  /// than a sweep of all three hundred.
  Future<void> refreshStaleNextEvents() async {
    if (FirebaseAuth.instance.currentUser == null) return;
    final DateTime now = DateTime.now();

    final List<String> stale = <String>[
      for (final String leagueId in favouriteLeagueIds)
        if (LeagueNextEventService.needsRecompute(
          cachedDate: nextEventsByLeagueId[leagueId]?.listDate(),
          checkedAt: _nextEventCheckedAt[leagueId],
          now: now,
        ))
          leagueId,
    ];
    if (stale.isEmpty) return;

    await Future.wait(
      stale.map((String leagueId) async {
        try {
          await _nextEventService.refreshNextEvent(leagueId);
          _nextEventCheckedAt[leagueId] = now;
          // Re-reads the cache this just wrote, and the registration on
          // whatever event it now points at.
          await refreshNextEvent(leagueId);
        } catch (error) {
          debugPrint('Could not refresh next event for $leagueId: $error');
        }
      }),
    );
  }

  /// Loads the user's registration on every followed league's next event.
  ///
  /// One small read per league, run together, so the rows know whether to
  /// offer Register or Check in.
  ///
  /// Only for events still to come. The cache also holds a league's last
  /// event once it has nothing scheduled, and there is nothing to register
  /// for on one of those, so reading them would be a read per dormant league
  /// for an answer nothing displays.
  Future<void> _loadUpcomingRegistrations() async {
    _registrationByLeagueId.clear();
    if (FirebaseAuth.instance.currentUser == null) return;

    final DateTime now = DateTime.now();
    await Future.wait(
      favouriteLeagueIds
          .where((leagueId) {
            final DateTime? date = nextEventsByLeagueId[leagueId]?.listDate();
            return date != null && LeagueNextEventService.isUpcoming(date, now);
          })
          .map(refreshUpcomingRegistration),
    );
  }

  /// Re-reads the user's registration on one league's next event, after
  /// registering or checking in from the leagues page.
  Future<void> refreshUpcomingRegistration(String leagueId) async {
    final String? uid = FirebaseAuth.instance.currentUser?.uid;
    final String? eventId = nextEventsByLeagueId[leagueId]?.id;
    if (uid == null || eventId == null) return;

    try {
      final DataSnapshot snapshot = await FirebaseDatabase.instance
          .ref('_leagues')
          .child(leagueId)
          .child('events')
          .child(eventId)
          .child('_players')
          .child(uid)
          .get();
      final Map<dynamic, dynamic>? record =
          LeagueNextEventService.playerRecordFromSnapshot(snapshot.value, uid);
      if (record != null) {
        _registrationByLeagueId[leagueId] = UpcomingEventRegistration(
          checkedIn: record['checkedIn'] == true,
        );
      } else {
        _registrationByLeagueId.remove(leagueId);
      }
    } catch (error) {
      debugPrint('Failed to read registration for league $leagueId: $error');
    }
    notifyListeners();
  }

  /// Records the outcome of registering or checking in from the leagues page,
  /// so the row's action updates without waiting on a read.
  void setUpcomingRegistration(
    String leagueId, {
    required bool registered,
    bool checkedIn = false,
  }) {
    if (registered) {
      _registrationByLeagueId[leagueId] = UpcomingEventRegistration(
        checkedIn: checkedIn,
      );
    } else {
      _registrationByLeagueId.remove(leagueId);
    }
    notifyListeners();
  }

  // --- Auto check-in from the leagues page ---

  final AutoCheckInService _autoCheckInService = AutoCheckInService();
  Timer? _autoCheckInTimer;
  bool _autoCheckInRunning = false;
  bool _autoCheckInPromptedForPermission = false;

  /// Starts checking the player in on followed events that use auto
  /// check-in, while the leagues page is showing.
  ///
  /// The event screen does the same for its own event, but only while it is
  /// open. This covers a player who waits at the venue on the leagues page.
  /// Each tick is free unless an event is due: registered, not checked in,
  /// auto check-in, window open, venue known. Only then is the position read.
  void startAutoCheckIn() {
    if (_autoCheckInTimer != null) return;
    _autoCheckInTimer = Timer.periodic(
      const Duration(seconds: 20),
      (_) => _runAutoCheckIn(),
    );
    _runAutoCheckIn();
  }

  void stopAutoCheckIn() {
    _autoCheckInTimer?.cancel();
    _autoCheckInTimer = null;
  }

  /// Followed events this player is due to be checked in on automatically.
  List<UpcomingLeagueEvent> _autoCheckInCandidates(DateTime now) {
    return upcomingFollowedEvents.where((item) {
      final SingleEventInstance event = item.event;
      return item.registered &&
          !item.checkedIn &&
          event.id != null &&
          item.league.id != null &&
          event.resolvedCheckInMode == CheckInMode.auto &&
          (event.locationData?.hasCoordinates ?? false) &&
          upcomingEventCheckInOpen(event: event, now: now);
    }).toList();
  }

  Future<void> _runAutoCheckIn() async {
    if (_autoCheckInRunning || _disposed) return;
    final String? uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;
    final List<UpcomingLeagueEvent> due = _autoCheckInCandidates(
      DateTime.now(),
    );
    if (due.isEmpty) return;

    _autoCheckInRunning = true;
    try {
      for (final UpcomingLeagueEvent item in due) {
        final bool mayPrompt = !_autoCheckInPromptedForPermission;
        _autoCheckInPromptedForPermission = true;
        final bool? atVenue = await _autoCheckInService.isAtVenue(
          item.event.locationData!,
          mayPrompt: mayPrompt,
        );
        if (_disposed || _autoCheckInTimer == null) return;
        // No position means no position for the next event either.
        if (atVenue == null) return;
        if (!atVenue) continue;

        final String leagueId = item.league.id!;
        // The row's registration is cached. Re-read it so a player who left
        // the event since is not written back onto the roster as a stub.
        await refreshUpcomingRegistration(leagueId);
        final UpcomingEventRegistration? registration =
            _registrationByLeagueId[leagueId];
        if (_disposed || registration == null || registration.checkedIn) {
          continue;
        }
        try {
          await _autoCheckInService.checkInToLeagueEvent(
            leagueId: leagueId,
            eventId: item.event.id!,
            uid: uid,
          );
          if (_disposed) return;
          setUpcomingRegistration(leagueId, registered: true, checkedIn: true);
        } catch (error) {
          debugPrint('Auto check-in failed for league $leagueId: $error');
        }
      }
    } finally {
      _autoCheckInRunning = false;
    }
  }

  /// Replaces the cached next event for one league, after its data changed.
  Future<void> refreshNextEvent(String leagueId) async {
    final SingleEventInstance? event = await leagueService
        .fetchAndReturnNextEvent(leagueId);
    if (event == null) {
      nextEventsByLeagueId.remove(leagueId);
      _registrationByLeagueId.remove(leagueId);
      notifyListeners();
      return;
    }
    nextEventsByLeagueId[leagueId] = event;
    await refreshUpcomingRegistration(leagueId);
  }

  Future<String> createAndAddLeague(LeagueInstance newLeagueData) async {
    LeagueInstance newLeague = LeagueInstance(
      title: newLeagueData.title,
      pin: newLeagueData.pin,
      location: newLeagueData.location,
      contactEmail: newLeagueData.contactEmail,
      admins: newLeagueData.admins,
      events: [],
      isFeatured: newLeagueData.isFeatured,
      seasonsEnabled: newLeagueData.seasonsEnabled,
      seasons: newLeagueData.seasons,
      activeSeasonId: newLeagueData.activeSeasonId,
      seasonMode: newLeagueData.seasonMode,
      usePin: newLeagueData.usePin,
    );

    String newLeagueId = await leagueService.createLeague(newLeague);
    // Admins read the PIN from /_pinSecrets; the copy on the league is for
    // older app versions.
    if ((newLeague.pin ?? '').trim().isNotEmpty) {
      await const EventPinService().save(
        PinScope.league(newLeagueId),
        newLeague.pin!,
      );
    }

    // Update local list
    newLeague.id = newLeagueId;
    leagues.add(newLeague);

    // Auto-follow the newly created league
    await addFavouriteLeague(newLeagueId);

    notifyListeners();
    return newLeagueId;
  }

  Future<void> updateFeatured(LeagueInstance league) async {
    try {
      // Update league in your backend
      await leagueService.updateFeatured(league);

      // Update league in local lists
      int index = leagues.indexWhere((l) => l.id == league.id);
      if (index != -1) {
        leagues[index] = league;
      }
      notifyListeners();
    } catch (error) {
      // Handle error if needed
      debugPrint("Error updating league: $error");
    }
  }

  // Upload logo to firestore storage
  Future<void> uploadLeagueLogo(String leagueId, File imageFile) async {
    try {
      // 1) Read image file into memory as bytes
      final Uint8List originalBytes = await imageFile.readAsBytes();

      // 2) Decode to an in-memory image (using `image` package)
      final img.Image? decodedImage = img.decodeImage(originalBytes);
      if (decodedImage == null) {
        throw Exception('Could not decode image');
      }

      // 3) Resize or manipulate the image
      //    (example: max width 300, preserving aspect ratio)
      final img.Image resized = img.copyResize(decodedImage, width: 300);

      // 4) Re-encode as JPG (to save space)
      final Uint8List jpgBytes = Uint8List.fromList(img.encodeJpg(resized));

      // 5) Upload to Firebase Storage
      final ref = FirebaseStorage.instance
          .ref()
          .child('leagues')
          .child(leagueId)
          .child('logo.jpg');

      // putData for in-memory bytes
      await ref.putData(
        jpgBytes,
        SettableMetadata(contentType: 'image/jpg'), // <- Set the contentType
      );
    } catch (e) {
      debugPrint('Error uploading league logo: $e');
      rethrow;
    }
  }

  Future<void> addFavouriteLeague(String leagueId) async {
    if (!favouriteLeagueIds.contains(leagueId)) {
      favouriteLeagueIds.add(leagueId);
      await leagueService.starLeague(leagueId);
      notifyListeners();
    }
  }

  Future<void> removeFavouriteLeague(String leagueId) async {
    if (favouriteLeagueIds.contains(leagueId)) {
      favouriteLeagueIds.remove(leagueId);
      await leagueService.unstarLeague(leagueId);
      notifyListeners();
    }
  }

  void setSortOption(SortOption option) {
    _sortOption = option;
    notifyListeners();
  }

  void setSelectedLocation(String? location) {
    _selectedLocation = location;
    notifyListeners();
  }

  /// Lower-cased on the way in, because every comparison against it is made
  /// against a lower-cased title. Stored verbatim, a capital letter matched
  /// nothing and the list read as "no leagues found".
  void setSearchTerm(String value) {
    _searchTerm = value.toLowerCase();
    notifyListeners();
  }

  /// Drops everything loaded for the signed-in player.
  ///
  /// Not the device's position: [initLeagues] resets before it reloads, and
  /// throwing the fix away there would drop the active leagues back to
  /// country order on every refresh until a new fix arrived. Signing out
  /// clears it, in [_clearLocation].
  void resetData() {
    leagues.clear();
    favouriteLeagueIds.clear();
    nextEventsByLeagueId.clear();
    _registrationByLeagueId.clear();
    _nextEventCheckedAt.clear();
    _playerCountry = null;
    setSearchTerm('');
    notifyListeners();
  }

  /// Forgets where the device is, on sign-out.
  void _clearLocation() {
    _userLat = null;
    _userLng = null;
    _isLoadingLocation = false;
    _locationPermissionDeniedForever = false;
    _locationFetchError = null;
  }

  void toggleLoading() {
    isLoading = !isLoading;
    notifyListeners();
  }
}

/// A followed league paired with its cached next event.
class UpcomingLeagueEvent {
  const UpcomingLeagueEvent({
    required this.league,
    required this.event,
    required this.date,
    this.registered = false,
    this.checkedIn = false,
  });

  final LeagueInstance league;
  final SingleEventInstance event;
  final DateTime date;

  /// Whether the signed-in user is on the event's roster.
  final bool registered;

  /// Whether the signed-in user has checked in.
  final bool checkedIn;
}

/// The signed-in user's standing on a cached next event.
class UpcomingEventRegistration {
  const UpcomingEventRegistration({required this.checkedIn});

  final bool checkedIn;
}
