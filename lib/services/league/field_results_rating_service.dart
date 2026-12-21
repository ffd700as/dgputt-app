import 'package:dgputt/models/field_rating_audit.dart';
import 'package:dgputt/models/format_config.dart';
import 'package:dgputt/models/league_event_enums.dart';
import 'package:dgputt/models/league_models.dart';
import 'package:dgputt/services/compete/rating/field_rating_service.dart';
import 'package:dgputt/services/compete/rating/player_rating_config.dart';
import 'package:dgputt/services/compete/rating/player_rating_store.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/foundation.dart';

/// Why a finish rated nothing.
///
/// A silent no-op is the worst outcome for a TD: they cannot tell a working
/// event with rating switched off from a broken one.
enum FieldRatingSkipReason {
  /// Something was rated, or the results already stood.
  none,

  /// Cornhole, doubles or a bracket: not a field event this service rates.
  notFieldEvent,

  /// The event's Putting rating toggle is off.
  ratingDisabled,

  /// The format reports no required putts, so K cannot be computed.
  noRequiredPutts,

  /// Nobody has a finished, non-DNS round yet.
  noPlayedRounds,
}

/// What one run of [FieldResultsRatingService.applyForEvent] did.
///
/// The TD's finish waits on this, so it has to be able to say whether there
/// was anything to wait for.
class FieldRatingRunSummary {
  const FieldRatingRunSummary({
    required this.ratingEnabled,
    required this.roundsRated,
    required this.playersRated,
    this.reason = FieldRatingSkipReason.none,
  });

  const FieldRatingRunSummary.notRated(this.reason)
    : ratingEnabled = false,
      roundsRated = 0,
      playersRated = 0;

  /// False when the event's format, mode or toggle rules rating out entirely.
  final bool ratingEnabled;

  /// Why nothing was rated, so the TD is told rather than left guessing.
  final FieldRatingSkipReason reason;

  /// Rounds whose deltas were applied in this run. Zero on a re-finish with no
  /// score edits, which is a no-op by design.
  final int roundsRated;

  /// Distinct players whose rating moved in this run.
  final int playersRated;

  bool get didRate => roundsRated > 0;
}

/// Feeds finished field events (Stormputt, Stations) into the player rating.
///
/// The sibling of `CornholeResultsService` for formats where the whole field
/// plays in parallel: one rated unit is one round of one event, and the field
/// is one comparison group regardless of divisions.
class FieldResultsRatingService {
  FieldResultsRatingService({required this.eventRef, this.logger});

  final DatabaseReference eventRef;
  final void Function(String message)? logger;

  static const String kByeUid = 'BYE';

  /// Formats rated by this service.
  static bool isRatableFormat(EventFormat? format) =>
      format == EventFormat.stormputt || format == EventFormat.stations;

  /// True when [event]'s shape can be rated, ignoring the rating toggle.
  ///
  /// Doubles are skipped for the same reason cornhole skips team matches, and
  /// bracket events are rated through their own match path. Format, player
  /// mode and event type are fixed at creation, so the in-memory event is
  /// authoritative for them; the toggle is not, which is why it is separate.
  static bool isRatableStructure(LeagueEvent? event) {
    if (event == null) return false;
    if (!isRatableFormat(event.format)) return false;
    if (event.playerMode != PlayerMode.singles) return false;
    if (event.eventType == EventType.bracket) return false;
    return true;
  }

  /// True when [event] is eligible for field rating at all.
  ///
  /// Uses the toggle as the in-memory event holds it. [applyForEvent] reads
  /// the toggle from the database instead, because a TD can enable rating and
  /// finish the event before the event listener has refreshed it here.
  static bool isRatableEvent(LeagueEvent? event) =>
      isRatableStructure(event) && (event!.ratingEnabled ?? false);

  /// Average putt distance in metres used for the rating's distance factor.
  ///
  /// Stormputt has fixed 5..10 m stations, so it always uses the configured
  /// mean. Stations takes the putt-weighted mean of its stations, where a
  /// custom or undefined distance falls back to that same mean. A round can
  /// play its own stations: [roundIndex] (0-based) picks whose to use, null
  /// the event's newest format.
  static double averageDistanceMeters(LeagueEvent event, {int? roundIndex}) {
    const double fallback = PlayerRatingConfig.ratingDistanceMetersStormputt;
    if (event.format != EventFormat.stations) return fallback;

    final List<StationDef> stations =
        event.formatConfigForRound(roundIndex)?.stations ??
        const <StationDef>[];
    int totalPutts = 0;
    double weighted = 0.0;
    for (final StationDef s in stations) {
      final int putts = s.putts;
      if (putts <= 0) continue;
      totalPutts += putts;
      weighted +=
          putts *
          (s.isStandard ? distanceForIndex(s.distanceIndex!) : fallback);
    }
    if (totalPutts == 0) return fallback;
    return weighted / totalPutts;
  }

  /// Metres for a full distance-table index (index i is i + 4 metres, 4..15).
  ///
  /// Kept context-free so entrant and distance resolution stay pure.
  static double distanceForIndex(int index) =>
      (index + 4).toDouble().clamp(4.0, 15.0);

  /// Entrant scores per round index, built from the raw `_players` node.
  ///
  /// A player enters a round when they are a real account, the round exists,
  /// is finished and is not a DNS. DNF players are included on the hits they
  /// recorded. Rounds with fewer than the minimum entrants are dropped.
  static Map<int, List<FieldRatingEntry>> buildEntrantsPerRound({
    required Map<dynamic, dynamic> playersRaw,
    required LeagueEvent event,
  }) {
    final Map<int, List<FieldRatingEntry>> byRound =
        <int, List<FieldRatingEntry>>{};
    if (!isRatableStructure(event)) return byRound;

    for (final MapEntry<dynamic, dynamic> entry in playersRaw.entries) {
      if (entry.value is! Map) continue;
      final Map<dynamic, dynamic> player = Map<dynamic, dynamic>.from(
        entry.value as Map,
      );
      final String uid = (player['uid'] ?? entry.key).toString();
      if (player['isDummy'] == true) continue;
      if (uid == kByeUid) continue;
      if (!PlayerRatingStore.isRealPlayer(uid)) continue;

      for (final MapEntry<int, Map<dynamic, dynamic>> round in _roundsByIndex(
        player['rounds'],
      ).entries) {
        final Map<dynamic, dynamic> data = round.value;
        if (data['finished'] != true) continue;
        if (data['dns'] == true) continue;
        final int hits = (data['hits'] as num?)?.toInt() ?? 0;
        byRound
            .putIfAbsent(round.key, () => <FieldRatingEntry>[])
            .add(FieldRatingEntry(uid: uid, score: hits));
      }
    }

    byRound.removeWhere(
      (_, entries) => entries.length < PlayerRatingConfig.fieldMinEntrants,
    );
    for (final List<FieldRatingEntry> entries in byRound.values) {
      entries.sort((a, b) => a.uid.compareTo(b.uid));
    }
    return byRound;
  }

  /// Rates every finished round of [activeEvent] that is not rated yet.
  ///
  /// Never throws: a rating failure must not block finishing an event.
  Future<FieldRatingRunSummary> applyForEvent({
    required LeagueEvent? activeEvent,
  }) async {
    final LeagueEvent? event = activeEvent;
    if (!isRatableStructure(event)) {
      return const FieldRatingRunSummary.notRated(
        FieldRatingSkipReason.notFieldEvent,
      );
    }

    // A TD can save the rating toggle and finish the event before the event
    // listener has rebuilt the in-memory model, so the stored value is the
    // authority. Getting this wrong would silently rate nothing.
    // One read of the event node, not two of its children. Reading a child of
    // eventRef directly can come back holding the whole event node while the
    // event listener is attached - the trap _readRegisteredPlayerCount
    // documents - which made the toggle read as a Map and answer "disabled"
    // for events that had it on.
    final Map<dynamic, dynamic> node = await _readEventNode();

    final bool ratingEnabled = ratingEnabledFrom(
      node,
      fallback: event!.ratingEnabled ?? false,
    );
    if (!ratingEnabled) {
      _log('skip rating (toggle off) event=${eventRef.key}');
      return const FieldRatingRunSummary.notRated(
        FieldRatingSkipReason.ratingDisabled,
      );
    }

    if (event.totalPuttsRequired < 1 && !event.hasRoundFormats) {
      _log('skip rating (no required putts) event=${eventRef.key}');
      return const FieldRatingRunSummary.notRated(
        FieldRatingSkipReason.noRequiredPutts,
      );
    }
    final String format = event.format == EventFormat.stations
        ? 'stations'
        : 'stormputt';

    int roundsRated = 0;
    final Set<String> ratedUids = <String>{};

    try {
      final Map<dynamic, dynamic>? playersRaw = playersFrom(node);
      if (playersRaw == null) {
        _log('skip rating (no players) event=${eventRef.key}');
        return const FieldRatingRunSummary.notRated(
          FieldRatingSkipReason.noPlayedRounds,
        );
      }
      final Map<int, List<FieldRatingEntry>> byRound = buildEntrantsPerRound(
        playersRaw: playersRaw,
        event: event,
      );
      if (byRound.isEmpty) {
        _log('skip rating (no rateable rounds) event=${eventRef.key}');
        return const FieldRatingRunSummary(
          ratingEnabled: true,
          roundsRated: 0,
          playersRated: 0,
          reason: FieldRatingSkipReason.noPlayedRounds,
        );
      }

      final DatabaseReference db = FirebaseDatabase.instance.ref();
      final List<int> roundIndices = byRound.keys.toList()..sort();
      for (final int roundIndex in roundIndices) {
        final String ratingId = ratingIdFor(
          eventId: eventRef.key ?? eventRef.path,
          roundIndex: roundIndex,
        );
        if (ratingId.isEmpty) continue;

        // Each round is rated on the stations it was played with.
        final int putts = event.totalPuttsRequiredForRound(roundIndex);
        if (putts < 1) {
          _log('skip round=$roundIndex (no required putts)');
          continue;
        }

        final FieldRatingOutcome outcome =
            await FieldRatingService.applyFieldRatingUpdate(
              db: db,
              ratingId: ratingId,
              entrants: byRound[roundIndex]!,
              putts: putts,
              avgDistanceMeters: averageDistanceMeters(
                event,
                roundIndex: roundIndex,
              ),
              meta: FieldRatingMeta(
                eventId: eventRef.key ?? eventRef.path,
                eventPath: eventRef.path,
                roundIndex: roundIndex,
                format: format,
              ),
            );

        final FieldRatingAudit? audit = outcome.audit;
        if (outcome.status == FieldRatingStatus.unchanged) {
          if (audit == null) {
            // Settled already: no audit downloaded, no summaries rewritten.
            _log('round=$roundIndex already rated, results unchanged');
          } else {
            _log('round=$roundIndex already rated, backfilling summaries');
            await _writeRoundSummaries(
              db: db,
              roundIndex: roundIndex,
              ratingId: ratingId,
              audit: audit,
            );
          }
          continue;
        }
        if (audit == null) {
          _log('rating not applied round=$roundIndex id=$ratingId');
          continue;
        }
        await _writeRoundSummaries(
          db: db,
          roundIndex: roundIndex,
          ratingId: ratingId,
          audit: audit,
        );
        roundsRated++;
        ratedUids.addAll(audit.players.keys);
        _log(
          'rated round=$roundIndex field=${audit.fieldSize} '
          'K=${audit.effectiveK.toStringAsFixed(2)} id=$ratingId',
        );
      }
    } catch (e) {
      _log('applyForEvent ERROR: $e');
    }

    return FieldRatingRunSummary(
      ratingEnabled: true,
      roundsRated: roundsRated,
      playersRated: ratedUids.length,
    );
  }

  /// The whole event node, or an empty map when it cannot be read.
  Future<Map<dynamic, dynamic>> _readEventNode() async {
    try {
      final DataSnapshot snapshot = await eventRef.get();
      if (snapshot.value is! Map) return <dynamic, dynamic>{};
      return Map<dynamic, dynamic>.from(snapshot.value! as Map);
    } catch (e) {
      _log('event node read failed: $e');
      return <dynamic, dynamic>{};
    }
  }

  /// The event's rating toggle as stored.
  ///
  /// Falls back to [fallback] only when the node could not be read at all. A
  /// node that read fine but has no key means the event predates the toggle
  /// covering its format, which is a genuine "not enabled".
  static bool ratingEnabledFrom(
    Map<dynamic, dynamic> node, {
    required bool fallback,
  }) {
    if (node.isEmpty) return fallback;
    final Object? value = node['ratingEnabled'];
    if (value is bool) return value;
    if (value == null) return false;
    return value.toString().toLowerCase() == 'true';
  }

  /// The event's `_players` map, or null when the node holds none.
  static Map<dynamic, dynamic>? playersFrom(Map<dynamic, dynamic> node) {
    final Object? value = node['_players'];
    if (value is! Map) return null;
    final Map<dynamic, dynamic> players = Map<dynamic, dynamic>.from(value);
    return players.isEmpty ? null : players;
  }

  /// Players per multi-path summary write, so a large field does not become
  /// one unbounded all-or-nothing payload on a phone connection.
  static const int _summaryChunkSize = 50;

  Future<void> _writeRoundSummaries({
    required DatabaseReference db,
    required int roundIndex,
    required String ratingId,
    required FieldRatingAudit audit,
  }) async {
    final List<FieldRatingPlayerAudit> players = audit.players.values.toList();
    if (players.isEmpty) return;

    for (int i = 0; i < players.length; i += _summaryChunkSize) {
      final int end = (i + _summaryChunkSize) > players.length
          ? players.length
          : i + _summaryChunkSize;
      final Map<String, Object?> updates = <String, Object?>{};
      for (final FieldRatingPlayerAudit p in players.sublist(i, end)) {
        final String base =
            '${eventRef.path}/_players/${p.uid}/rounds/$roundIndex';
        updates['$base/ratingId'] = ratingId;
        updates['$base/ratingSummary'] = <String, Object?>{
          'old': p.ratingOld,
          'new': p.ratingNew,
          'delta': p.roundedDelta,
          'place': p.place,
          'fieldSize': audit.fieldSize,
        };
      }
      // Only the final chunk marks the round settled, so a run that dies
      // partway is backfilled on the next finish instead of being skipped.
      if (end == players.length) {
        updates['_competeMatches/fieldEvents/$ratingId/summariesWritten'] =
            true;
      }
      await db.update(updates);
    }
  }

  static String ratingIdFor({
    required String eventId,
    required int roundIndex,
  }) {
    final String sanitized = sanitizeFirebaseKey(eventId);
    if (sanitized.isEmpty) return '';
    return 'event_${sanitized}_r${roundIndex}_field';
  }

  static String sanitizeFirebaseKey(String value) {
    return value.replaceAll(RegExp(r'[.#$\[\]/]'), '_');
  }

  /// RTDB stores `rounds` as a List or a Map; both keep the round index.
  static Map<int, Map<dynamic, dynamic>> _roundsByIndex(dynamic raw) {
    final Map<int, Map<dynamic, dynamic>> out = <int, Map<dynamic, dynamic>>{};
    if (raw is List) {
      for (int i = 0; i < raw.length; i++) {
        if (raw[i] is Map) {
          out[i] = Map<dynamic, dynamic>.from(raw[i] as Map);
        }
      }
    } else if (raw is Map) {
      for (final MapEntry<dynamic, dynamic> e in raw.entries) {
        final int? index = int.tryParse(e.key.toString());
        if (index == null || e.value is! Map) continue;
        out[index] = Map<dynamic, dynamic>.from(e.value as Map);
      }
    }
    return out;
  }

  void _log(String msg) {
    if (logger != null) {
      logger!('[FieldResultsRatingService] $msg');
    } else if (kDebugMode) {
      // ignore: avoid_print
      print('[FieldResultsRatingService] $msg');
    }
  }
}
