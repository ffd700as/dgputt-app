import 'package:dgputt/models/league_models.dart';
import 'package:dgputt/models/profile_data.dart';
import 'package:dgputt/models/round.dart';
import 'package:dgputt/services/league/event_summary_mirror.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:dgputt/models/league_event_enums.dart';

class LeagueEventService {
  final DatabaseReference leaguesRef = FirebaseDatabase.instance.ref(
    '_leagues',
  );

  DatabaseReference get userRef => FirebaseDatabase.instance.ref('_users');

  final DatabaseReference leagueEventsDataRef = FirebaseDatabase.instance.ref(
    '_leagueEventsData',
  );

  /// Every event in a league, as the short summary each one carries.
  ///
  /// This is what the league's Events tab is built from. Reading the events
  /// themselves would mean downloading every roster, match and score the
  /// league has ever recorded: 740KB for the busiest league here, against
  /// about 9KB of summaries, and growing with every event it runs.
  ///
  /// Written by [EventSummaryMirror] as events change, and rebuilt in bulk by
  /// `tool/build_league_event_summaries.js`. An event whose summary is missing
  /// does not appear, which is what that tool reports on.
  Future<List<LeagueEvent>> fetchEventSummaries(String leagueId) async {
    if (leagueId.isEmpty) return const <LeagueEvent>[];

    final DataSnapshot snapshot = await leagueEventsDataRef
        .child(leagueId)
        .get();
    if (snapshot.value is! Map) return const <LeagueEvent>[];

    final Map<dynamic, dynamic> byId = snapshot.value as Map<dynamic, dynamic>;
    final List<LeagueEvent> events = <LeagueEvent>[];
    for (final MapEntry<dynamic, dynamic> entry in byId.entries) {
      if (entry.value is! Map) continue;
      events.add(
        LeagueEvent.fromJson(<String, dynamic>{
          ...Map<String, dynamic>.from(entry.value as Map),
          'id': entry.key.toString(),
        }),
      );
    }
    return events;
  }

  void updateDbField(DatabaseReference eventRef, String field, dynamic value) {
    eventRef.child(field).set(value);
  }

  /// A joining player's name, PDGA number and country, in one read.
  ///
  /// The three used to be fetched one after another, each pulling the same
  /// `_users/{uid}` node, so every join cost three round trips for three
  /// fields. [known] short-circuits even that, for a caller who already holds
  /// the player, such as copying a field across from another event.
  Future<({String displayName, String pdgaNumber, String country})> userProfile(
    String user, {
    LeaguePlayer? known,
  }) async {
    if (known != null) {
      return (
        displayName: (known.displayName ?? '').trim(),
        pdgaNumber: (known.pdgaNumber ?? '').trim(),
        country: (known.country ?? '').trim(),
      );
    }
    // Only the signed-in player's own login is at hand to fall back on.
    final User? login = FirebaseAuth.instance.currentUser;
    final String? loginName = login?.uid == user ? login?.displayName : null;
    try {
      final snap = await userRef.child(user).get();
      final val = snap.value;
      if (val is Map) {
        final pn = val['pdgaNumber'];
        final c = val['country'];
        return (
          displayName: displayNameOr(val['displayName'], loginName),
          pdgaNumber: pn is String
              ? pn
              : pn is num
              ? pn.toString()
              : '',
          country: (c is String) ? c : '',
        );
      }
    } catch (_) {}
    return (
      displayName: displayNameOr(null, loginName),
      pdgaNumber: '',
      country: '',
    );
  }

  Future<String> getDisplayName(String user) async {
    try {
      final snap = await userRef.child(user).get();
      final val = snap.value;
      if (val is Map) {
        final dn = val['displayName'];
        if (dn is String && dn.isNotEmpty) return dn;
      }
    } catch (_) {}
    return '';
  }

  Future<String> getPdgaNumber(String user) async {
    try {
      final snap = await userRef.child(user).get();
      final val = snap.value;
      if (val is Map) {
        final pn = val['pdgaNumber'];
        if (pn is String) return pn;
        if (pn is num) return pn.toString();
      }
    } catch (_) {}
    return '';
  }

  Future<String> getCountry(String user) async {
    try {
      final snap = await userRef.child(user).get();
      final val = snap.value;
      if (val is Map) {
        final c = val['country'];
        if (c is String) return c;
      }
    } catch (_) {}
    return '';
  }

  Future addPlayerToEvent(
    String user,
    Round newRound,
    bool isDummy,
    bool addedByAdmin,
    bool checkIn,
    DatabaseReference eventRef,
    int rounds,
    List<bool> roundsFinishedStatus, {
    String? division,
    LeaguePlayer? knownProfile,
  }) async {
    final String uid = user;
    final profile = isDummy
        ? (displayName: user, pdgaNumber: '', country: '')
        : await userProfile(user, known: knownProfile);
    final String displayName = profile.displayName;
    final String pdgaNumber = profile.pdgaNumber;
    final String country = profile.country;
    final String? normalizedDivision =
        (division == null || division.trim().isEmpty)
        ? null
        : division.trim().toUpperCase();

    final LeaguePlayer player = LeaguePlayer(
      uid: uid,
      displayName: displayName,
      pdgaNumber: pdgaNumber,
      rounds: [newRound],
      isDummy: isDummy,
      checkedIn: isDummy || !checkIn || addedByAdmin ? true : false,
      checkedOut: false,
      country: country,
      division: normalizedDivision,
    );

    // Build initial rounds list: finished flags come from caller; DNS mirrors finished
    final List<Map<String, dynamic>> roundsPayload = List.generate(
      rounds,
      (index) => {
        'uid': uid,
        'game': newRound.game,
        'hits': newRound.hits,
        'putts': newRound.putts,
        'hitsPerDst': newRound.hitsPerDst,
        'puttsPerDst': newRound.puttsPerDst,
        'tags': newRound.tags,
        'group': newRound.group, // 0 by default; grouping is a separate step
        'finished': roundsFinishedStatus[index],
        'dnf': newRound.dnf,
        'dns': roundsFinishedStatus[index],
      },
    );

    await eventRef.child('_players').update({
      uid: {
        'joined': DateTime.now().toIso8601String(),
        'uid': player.uid,
        'displayName': player.displayName,
        'isDummy': player.isDummy,
        'checkedIn': player.checkedIn,
        'checkedOut': player.checkedOut,
        'pdgaNumber': player.pdgaNumber,
        'country': player.country,
        'division': player.division,
        'rounds': roundsPayload,
      },
    });
  }

  Future deletePlayerRound(
    DatabaseReference eventPlayersRef,
    String uid,
    int index,
  ) async {
    await eventPlayersRef
        .child(uid)
        .child('rounds')
        .child(index.toString())
        .remove();
  }

  Future addPlayerRound(
    DatabaseReference eventPlayersRef,
    String uid,
    int index,
  ) async {
    await eventPlayersRef.child(uid).child('rounds').update({
      index.toString(): {
        'uid': uid,
        'game': '',
        'hits': 0,
        'putts': 0,
        'hitsPerDst': 0,
        'puttsPerDst': 0,
        'tags': '',
        'group': 0,
        'finished': false,
        'dnf': false,
        'dns': false,
      },
    });
  }

  /// Creates a new event node under a league with the given configuration.
  Future<void> createEvent({
    required String leagueId,
    required String eventId,
    required String title,
    required EventType type,
    required EventFormat format,
    required int numberOfStations,
    required int puttsPerStation,
    required DateTime startTime,
    required Map<String, dynamic> formatConfig,
    bool allowsGrouping = false,
    bool divisionsEnabled = false,
    List<String> divisions = const <String>[],
    PlayerMode playerMode = PlayerMode.singles,
    DoublesPairingMode doublesPairingMode = DoublesPairingMode.manual,
  }) async {
    final DatabaseReference eventRef = leaguesRef
        .child(leagueId)
        .child('events')
        .child(eventId);

    final Map<String, dynamic> payload = {
      'id': eventId,
      'title': title,
      'type': type.name, // 'classic' | 'flex' | 'team'
      'format': format.name, // 'stormputt' | 'stormputt18' | 'cornhole'
      'createdAt': DateTime.now().toIso8601String(),
      'startTime': startTime.toIso8601String(),
      'numberOfStations': numberOfStations,
      'puttsPerStation': puttsPerStation,
      'formatConfig': formatConfig,
      'allowsGrouping': allowsGrouping,
      'playerMode': playerMode.name,
      'doublesPairingMode': doublesPairingMode.name,
      'status': 'upcoming',
      'divisionsEnabled': divisionsEnabled,
      'divisions': divisions,
    };

    await eventRef.set(payload);
  }

  /// Returns one event for a league, or null if missing.
  Future<LeagueEvent?> getEvent(String leagueId, String eventId) async {
    final DatabaseReference eventRef = leaguesRef
        .child(leagueId)
        .child('events')
        .child(eventId);
    final DataSnapshot snap = await eventRef.get();
    if (!snap.exists || snap.value is! Map) return null;
    final map = Map<String, dynamic>.from(snap.value as Map);
    final event = LeagueEvent.fromJson(map);
    try {
      // if model has an id field
      // ignore: invalid_use_of_visible_for_testing_member, invalid_use_of_protected_member
      // ignore errors if not present
      // set via dynamic to avoid tight coupling
      // (safe no-op if property is unsupported)
      // ignore: unnecessary_statements
      (event as dynamic).id = eventId;
    } catch (_) {}
    return event;
  }

  /// Lists all events under a league. Sorted by startTime if present; otherwise by key.
  Future<List<LeagueEvent>> listEvents(String leagueId) async {
    final DatabaseReference eventsRef = leaguesRef
        .child(leagueId)
        .child('events');
    final DataSnapshot snap = await eventsRef.get();
    if (!snap.exists || snap.value is! Map) return <LeagueEvent>[];

    final Map<String, dynamic> map = Map<String, dynamic>.from(
      snap.value as Map,
    );
    final List<LeagueEvent> events = [];
    map.forEach((key, value) {
      if (value is Map) {
        final data = Map<String, dynamic>.from(value);
        final ev = LeagueEvent.fromJson(data);
        try {
          (ev as dynamic).id = key;
        } catch (_) {}
        events.add(ev);
      }
    });

    // Try to sort by startTime if present
    events.sort((a, b) {
      final String? as = (a as dynamic).startTime as String?;
      final String? bs = (b as dynamic).startTime as String?;
      if (as == null && bs == null) return 0;
      if (as == null) return 1;
      if (bs == null) return -1;
      return DateTime.tryParse(as)?.compareTo(
            DateTime.tryParse(bs) ?? DateTime.fromMillisecondsSinceEpoch(0),
          ) ??
          0;
    });

    return events;
  }

  /// Partial update for an event.
  Future<void> updateEvent(
    String leagueId,
    String eventId,
    Map<String, Object?> patch,
  ) async {
    final DatabaseReference eventRef = leaguesRef
        .child(leagueId)
        .child('events')
        .child(eventId);
    await _applyEventPatch(eventRef, patch);
  }

  /// Deletes an event under a league, and the summary that described it.
  ///
  /// A summary left behind would keep the event on the league page after it
  /// was deleted, with nothing to open.
  Future<void> deleteEvent(String leagueId, String eventId) async {
    final DatabaseReference eventRef = leaguesRef
        .child(leagueId)
        .child('events')
        .child(eventId);
    await eventRef.remove();
    await EventSummaryMirror.removeSummary(eventRef);
  }

  /// Updates a player's group membership for an event.
  /// Ensures the group exists, removes player from any prior group, and sets the new one.
  Future<void> updatePlayerGroup({
    required DatabaseReference eventRef,
    required String uid,
    required int groupId,
  }) async {
    // Ensure group node exists
    final String gid = groupId.toString();
    final DataSnapshot gSnap = await eventRef.child('_groups').child(gid).get();
    if (!gSnap.exists) {
      await eventRef.child('_groups').child(gid).set({'members': {}});
    }

    // Remove from any previous group
    final DataSnapshot allGroups = await eventRef.child('_groups').get();
    if (allGroups.exists && allGroups.value is Map) {
      final groups = Map<String, dynamic>.from(allGroups.value as Map);
      for (final entry in groups.entries) {
        final k = entry.key;
        final v = entry.value;
        if (v is Map &&
            v['members'] is Map &&
            (v['members'] as Map).containsKey(uid)) {
          await eventRef
              .child('_groups')
              .child(k)
              .child('members')
              .child(uid)
              .remove();
        }
      }
    }

    // Add to the new group and write the player's group field
    await eventRef
        .child('_groups')
        .child(gid)
        .child('members')
        .child(uid)
        .set(true);
    await eventRef.child('_players').child(uid).child('group').set(groupId);
  }

  /// Clears a player's group membership for an event (best-effort).
  Future<void> clearPlayerGroup({
    required DatabaseReference eventRef,
    required String uid,
  }) async {
    try {
      final DataSnapshot allGroups = await eventRef.child('_groups').get();
      if (allGroups.exists && allGroups.value is Map) {
        final groups = Map<String, dynamic>.from(allGroups.value as Map);
        for (final entry in groups.entries) {
          final k = entry.key;
          final v = entry.value;
          if (v is Map &&
              v['members'] is Map &&
              (v['members'] as Map).containsKey(uid)) {
            await eventRef
                .child('_groups')
                .child(k)
                .child('members')
                .child(uid)
                .remove();
          }
        }
      }
      await eventRef.child('_players').child(uid).child('group').remove();
    } catch (_) {}
  }
  // --- Simple field setters (moved from provider) ---

  /// Applies [patch] to the event and mirrors the part of it a summary holds.
  ///
  /// Every write in this service that can touch a summary field goes through
  /// here, so the two cannot come apart: forgetting the summary would mean
  /// not writing the event either.
  Future<void> _applyEventPatch(
    DatabaseReference eventRef,
    Map<String, Object?> patch,
  ) async {
    if (patch.isEmpty) return;
    await eventRef.update(patch);
    await EventSummaryMirror.mirrorPatch(eventRef, patch);
  }

  Future<void> setRegistration(DatabaseReference eventRef, bool open) async {
    await eventRef.child('registration').set(open);
  }

  Future<void> setFinished(DatabaseReference eventRef, bool finished) async {
    await _applyEventPatch(eventRef, <String, Object?>{'finished': finished});
  }

  Future<void> setStarted(DatabaseReference eventRef, bool started) async {
    await _applyEventPatch(eventRef, <String, Object?>{'started': started});
  }

  Future<void> setCurrentRound(DatabaseReference eventRef, int round) async {
    await _applyEventPatch(eventRef, <String, Object?>{'currentRound': round});
  }

  Future<void> setRounds(DatabaseReference eventRef, int rounds) async {
    await eventRef.child('rounds').set(rounds);
  }

  Future<void> setDstIndex(DatabaseReference eventRef, int dstIndex) async {
    await eventRef.child('dstIndex').set(dstIndex);
  }

  Future<void> setWinByTwo(DatabaseReference eventRef, bool winByTwo) async {
    await eventRef.child('winByTwo').set(winByTwo);
  }

  Future<void> setPlayerLimit(DatabaseReference eventRef, int limit) async {
    await eventRef.child('limit').set(limit);
  }

  Future<void> setCheckInEnabled(
    DatabaseReference eventRef,
    bool checkIn,
  ) async {
    await eventRef.child('checkIn').set(checkIn);
  }

  // --- Player attendance helpers ---

  Future<void> setPlayerCheckedIn(
    DatabaseReference eventRef,
    String uid,
    bool value,
  ) async {
    await eventRef.child('_players').child(uid).child('checkedIn').set(value);
  }

  Future<void> setPlayerCheckedOut(
    DatabaseReference eventRef,
    String uid,
    bool value,
  ) async {
    await eventRef.child('_players').child(uid).child('checkedOut').set(value);
  }

  Future<void> checkInAllPlayers(
    DatabaseReference eventRef,
    List<LeaguePlayer> players,
  ) async {
    final Map<String, Object?> updates = {};
    for (final p in players) {
      if (p.uid == null) continue;
      updates['_players/${p.uid}/checkedIn'] = true;
    }
    if (updates.isNotEmpty) {
      await eventRef.update(updates);
    }
  }

  // --- Rounds lifecycle helpers ---

  /// Adds a new round for **all** players. Returns the created round index.
  Future<int> addRoundForAllPlayers({
    required DatabaseReference eventRef,
    required List<LeaguePlayer> players,
    required Round baseTemplate,
    required int currentRounds,
  }) async {
    final int nextIndex = currentRounds; // zero-based rounds, append at end
    final Map<String, Object?> updates = {};

    for (final player in players) {
      if (player.uid == null) continue;
      final String uid = player.uid!;

      final bool isCheckedOut = player.checkedOut ?? false;
      final path = "_players/$uid/rounds/$nextIndex";
      updates[path] = {
        ...baseTemplate.toJson(),
        'uid': uid,
        'group': 0, // group is assigned separately per round
        if (isCheckedOut) 'dns': true,
      };
    }

    if (updates.isNotEmpty) {
      await eventRef.update(updates);
    }
    return nextIndex;
  }

  /// Adds a single-player round at the given index using the template.
  Future<void> addRoundForPlayer({
    required DatabaseReference eventRef,
    required String uid,
    required Round baseTemplate,
    required int index,
  }) async {
    await eventRef
        .child('_players')
        .child(uid)
        .child('rounds')
        .child(index.toString())
        .set({...baseTemplate.toJson(), 'uid': uid, 'group': 0});
  }

  /// Deletes a round for all players by index (server-side atomic update via nulls).
  Future<void> deleteRoundForAllPlayers({
    required DatabaseReference eventRef,
    required List<LeaguePlayer> players,
    required int roundIndex,
  }) async {
    final Map<String, Object?> updates = {};
    for (final p in players) {
      final uid = p.uid;
      if (uid == null) continue;
      updates['_players/$uid/rounds/$roundIndex'] = null; // RTDB: null deletes
    }
    if (updates.isNotEmpty) {
      await eventRef.update(updates);
    }
  }

  // ====== FLEX GROUPS (ROUND-SCOPED) - players-only storage ======
  // Canonical source of truth: _players/{uid}/rounds/{roundIndex}/group: <int>

  /// Joins (or places/moves) a player into a group for a given round.
  /// Only updates the per-player rounds path. No `_groups` writes.
  Future<void> joinGroup({
    required DatabaseReference eventRef,
    required String uid,
    required int roundIndex,
    required int groupNo,
    String? createdBy, // kept for API compatibility; unused
  }) async {
    await eventRef
        .child('_players/$uid/rounds/${roundIndex.toString()}/group')
        .set(groupNo);
  }

  /// Clears a player's group assignment for a round (sets to 0).
  Future<void> leaveGroup({
    required DatabaseReference eventRef,
    required String uid,
    required int roundIndex,
  }) async {
    await eventRef
        .child('_players/$uid/rounds/${roundIndex.toString()}/group')
        .set(0);
  }

  /// Moves a player between groups in the same round (alias of joinGroup).
  Future<void> movePlayerBetweenGroups({
    required DatabaseReference eventRef,
    required String uid,
    required int roundIndex,
    required int toGroupNo,
  }) async {
    await eventRef
        .child('_players/$uid/rounds/${roundIndex.toString()}/group')
        .set(toGroupNo);
  }

  /// Returns member UIDs for a round/group by scanning _players.
  Future<List<String>> listGroupMembers({
    required DatabaseReference eventRef,
    required int roundIndex,
    required int groupNo,
  }) async {
    final DataSnapshot playersSnap = await eventRef.child('_players').get();
    if (!playersSnap.exists || playersSnap.value is! Map) return <String>[];
    final Map<dynamic, dynamic> map = Map<dynamic, dynamic>.from(
      playersSnap.value as Map,
    );
    final List<String> uids = <String>[];
    map.forEach((key, val) {
      if (val is Map) {
        final rounds = val['rounds'];
        if (rounds is List && roundIndex < rounds.length) {
          final rd = rounds[roundIndex];
          if (rd is Map) {
            final g = rd['group'];
            final int? gi = (g is num)
                ? g.toInt()
                : int.tryParse(g?.toString() ?? '');
            if (gi != null && gi == groupNo) {
              uids.add(key.toString());
            }
          }
        }
      }
    });
    return uids;
  }

  /// Unregisters a player from the event by removing their _players node.
  Future unregister(DatabaseReference eventPlayersRef, String uid) async {
    await eventPlayersRef.child(uid).remove();
  }

  // --- Tiny utility: batch patch for events ---
  Future<void> patchEvent(
    DatabaseReference eventRef,
    Map<String, Object?> patch,
  ) async {
    await _applyEventPatch(eventRef, patch);
  }
}
