import 'package:dgputt/models/league_models.dart';
import 'package:dgputt/models/single_event_models.dart';
import 'package:dgputt/services/league/league_next_event_service.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/foundation.dart';

/// Service-klasse for henting og oppdatering av liga-data i Firebase.
class LeagueService {
  final DatabaseReference leaguesRef = FirebaseDatabase.instance.ref(
    '_leagues',
  );
  final DatabaseReference leaguesDataRef = FirebaseDatabase.instance.ref(
    '_leaguesData',
  );

  // Referanse til den påloggede brukerens data
  DatabaseReference get userRef => FirebaseDatabase.instance
      .ref('_users')
      .child(FirebaseAuth.instance.currentUser!.uid);

  /// Henter alle ligaer og legger dem i listen som sendes inn.
  ///
  /// [nextEvents] fylles med hver ligas hurtigbufrede neste event
  /// (`_leaguesData/{leagueId}/nextEvent`) når den sendes inn, slik at
  /// kommende events kan vises uten et ekstra kall.
  ///
  /// [nextEventCheckedAt] fylles med dagen hurtigbufferet sist ble kontrollert
  /// mot ligaens events, slik at [LeagueNextEventService.needsRecompute] kan
  /// avgjøre hvilke som må regnes ut på nytt.
  Future<List<LeagueInstance>> fetchAndReturnLeagues(
    List<LeagueInstance> leagues, {
    Map<String, SingleEventInstance>? nextEvents,
    Map<String, DateTime>? nextEventCheckedAt,
  }) async {
    DataSnapshot snapshot = await leaguesDataRef.get();
    if (snapshot.value != null) {
      Map<dynamic, dynamic> leaguesData =
          snapshot.value as Map<dynamic, dynamic>;

      leaguesData.forEach((key, value) {
        try {
          if (value is Map) {
            Map<String, dynamic> leagueMap = Map<String, dynamic>.from(value);
            leagueMap['id'] = key; // Legg til id for ligaen
            leagues.add(LeagueInstance.fromJson(leagueMap));

            if (nextEvents != null && leagueMap['nextEvent'] is Map) {
              final Map<String, dynamic> nextEventMap =
                  Map<String, dynamic>.from(leagueMap['nextEvent'] as Map);
              nextEvents[key.toString()] = SingleEventInstance.fromJson(
                nextEventMap,
              );
            }

            if (nextEventCheckedAt != null) {
              final DateTime? checked = DateTime.tryParse(
                leagueMap[LeagueNextEventService.nextEventCheckedAtKey]
                        ?.toString() ??
                    '',
              );
              if (checked != null) {
                nextEventCheckedAt[key.toString()] = checked;
              }
            }
          }
        } catch (e) {
          if (kDebugMode) {
            print('Feil ved behandling av liga med nøkkel $key: $e');
          }
        }
      });
    }
    return leagues;
  }

  /// Henter én ligas hurtigbufrede neste event.
  Future<SingleEventInstance?> fetchAndReturnNextEvent(String leagueId) async {
    final DataSnapshot snapshot = await leaguesDataRef
        .child(leagueId)
        .child('nextEvent')
        .get();
    if (snapshot.value is! Map) return null;
    return SingleEventInstance.fromJson(
      Map<String, dynamic>.from(snapshot.value as Map),
    );
  }

  /// The country on the signed-in player's profile, set last time this read
  /// ran, or null when they have not chosen one.
  ///
  /// Filled by [fetchAndReturnFavouriteLeagueIds], which already downloads
  /// the whole user record. Ranking leagues by country therefore costs
  /// nothing extra; it just stops throwing away a field that was already in
  /// hand.
  String? lastReadCountry;

  /// Henter favorittliga-IDer for den påloggede brukeren.
  Future<List<String>> fetchAndReturnFavouriteLeagueIds(
    List<String> favouriteLeagueIds,
  ) async {
    DataSnapshot snapshot = await userRef.get();
    if (snapshot.value != null) {
      Map<dynamic, dynamic> userData = snapshot.value as Map<dynamic, dynamic>;
      final Object? country = userData['country'];
      lastReadCountry = country is String && country.trim().isNotEmpty
          ? country.trim()
          : null;
      if (userData.containsKey('favouriteLeagues')) {
        Map<dynamic, dynamic> favouriteLeaguesMap =
            userData['favouriteLeagues'];
        for (var key in favouriteLeaguesMap.keys) {
          favouriteLeagueIds.add(key.toString());
        }
      }
    }
    return favouriteLeagueIds;
  }

  /// Oppretter en ny liga i databasen.
  Future<String> createLeague(LeagueInstance newLeague) async {
    String leagueId = leaguesRef.push().key!;
    await leaguesRef.child(leagueId).set(newLeague.toJson());
    await leaguesDataRef.child(leagueId).set({
      'title': newLeague.title,
      'location': newLeague.location,
      'contactEmail': newLeague.contactEmail,
      'seasonsEnabled': newLeague.seasonsEnabled ?? false,
      'activeSeasonId': newLeague.activeSeasonId,
      if (newLeague.divisions != null)
        'divisions': List<String>.from(newLeague.divisions!),
    });
    return leagueId;
  }

  /// Sletter en liga.
  Future<void> deleteLeague(String leagueId) async {
    await leaguesRef.child(leagueId).remove();
    await leaguesDataRef.child(leagueId).remove();
  }

  /// Marker en liga som favoritt.
  /// Skriver til både brukerens favoritter og invertert indeks for effektiv oppslag.
  /// Setter også standard varslingsinnstillinger (alle på).
  Future<void> starLeague(String leagueId) async {
    final userId = FirebaseAuth.instance.currentUser!.uid;

    // Lagre under brukerens favoritter (eksisterende struktur)
    await userRef.child('favouriteLeagues').update({leagueId: leagueId});

    // Lagre i invertert indeks med standard varslingsinnstillinger
    await FirebaseDatabase.instance
        .ref('_leagueFavorites')
        .child(leagueId)
        .child(userId)
        .set(defaultFollowNotifications);
  }

  /// Default notification settings a new follow starts with.
  static const Map<String, Object?> defaultFollowNotifications =
      <String, Object?>{
        'newEvent': true,
        'checkInReminder': true,
        'groupsReady': true,
        'newRound': true,
      };

  /// Follow [leagueId] on behalf of [userId], for a player registering or
  /// being registered for one of its events.
  ///
  /// Create-only by design and by rule: it never overwrites a follow that
  /// already exists, so it cannot reset someone's notification choices, and
  /// it can never unfollow. A player who has muted a league stays muted.
  ///
  /// Following for someone else is what a TD adding a player needs, and the
  /// rules allow it only to the league's own admins. Anyone else writing
  /// another player's favourites is refused, so the failure is swallowed by
  /// the caller rather than breaking the registration.
  Future<void> followLeagueForUser({
    required String leagueId,
    required String userId,
  }) async {
    if (leagueId.isEmpty || userId.isEmpty) return;

    final DatabaseReference favouriteRef = FirebaseDatabase.instance
        .ref('_leagueFavorites')
        .child(leagueId)
        .child(userId);
    final DataSnapshot existing = await favouriteRef.get();
    if (existing.exists) return;

    await favouriteRef.set(defaultFollowNotifications);
    await FirebaseDatabase.instance
        .ref('_users')
        .child(userId)
        .child('favouriteLeagues')
        .child(leagueId)
        .set(leagueId);
  }

  /// Fjern en liga fra favorittene.
  /// Fjerner fra både brukerens favoritter og invertert indeks.
  Future<void> unstarLeague(String leagueId) async {
    final userId = FirebaseAuth.instance.currentUser!.uid;

    // Fjern fra brukerens favoritter
    await userRef.child('favouriteLeagues').child(leagueId).remove();

    // Fjern fra invertert indeks
    await FirebaseDatabase.instance
        .ref('_leagueFavorites')
        .child(leagueId)
        .child(userId)
        .remove();
  }

  /// Update isFeatured
  Future<void> updateFeatured(LeagueInstance league) async {
    await leaguesDataRef.child(league.id!).update({
      'isFeatured': league.isFeatured, // inkluderer isFeatured
    });
  }
}
