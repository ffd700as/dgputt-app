import 'dart:async';
import 'dart:math' as math;

import 'package:dgputt/models/check_in_mode.dart';
import 'package:dgputt/models/event_location.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:geolocator/geolocator.dart';

/// Decides whether a player is at the venue, for auto check-in.
///
/// Only asks for the position while the app is in use, so it needs no
/// background location. That is why auto check-in works while the app is
/// open and falls back to the Check In button otherwise.
class AutoCheckInService {
  /// How old a cached position may be and still check a player in without
  /// waiting for a fresh fix.
  static const Duration _maxCachedAge = Duration(minutes: 2);

  /// The most of a fix's reported inaccuracy that is given to the player.
  ///
  /// Indoors a fix can be off by tens of metres, which would otherwise keep a
  /// player standing at the venue outside the radius. Capped so a coarse
  /// cell-tower fix cannot check in someone a few hundred metres away.
  static const double _maxAccuracyAllowanceMeters = 50;

  /// Whether the player is within [CheckInMode.autoCheckInRadiusMeters] of
  /// [venue], or null when that cannot be told: no coordinates, location
  /// services off, permission refused, or no fix in time.
  ///
  /// Null is never "too far". The caller leaves the player to check in by
  /// hand.
  ///
  /// Prompts for permission only when [mayPrompt] is set, so a caller can
  /// ask once and then keep polling without asking again.
  Future<bool?> isAtVenue(
    EventLocation venue, {
    required bool mayPrompt,
  }) async {
    if (!venue.hasCoordinates) return null;
    try {
      if (!await Geolocator.isLocationServiceEnabled()) return null;

      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied && mayPrompt) {
        permission = await Geolocator.requestPermission();
      }
      if (permission != LocationPermission.always &&
          permission != LocationPermission.whileInUse) {
        return null;
      }

      // A recent cached position that already puts the player at the venue
      // is enough, and costs no GPS wait. One that says "far" may be stale,
      // so it never decides on its own: a fresh fix does.
      final Position? cached = await _lastKnownPosition();
      if (cached != null &&
          DateTime.now().difference(cached.timestamp) <= _maxCachedAge &&
          _isWithinRadius(cached, venue)) {
        return true;
      }

      Position? position;
      try {
        position = await Geolocator.getCurrentPosition(
          locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.high,
            timeLimit: Duration(seconds: 10),
          ),
        );
      } on TimeoutException {
        // Indoors a high-accuracy fix often does not arrive in time. The
        // cached position, whatever its age, still beats waiting for the
        // next poll with nothing.
        position = cached;
      }
      if (position == null) return null;
      return _isWithinRadius(position, venue);
    } catch (_) {
      return null;
    }
  }

  /// Checks [uid] in on a league event without loading the event, for the
  /// leagues page, which only holds the cached next event.
  ///
  /// Writes the same field as the event screen's Check In button.
  Future<void> checkInToLeagueEvent({
    required String leagueId,
    required String eventId,
    required String uid,
  }) {
    return FirebaseDatabase.instance
        .ref('_leagues')
        .child(leagueId)
        .child('events')
        .child(eventId)
        .child('_players')
        .child(uid)
        .child('checkedIn')
        .set(true);
  }

  Future<Position?> _lastKnownPosition() async {
    try {
      return await Geolocator.getLastKnownPosition();
    } catch (_) {
      return null;
    }
  }

  bool _isWithinRadius(Position position, EventLocation venue) {
    final double metres = Geolocator.distanceBetween(
      position.latitude,
      position.longitude,
      venue.lat!,
      venue.lng!,
    );
    final double allowance = math.min(
      math.max(position.accuracy, 0),
      _maxAccuracyAllowanceMeters,
    );
    return metres - allowance <= CheckInMode.autoCheckInRadiusMeters;
  }
}
