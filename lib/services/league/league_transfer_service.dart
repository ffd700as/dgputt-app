import 'package:dgputt/models/league_models.dart';
import 'package:dgputt/models/season_mode.dart';
import 'package:dgputt/services/league/season_service.dart';
import 'package:firebase_database/firebase_database.dart';

/// What a transfer did, for the screen to report.
class LeagueTransferResult {
  /// Events copied into the target league.
  final int eventCount;

  /// Events whose copy did not read back the same as what was written.
  /// Empty when the transfer checked out.
  final List<String> mismatchedEventIds;

  /// Why the transfer stopped, or null when it ran. [eventCount] still says
  /// how many events were copied before it stopped.
  final String? error;

  const LeagueTransferResult({
    required this.eventCount,
    this.mismatchedEventIds = const <String>[],
    this.error,
  });

  /// Whether every event landed intact, so the source league can go.
  bool get verified => error == null && mismatchedEventIds.isEmpty;
}

/// Where each moved event goes in the target league's seasons.
class SeasonTransferPlan {
  /// The target league's seasons once the moved events are in. Equal to the
  /// seasons it had when nothing needed adding.
  final List<LeagueSeason> seasons;

  /// Event id to its season in the target league, or null for none.
  final Map<String, String?> seasonIdByEvent;

  /// Whether [seasons] gained a season the target league did not have.
  final bool seasonsChanged;

  const SeasonTransferPlan({
    required this.seasons,
    required this.seasonIdByEvent,
    required this.seasonsChanged,
  });
}

/// Moves every event of one league into another, then checks the copy.
///
/// Events keep their ids. Ratings are keyed on the event id
/// (see `FieldResultsRatingService.ratingIdFor`), so a moved event that is
/// finished again is not rated twice, and running a transfer a second time
/// overwrites the first copy instead of making duplicates.
///
/// Deleting the source league is left to the caller, and only once
/// [LeagueTransferResult.verified] is true.
class LeagueTransferService {
  LeagueTransferService({FirebaseDatabase? database})
    : _db = database ?? FirebaseDatabase.instance;

  final FirebaseDatabase _db;

  /// Stamped on every moved event with the league it came from.
  ///
  /// The `sendLeagueEventNotification` Cloud Function skips events carrying
  /// it, so followers of the target league are not told about every moved
  /// event as if it were new.
  static const String transferredFromKey = 'transferredFrom';

  /// The leagues in [candidates], other than [excludeLeagueId], that list
  /// [uid] as an admin. Sorted by title.
  ///
  /// Admins are not part of the leagues list, so this reads each league's
  /// admins. The reads are small and run together.
  Future<List<LeagueInstance>> leaguesAdministeredBy({
    required String uid,
    required String excludeLeagueId,
    required List<LeagueInstance> candidates,
  }) async {
    final List<LeagueInstance> others = <LeagueInstance>[
      for (final LeagueInstance league in candidates)
        if ((league.id ?? '').isNotEmpty && league.id != excludeLeagueId)
          league,
    ];
    final List<DataSnapshot> snapshots = await Future.wait<DataSnapshot>(
      others.map(
        (LeagueInstance league) =>
            _db.ref('_leagues').child(league.id!).child('admins').get(),
      ),
    );
    final List<LeagueInstance> administered = <LeagueInstance>[
      for (int i = 0; i < others.length; i++)
        if (adminIdsOf(snapshots[i].value).contains(uid)) others[i],
    ];
    administered.sort(
      (LeagueInstance a, LeagueInstance b) => (a.title ?? '')
          .toLowerCase()
          .compareTo((b.title ?? '').toLowerCase()),
    );
    return administered;
  }

  /// How many events [leagueId] has, counted from its summaries so no roster
  /// is downloaded.
  Future<int> countEvents(String leagueId) async {
    final DataSnapshot snapshot = await _db
        .ref('_leagueEventsData')
        .child(leagueId)
        .get();
    final Object? value = snapshot.value;
    if (value is Map) return value.length;
    if (value is List) return value.where((Object? e) => e != null).length;
    return 0;
  }

  /// Copies every event of [sourceLeagueId] into [targetLeagueId], with its
  /// summary, then reads each copy back and compares it with what was written.
  ///
  /// Never deletes anything. Throws nothing: a failure is reported in the
  /// result, so the caller can never take a thrown error for a finished copy.
  Future<LeagueTransferResult> transferEvents({
    required String sourceLeagueId,
    required String targetLeagueId,
  }) async {
    if (sourceLeagueId == targetLeagueId) {
      return const LeagueTransferResult(
        eventCount: 0,
        error: 'Pick a different league to move the events to.',
      );
    }

    // Filled as each event lands, so a failure part way reports what moved.
    final Map<String, Map<String, Object?>> written =
        <String, Map<String, Object?>>{};
    try {
      final DatabaseReference source = _db
          .ref('_leagues')
          .child(sourceLeagueId);
      final DatabaseReference target = _db
          .ref('_leagues')
          .child(targetLeagueId);

      final List<DataSnapshot> reads =
          await Future.wait<DataSnapshot>(<Future<DataSnapshot>>[
            source.child('events').get(),
            _db.ref('_leagueEventsData').child(sourceLeagueId).get(),
            source.child('seasons').get(),
            target.child('title').get(),
            target.child('seasons').get(),
            target.child('seasonMode').get(),
          ]);

      if (!reads[3].exists) {
        return const LeagueTransferResult(
          eventCount: 0,
          error: 'The league to move the events to no longer exists.',
        );
      }

      final Map<String, Map<String, Object?>> events = _childMaps(
        reads[0].value,
      );
      final Map<String, Map<String, Object?>> summaries = _childMaps(
        reads[1].value,
      );
      final List<LeagueSeason> sourceSeasons =
          LeagueInstance.fromJson(<String, dynamic>{
            'seasons': reads[2].value,
          }).seasons ??
          const <LeagueSeason>[];
      final LeagueInstance targetLeague = LeagueInstance.fromJson(
        <String, dynamic>{
          'seasons': reads[4].value,
          'seasonMode': reads[5].value,
        },
      );

      final SeasonTransferPlan seasonPlan = planSeasons(
        events: events,
        sourceSeasons: sourceSeasons,
        targetSeasons: targetLeague.seasons ?? const <LeagueSeason>[],
        targetMode: targetLeague.seasonMode,
      );

      // Seasons first, so no moved event ever points at a season the target
      // league does not have yet.
      if (seasonPlan.seasonsChanged) {
        await target
            .child('seasons')
            .set(
              seasonPlan.seasons.map((LeagueSeason s) => s.toJson()).toList(),
            );
      }

      for (final MapEntry<String, Map<String, Object?>> entry
          in events.entries) {
        final String eventId = entry.key;
        final String? seasonId = seasonPlan.seasonIdByEvent[eventId];
        final Map<String, Object?> copy = <String, Object?>{
          ...entry.value,
          transferredFromKey: sourceLeagueId,
        }..remove('seasonId');
        if (seasonId != null) copy['seasonId'] = seasonId;

        final Map<String, Object?> updates = <String, Object?>{
          '_leagues/$targetLeagueId/events/$eventId': copy,
        };
        final Map<String, Object?>? summary = summaries[eventId];
        if (summary != null) {
          updates['_leagueEventsData/$targetLeagueId/$eventId'] =
              <String, Object?>{...summary, 'seasonId': seasonId};
        }
        // One event per write: the busiest events carry every roster and
        // score, and one oversized write failing would fail them all.
        await _db.ref().update(updates);
        written[eventId] = copy;
      }

      final List<String> mismatched = <String>[];
      for (final MapEntry<String, Map<String, Object?>> entry
          in written.entries) {
        final DataSnapshot readBack = await target
            .child('events')
            .child(entry.key)
            .get();
        if (!sameData(readBack.value, entry.value)) mismatched.add(entry.key);
      }

      return LeagueTransferResult(
        eventCount: written.length,
        mismatchedEventIds: mismatched,
      );
    } catch (error) {
      // Events written before the failure are in the target league; say so,
      // so a retry is a decision made knowing that.
      return LeagueTransferResult(
        eventCount: written.length,
        error: written.isEmpty
            ? 'Could not move the events: $error'
            : 'Moved ${written.length} '
                  '${written.length == 1 ? 'event' : 'events'} before an '
                  'error stopped the rest: $error',
      );
    }
  }

  /// Where each event in [events] goes among the target league's seasons.
  ///
  /// A target league that keeps its seasons by date puts each dated event in
  /// the season its date falls in, adding that season if needed, the same way
  /// it files its own events. Otherwise an event keeps its season by name: it
  /// joins the target's season with the same title, or brings its season
  /// along when the target has none by that name. An event with no season, or
  /// one pointing at a season its league no longer has, gets none.
  static SeasonTransferPlan planSeasons({
    required Map<String, Map<String, Object?>> events,
    required List<LeagueSeason> sourceSeasons,
    required List<LeagueSeason> targetSeasons,
    required SeasonMode targetMode,
  }) {
    List<LeagueSeason> merged = List<LeagueSeason>.of(targetSeasons);
    bool changed = false;
    final Map<String, String?> seasonIdByEvent = <String, String?>{};

    for (final MapEntry<String, Map<String, Object?>> entry in events.entries) {
      final Map<String, Object?> event = entry.value;

      if (targetMode.isAuto) {
        final DateTime? date = DateTime.tryParse(
          event['date']?.toString() ?? '',
        );
        if (date != null) {
          final result = SeasonService.seasonFor(date, targetMode, merged);
          if (!identical(result.seasons, merged)) {
            merged = result.seasons;
            changed = true;
          }
          seasonIdByEvent[entry.key] = result.season.id;
          continue;
        }
      }

      final String sourceSeasonId = event['seasonId']?.toString() ?? '';
      LeagueSeason? sourceSeason;
      for (final LeagueSeason season in sourceSeasons) {
        if (season.id == sourceSeasonId) sourceSeason = season;
      }
      if (sourceSeasonId.isEmpty || sourceSeason == null) {
        seasonIdByEvent[entry.key] = null;
        continue;
      }

      final LeagueSeason? sameName = SeasonService.findByTitle(
        merged,
        sourceSeason.title,
      );
      if (sameName != null) {
        seasonIdByEvent[entry.key] = sameName.id;
        continue;
      }

      String id = sourceSeason.id;
      while (merged.any((LeagueSeason s) => s.id == id)) {
        id = '$id-moved';
      }
      final LeagueSeason brought = LeagueSeason(
        id: id,
        title: sourceSeason.title,
      );
      merged = <LeagueSeason>[...merged, brought];
      changed = true;
      seasonIdByEvent[entry.key] = brought.id;
    }

    return SeasonTransferPlan(
      seasons: merged,
      seasonIdByEvent: seasonIdByEvent,
      seasonsChanged: changed,
    );
  }

  /// The uids in a league's `admins` node, stored as a list or a map.
  static Set<String> adminIdsOf(Object? raw) {
    final Iterable<Object?> values = raw is List
        ? raw
        : raw is Map
        ? raw.values
        : const <Object?>[];
    return <String>{
      for (final Object? value in values)
        if (value != null && value.toString().isNotEmpty) value.toString(),
    };
  }

  /// Whether two Realtime Database values hold the same data.
  ///
  /// The database does not store nulls, so a null entry and a missing one are
  /// the same. Numbers compare by value, since a whole double can come back
  /// as an int.
  static bool sameData(Object? a, Object? b) {
    if (a is Map || b is Map || a is List || b is List) {
      final Map<String, Object?>? left = _asEntries(a);
      final Map<String, Object?>? right = _asEntries(b);
      if (left == null || right == null) return false;
      if (left.length != right.length) return false;
      for (final MapEntry<String, Object?> entry in left.entries) {
        if (!right.containsKey(entry.key)) return false;
        if (!sameData(entry.value, right[entry.key])) return false;
      }
      return true;
    }
    if (a is num && b is num) return a == b;
    return a == b;
  }

  /// [value]'s non-null children keyed by string, or null when it has none
  /// to give. A list is keyed by index, which is how the database stores it.
  static Map<String, Object?>? _asEntries(Object? value) {
    if (value is Map) {
      return <String, Object?>{
        for (final MapEntry<Object?, Object?> e in value.entries)
          if (e.value != null) e.key.toString(): e.value,
      };
    }
    if (value is List) {
      return <String, Object?>{
        for (int i = 0; i < value.length; i++)
          if (value[i] != null) '$i': value[i],
      };
    }
    return null;
  }

  /// The children of [raw] that are records, keyed by id.
  static Map<String, Map<String, Object?>> _childMaps(Object? raw) {
    final Map<String, Map<String, Object?>> out =
        <String, Map<String, Object?>>{};
    final Map<String, Object?>? entries = _asEntries(raw);
    if (entries == null) return out;
    for (final MapEntry<String, Object?> entry in entries.entries) {
      final Object? value = entry.value;
      if (value is Map) {
        out[entry.key] = <String, Object?>{
          for (final MapEntry<Object?, Object?> e in value.entries)
            e.key.toString(): e.value,
        };
      }
    }
    return out;
  }
}
