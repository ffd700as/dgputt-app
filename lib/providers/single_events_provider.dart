import 'package:dgputt/models/single_event_models.dart';
import 'package:dgputt/services/compete/single_event_service.dart';
import 'package:dgputt/services/league/league_next_event_service.dart';

import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:material_ui/material_ui.dart';
import 'package:geolocator/geolocator.dart';

class SingleEventsProvider extends ChangeNotifier {
  final SingleEventService singleEventService = SingleEventService();
  late final StreamSubscription<User?> _authSubscription;
  bool _isFetching = false;

  /// Guards the location fetch, which outlives the load it was started from.
  bool _disposed = false;

  /// How long a loaded directory counts as fresh.
  ///
  /// Compete is torn down and rebuilt on every bottom-nav tap, so without
  /// this every visit re-downloaded the whole directory. Refresh passes
  /// `force: true` to reload regardless.
  static const Duration _directoryTtl = Duration(minutes: 5);

  /// When the directory last loaded successfully, or null if it never has.
  DateTime? _loadedAt;

  bool get _isDirectoryFresh {
    final DateTime? loadedAt = _loadedAt;
    if (loadedAt == null) return false;
    return DateTime.now().difference(loadedAt) < _directoryTtl;
  }

  bool isLoading = true;
  bool hasError = false;
  String? errorMessage;

  List<String> favouriteEventIds = <String>[];
  List<SingleEventInstance> events = <SingleEventInstance>[];

  String _searchTerm = '';
  String get searchTerm => _searchTerm;

  double? _userLat;
  double? _userLng;
  bool _isLoadingLocation = false;
  bool _locationPermissionDeniedForever = false;
  String? _locationFetchError;

  bool get hasUserLocation => _userLat != null && _userLng != null;
  bool get isLoadingLocation => _isLoadingLocation;
  bool get locationPermissionDeniedForever => _locationPermissionDeniedForever;
  String? get locationFetchError => _locationFetchError;

  List<SingleEventInstance> get filteredEvents {
    final List<SingleEventInstance> filtered = events.where((event) {
      final String title = event.title?.toLowerCase() ?? '';
      return title.contains(_searchTerm);
    }).toList();

    filtered.sort((a, b) {
      final DateTime aDate =
          a.listDate() ?? DateTime.fromMillisecondsSinceEpoch(0);
      final DateTime bDate =
          b.listDate() ?? DateTime.fromMillisecondsSinceEpoch(0);
      return aDate.compareTo(bDate);
    });

    return filtered;
  }

  List<SingleEventInstance> get nearbyEvents {
    final nearby = filteredEvents
        .where((e) => !e.isOnline && _isUpcomingOrFollowed(e))
        .toList();

    if (_userLat != null && _userLng != null) {
      nearby.sort((a, b) {
        final aDist = distanceToEvent(a);
        final bDist = distanceToEvent(b);
        if (aDist == null && bDist == null) {
          return (a.listDate() ?? DateTime(0)).compareTo(
            b.listDate() ?? DateTime(0),
          );
        }
        if (aDist == null) return 1;
        if (bDist == null) return -1;
        return aDist.compareTo(bDist);
      });
    }

    return nearby;
  }

  List<SingleEventInstance> get onlineEvents {
    final online = filteredEvents
        .where((e) => e.isOnline && _isUpcomingOrFollowed(e))
        .toList();
    online.sort((a, b) => (b.playerCount ?? 0).compareTo(a.playerCount ?? 0));
    return online;
  }

  /// Events that have already happened and are not followed.
  ///
  /// Kept out of [nearbyEvents] and [onlineEvents] - nobody is looking for an
  /// event they can no longer join - but not lost: the search screen lists
  /// them in their own collapsed section instead of dropping them silently.
  List<SingleEventInstance> get pastEvents {
    final List<SingleEventInstance> past = filteredEvents
        .where((e) => !favouriteEventIds.contains(e.id) && !_isUpcoming(e))
        .toList();

    past.sort((a, b) {
      final DateTime aDate =
          a.listDate() ?? DateTime.fromMillisecondsSinceEpoch(0);
      final DateTime bDate =
          b.listDate() ?? DateTime.fromMillisecondsSinceEpoch(0);
      return bDate.compareTo(aDate); // most recently held first
    });
    return past;
  }

  bool _isUpcoming(SingleEventInstance event) {
    final DateTime? date = event.listDate();
    return date != null &&
        LeagueNextEventService.isUpcoming(date, DateTime.now());
  }

  /// A followed event is worth seeing in Nearby/Online even once it has
  /// passed - it is why the player followed it in the first place - so only
  /// an unfollowed past event is held back for [pastEvents].
  bool _isUpcomingOrFollowed(SingleEventInstance event) {
    return favouriteEventIds.contains(event.id) || _isUpcoming(event);
  }

  /// Returns distance in meters from user to event, or null if unavailable.
  ///
  /// Online events have no venue, so no distance applies - even when stale
  /// coordinates are still stored on them.
  double? distanceToEvent(SingleEventInstance event) {
    if (event.isOnline) return null;
    if (_userLat == null || _userLng == null) return null;
    final data = event.locationData;
    if (data?.hasCoordinates != true) return null;
    return Geolocator.distanceBetween(
      _userLat!,
      _userLng!,
      data!.lat!,
      data.lng!,
    );
  }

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
        final pos = await Geolocator.getCurrentPosition(
          locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.high,
            timeLimit: Duration(seconds: 10),
          ),
        );
        _userLat = pos.latitude;
        _userLng = pos.longitude;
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

  /// Picks up the player's location without holding the list up, and shows
  /// distances once it arrives.
  Future<void> _refreshLocation() async {
    await _silentFetchLocation();
    if (_disposed || !hasUserLocation) return;
    notifyListeners();
  }

  Future<void> _silentFetchLocation() async {
    try {
      final permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.always ||
          permission == LocationPermission.whileInUse) {
        final pos = await Geolocator.getCurrentPosition(
          locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.high,
            timeLimit: Duration(seconds: 5),
          ),
        );
        _locationPermissionDeniedForever = false;
        _userLat = pos.latitude;
        _userLng = pos.longitude;
      }
    } catch (_) {}
  }

  SingleEventsProvider() {
    _authSubscription = FirebaseAuth.instance.authStateChanges().listen((user) {
      if (user == null) {
        resetData();
      } else {
        // Forced: whoever just signed in must never be shown a directory, or
        // a favourites list, left over from the previous account.
        initEvents(force: true);
      }
    });
  }

  @override
  void dispose() {
    _disposed = true;
    _authSubscription.cancel();
    super.dispose();
  }

  /// Loads the directory, unless a recent load is still fresh.
  ///
  /// [force] skips the freshness check, for the explicit Refresh action and
  /// for retrying after a failed load.
  Future<void> initEvents({bool force = false}) async {
    if (FirebaseAuth.instance.currentUser == null || _isFetching) return;
    if (!force && _isDirectoryFresh) return;

    final bool shouldNotifyLoading = !isLoading;
    _isFetching = true;
    isLoading = true;
    hasError = false;
    errorMessage = null;
    if (shouldNotifyLoading) {
      notifyListeners();
    }

    try {
      // Started, not awaited. Where the player is affects only the Nearby
      // section's ordering and the distance on each row, so the list does not
      // depend on it. Awaiting a high-accuracy GPS fix first held the whole
      // tab on a spinner for as long as the fix took, ahead of a download of
      // a few kilobytes. Nearby renders its no-location state meanwhile and
      // fills in when the fix lands.
      unawaited(_refreshLocation());

      // Together: neither read depends on the other.
      final List<Object> loaded = await Future.wait<Object>(<Future<Object>>[
        singleEventService.fetchAndReturnEvents(),
        singleEventService.fetchAndReturnFavouriteEventIds(),
      ]);
      events = loaded[0] as List<SingleEventInstance>;
      favouriteEventIds = loaded[1] as List<String>;
      favouriteEventIds.retainWhere(
        (id) => events.any((event) => event.id == id),
      );
      // Only a load that finished counts as fresh, so a failure is retried on
      // the next visit rather than cached.
      _loadedAt = DateTime.now();
    } catch (error) {
      hasError = true;
      errorMessage = error.toString();
    } finally {
      _isFetching = false;
    }

    isLoading = false;
    notifyListeners();
  }

  Future<void> updateFeatured(SingleEventInstance event) async {
    final int index = events.indexWhere(
      (candidate) => candidate.id == event.id,
    );
    if (index == -1) return;
    final SingleEventInstance previousEvent = events[index].copyWith();
    events[index] = event.copyWith();
    notifyListeners();
    try {
      await singleEventService.updateFeatured(event);
    } catch (error) {
      events[index] = previousEvent;
      hasError = true;
      errorMessage = error.toString();
      notifyListeners();
      rethrow;
    }
  }

  Future<void> addFavouriteEvent(String eventId) async {
    if (favouriteEventIds.contains(eventId)) return;
    favouriteEventIds.add(eventId);
    notifyListeners();
    try {
      await singleEventService.starEvent(eventId);
    } catch (error) {
      favouriteEventIds.remove(eventId);
      hasError = true;
      errorMessage = error.toString();
      notifyListeners();
      rethrow;
    }
  }

  Future<void> removeFavouriteEvent(String eventId) async {
    if (!favouriteEventIds.contains(eventId)) return;
    favouriteEventIds.remove(eventId);
    notifyListeners();
    try {
      await singleEventService.unstarEvent(eventId);
    } catch (error) {
      favouriteEventIds.add(eventId);
      hasError = true;
      errorMessage = error.toString();
      notifyListeners();
      rethrow;
    }
  }

  void setSearchTerm(String value) {
    _searchTerm = value.toLowerCase();
    notifyListeners();
  }

  void resetData() {
    _isFetching = false;
    _loadedAt = null;
    events.clear();
    favouriteEventIds.clear();
    _searchTerm = '';
    _userLat = null;
    _userLng = null;
    _locationPermissionDeniedForever = false;
    isLoading = false;
    hasError = false;
    errorMessage = null;
    notifyListeners();
  }
}
