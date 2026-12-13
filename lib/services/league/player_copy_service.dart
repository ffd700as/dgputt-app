import 'package:dgputt/models/cornhole_models.dart';
import 'package:dgputt/models/league_models.dart';
import 'package:dgputt/services/league/bracket_view_service.dart';
import 'package:dgputt/services/league/cornhole_standings_service.dart';
import 'package:dgputt/services/league/league_event_card_service.dart';
import 'package:dgputt/utils/map_utils.dart';
import 'package:firebase_database/firebase_database.dart';

/// A source event's roster and where each player finished in it.
class SourceEventField {
  const SourceEventField({required this.players, required this.placementByUid});

  static const SourceEventField empty = SourceEventField(
    players: <LeaguePlayer>[],
    placementByUid: <String, int>{},
  );

  final List<LeaguePlayer> players;
  final Map<String, int> placementByUid;
}

class PlayerCopyService {
  /// Which events can be copied from, newest first.
  ///
  /// Every other event in the league qualifies, whatever its format or date -
  /// only the event you are copying into is excluded.
  ///
  /// [cached] is the league's own copy of its events, already in memory. The
  /// list only needs a title, a date and a headcount, so reading it from there
  /// costs nothing; the fetch below pulls every event whole, rosters and match
  /// trees and all, which on a busy league is megabytes for three fields.
  Future<List<Map<String, dynamic>>> listCopyPlayerSourceEvents({
    required DatabaseReference eventsRef,
    required String currentEventId,
    List<LeagueEvent>? cached,
  }) async {
    final Map<dynamic, dynamic> rawEvents;
    if (cached != null && cached.isNotEmpty) {
      rawEvents = <dynamic, dynamic>{
        for (final LeagueEvent e in cached)
          if ((e.id ?? '').isNotEmpty)
            e.id!: <String, dynamic>{
              'title': e.title ?? 'Event',
              'date': e.date ?? '',
              '_players': e.players ?? const <String, dynamic>{},
            },
      };
    } else {
      final DataSnapshot snap = await eventsRef.get();
      if (!snap.exists || snap.value is! Map) return <Map<String, dynamic>>[];
      rawEvents = Map<dynamic, dynamic>.from(snap.value as Map);
    }
    final List<Map<String, dynamic>> out = <Map<String, dynamic>>[];

    rawEvents.forEach((key, value) {
      if (value is! Map) return;
      final String id = key.toString();
      if (id.isEmpty || id == currentEventId) return;
      final Map<dynamic, dynamic> eventMap = Map<dynamic, dynamic>.from(value);
      final String title = (eventMap['title'] ?? 'Event').toString();
      final String dateRaw = (eventMap['date'] ?? '').toString();
      final dynamic playersRaw = eventMap['_players'];
      final int playerCount = playersRaw is Map ? playersRaw.length : 0;
      out.add(<String, dynamic>{
        'id': id,
        'title': title,
        'date': dateRaw,
        'playerCount': playerCount,
      });
    });

    out.sort((a, b) {
      final DateTime? da = DateTime.tryParse((a['date'] ?? '').toString());
      final DateTime? db = DateTime.tryParse((b['date'] ?? '').toString());
      if (da == null && db == null) return 0;
      if (da == null) return 1;
      if (db == null) return -1;
      return db.compareTo(da);
    });
    return out;
  }

  /// A source event's field and where everyone finished, in one read.
  ///
  /// Both used to be fetched separately, which pulled the event twice and its
  /// players three times over, one round trip after the other. An event node
  /// carries its matches as well as its roster, so one read answers both.
  Future<SourceEventField> loadSourceEventField({
    required DatabaseReference eventsRef,
    required String sourceEventId,
  }) async {
    if (sourceEventId.trim().isEmpty) return SourceEventField.empty;
    final DataSnapshot snap = await eventsRef.child(sourceEventId.trim()).get();
    if (!snap.exists || snap.value is! Map) return SourceEventField.empty;

    final Map<String, dynamic> eventData = convertKeysToStrings(
      Map<dynamic, dynamic>.from(snap.value as Map),
    );
    final Object? rawPlayers = eventData['_players'];
    if (rawPlayers is! Map) return SourceEventField.empty;
    final Map<dynamic, dynamic> playersRaw = Map<dynamic, dynamic>.from(
      rawPlayers,
    );

    return SourceEventField(
      players: _playersFrom(playersRaw),
      placementByUid: placementsFor(
        eventData: eventData,
        playersRaw: playersRaw,
      ),
    );
  }

  static List<LeaguePlayer> _playersFrom(Map<dynamic, dynamic> rawPlayers) {
    final List<LeaguePlayer> sourcePlayers = <LeaguePlayer>[];
    rawPlayers.forEach((key, value) {
      if (value is! Map) return;
      final Map<String, dynamic> map = Map<String, dynamic>.from(value);
      map['uid'] ??= key.toString();
      final LeaguePlayer player = LeaguePlayer.fromJson(map);
      if ((player.uid ?? '').isEmpty) return;
      sourcePlayers.add(player);
    });
    sourcePlayers.sort((a, b) {
      final String an = (a.displayName ?? a.uid ?? '').toLowerCase();
      final String bn = (b.displayName ?? b.uid ?? '').toLowerCase();
      return an.compareTo(bn);
    });
    return sourcePlayers;
  }

  /// Where each player finished in [eventData], 1 = winner.
  ///
  /// Ranked the way that event's own results screen ranks it, which is not one
  /// rule: a bracket goes by how far a player got, cornhole by the standings
  /// its leaderboard is built from, and a field event by total hits. Reading
  /// the wrong one silently returns a plausible but wrong order, which is how
  /// "copy the top 4" used to copy four arbitrary players.
  static Map<String, int> placementsFor({
    required Map<String, dynamic> eventData,
    required Map<dynamic, dynamic> playersRaw,
  }) {
    final String type = (eventData['type'] ?? '').toString().toLowerCase();
    final String format = (eventData['format'] ?? '').toString().toLowerCase();

    if (type == 'bracket') {
      final Map<String, int> fromBracket = _bracketPlacements(
        eventData['matches'],
      );
      if (fromBracket.isNotEmpty) return fromBracket;
    }

    if (format.startsWith('cornhole')) {
      final Map<String, int> fromCornhole = _cornholePlacements(
        eventData: eventData,
        playersRaw: playersRaw,
      );
      if (fromCornhole.isNotEmpty) return fromCornhole;
    }

    // StormPutt and Stations keep their result on the players' rounds, so the
    // field is ranked on total hits, ties sharing a place.
    return LeagueEventCardService.placesFromTotals(
      LeagueEventCardService.totalHitsByUid(playersRaw),
    );
  }

  static Map<String, int> _bracketPlacements(dynamic rawMatches) {
    final Map<String, int> placementByUid = <String, int>{};
    if (rawMatches == null) return placementByUid;
    final List<Map<String, dynamic>> rounds = BracketViewService.parseRounds(
      rawMatches,
    );
    if (rounds.isEmpty) return placementByUid;
    final List<Map<String, dynamic>> rows =
        BracketViewService.computeSummaryRows(
          rounds,
          sort: BracketSummarySort.position,
        );
    for (final row in rows) {
      final String uid = (row['uid'] ?? '').toString().trim();
      final int pos = (row['position'] as num?)?.toInt() ?? 0;
      if (uid.isNotEmpty && pos > 0) {
        placementByUid[uid] = pos;
      }
    }
    return placementByUid;
  }

  /// Cornhole keeps nothing on a player's round but a finished flag, so the
  /// order comes from the matches through [CornholeStandingsService], the same
  /// tally the cornhole leaderboard ranks by.
  ///
  /// In fixed-team doubles the entrant is the team, so both members take their
  /// team's place. Floating teams are tallied per player already.
  static Map<String, int> _cornholePlacements({
    required Map<String, dynamic> eventData,
    required Map<dynamic, dynamic> playersRaw,
  }) {
    final bool isDoubles =
        (eventData['playerMode'] ?? '').toString().toLowerCase() == 'doubles';
    final bool floatingTeams =
        isDoubles &&
        (eventData['doublesPairingMode'] ?? '').toString().toLowerCase() ==
            'float';
    final bool teamEntrants = isDoubles && !floatingTeams;

    // Cornhole places are strict, so an event with nothing played would still
    // hand out 1st, 2nd, 3rd in whatever order the comparator settled on.
    // Report nothing instead and let total hits say plainly that nobody has a
    // result yet.
    final Map<int, List<CornholeMatch>> matchesPerRound = parseCornholeMatches(
      eventData['matches'],
    );
    final bool anyPlayed = matchesPerRound.values.any(
      (round) => round.any((m) => m.finished == true),
    );
    if (!anyPlayed) return <String, int>{};

    final Map<String, String> memberToPair = <String, String>{};
    final Map<String, String> entrantByMember = <String, String>{};
    final Set<String> entrants = <String>{};

    playersRaw.forEach((key, raw) {
      if (raw is! Map) return;
      final Map<String, dynamic> p = convertKeysToStrings(
        Map<dynamic, dynamic>.from(raw),
      );
      final String memberUid = (p['uid'] ?? key).toString().trim();
      if (memberUid.isEmpty) return;
      final String pairId = (p['pairId'] ?? '').toString().trim();
      final String entrant = (teamEntrants && pairId.isNotEmpty)
          ? pairId
          : memberUid;
      if (teamEntrants && pairId.isNotEmpty) memberToPair[memberUid] = pairId;
      entrants.add(entrant);
      entrantByMember[memberUid] = entrant;
    });
    if (entrants.isEmpty) return <String, int>{};

    final CornholeStandings standings = CornholeStandingsService.build(
      entrantUids: entrants,
      matchesPerRound: matchesPerRound,
      memberToPair: memberToPair,
      isDoubles: isDoubles,
      floatingTeams: floatingTeams,
    );
    final Map<String, int> placeByEntrant = standings.places;

    final Map<String, int> placementByUid = <String, int>{};
    entrantByMember.forEach((memberUid, entrant) {
      final int? place = placeByEntrant[entrant];
      if (place != null && place > 0) placementByUid[memberUid] = place;
    });
    return placementByUid;
  }

  /// The event's matches, keyed by round index.
  ///
  /// The same shape [CornholeMatchService] parses, rebuilt here so placements
  /// stay a pure function of the event data.
  static Map<int, List<CornholeMatch>> parseCornholeMatches(dynamic raw) {
    final Map<int, List<CornholeMatch>> out = <int, List<CornholeMatch>>{};

    void addRound(int index, dynamic roundRaw) {
      if (roundRaw is! Map) return;
      final List<CornholeMatch> matches = <CornholeMatch>[];
      roundRaw.forEach((_, matchRaw) {
        if (matchRaw is! Map) return;
        try {
          matches.add(CornholeMatch.fromJson(matchRaw));
        } catch (_) {
          // A malformed match is skipped rather than losing the round.
        }
      });
      if (matches.isNotEmpty) out[index] = matches;
    }

    if (raw is List) {
      for (int i = 0; i < raw.length; i++) {
        addRound(i, raw[i]);
      }
    } else if (raw is Map) {
      raw.forEach((key, value) {
        final int? index = int.tryParse(key.toString());
        if (index == null) return;
        addRound(index, value);
      });
    }
    return out;
  }
}
