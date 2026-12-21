import 'package:dgputt/models/league_event_enums.dart';
import 'package:dgputt/models/league_models.dart';
import 'package:dgputt/models/round.dart';
import 'package:dgputt/providers/league/active_league/active_league_provider.dart';
import 'package:dgputt/providers/profile_provider.dart';
import 'package:dgputt/providers/setting_provider.dart';
import 'package:dgputt/screens/league/views/event/components/share/league_event_card_dialog.dart';
import 'package:dgputt/screens/league/views/event/components/share/league_event_share.dart';
import 'package:dgputt/services/countries/countries.dart';
import 'package:dgputt/services/league/cornhole_match_service.dart';
import 'package:dgputt/services/league/cornhole_standings_service.dart';
import 'package:dgputt/services/league/league_event_card_service.dart';
import 'package:dgputt/services/league/league_last_rated_event_service.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// What looking a candidate event up produced.
///
/// A card and "there is no card for this player" are both final answers; a
/// read that failed is not. Collapsing the three into a null was enough to
/// burn the card: a moment without network marked the event seen, and it was
/// never offered again on that device.
enum LeagueEventCardStatus {
  /// The player's card is ready to show.
  ready,

  /// The player did not take part, or the event is gone. Nothing to show,
  /// now or ever.
  ineligible,

  /// The event could not be read or parsed. Worth another try.
  failed,
}

/// The result of looking up one candidate event.
class LeagueEventCardLookup {
  const LeagueEventCardLookup.ready(LeagueEventCardData this.card)
    : status = LeagueEventCardStatus.ready;

  const LeagueEventCardLookup.ineligible()
    : status = LeagueEventCardStatus.ineligible,
      card = null;

  const LeagueEventCardLookup.failed()
    : status = LeagueEventCardStatus.failed,
      card = null;

  final LeagueEventCardStatus status;
  final LeagueEventCardData? card;

  /// Whether the candidate is settled, so it need never be loaded again.
  bool get isFinal => status != LeagueEventCardStatus.failed;
}

/// Decides whether a league event result card is due, and shows it.
///
/// A player has no index from themselves to their events, so discovery runs
/// through the leagues they follow: each league caches its most recently rated
/// event, and only that one candidate is ever loaded in full.
///
/// Safe to call on every app open. A player who follows no league, or whose
/// leagues have nothing new, costs one small read per followed league.
class LeagueEventCardTrigger {
  const LeagueEventCardTrigger();

  static const String _prefsKey = 'leagueEventCardShown';

  /// Cards remembered per player. Capped so the list cannot grow forever; a
  /// player who somehow comes back to a card older than this sees it once
  /// more, which is a far better failure than an unbounded preference.
  static const int _maxRemembered = 50;

  static String prefsKeyForUser(String uid) => '$_prefsKey:$uid';

  /// Marks a card seen, keeping the most recent [_maxRemembered] entries.
  static List<String> rememberShown(List<String> seen, String eventId) {
    final List<String> next = <String>[
      ...seen.where((String id) => id != eventId),
      eventId,
    ];
    if (next.length <= _maxRemembered) return next;
    return next.sublist(next.length - _maxRemembered);
  }

  /// The candidate to show: the most recently rated unseen event.
  ///
  /// Pure, so the choice between several followed leagues is testable.
  static LastRatedEvent? pickCandidate(
    List<LastRatedEvent> candidates,
    List<String> seen,
  ) {
    final List<LastRatedEvent> unseen = <LastRatedEvent>[
      for (final LastRatedEvent c in candidates)
        if (!seen.contains(c.eventId)) c,
    ];
    if (unseen.isEmpty) return null;
    unseen.sort((a, b) {
      final DateTime aAt =
          a.finishedAt ?? DateTime.fromMillisecondsSinceEpoch(0);
      final DateTime bAt =
          b.finishedAt ?? DateTime.fromMillisecondsSinceEpoch(0);
      return bAt.compareTo(aAt);
    });
    return unseen.first;
  }

  /// Show the player's card for a newly rated event, if one is due.
  Future<void> showIfDue(BuildContext context) async {
    final String? uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;

    // Read from context before the first await; everything after this is I/O.
    final List<String> distanceLabels = context.read<SettingsProvider>().dst;
    final String flag = getCountryFlag(
      context.read<ProfileProvider>().country ?? '',
    );

    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final String prefsKey = prefsKeyForUser(uid);
    final List<String> seen = prefs.getStringList(prefsKey) ?? <String>[];

    final List<String> leagueIds = await _followedLeagueIds(uid);
    if (leagueIds.isEmpty) return;

    final LeagueLastRatedEventService cache = LeagueLastRatedEventService();
    final List<LastRatedEvent?> pointers = await Future.wait(
      <Future<LastRatedEvent?>>[
        for (final String id in leagueIds) cache.tryRead(id),
      ],
    );
    final LastRatedEvent? candidate = pickCandidate(
      pointers.whereType<LastRatedEvent>().toList(),
      seen,
    );
    if (candidate == null) return;

    // Only now is a whole event loaded, and only ever one.
    final LeagueEventCardLookup lookup = await _buildCard(
      uid: uid,
      candidate: candidate,
      distanceLabels: distanceLabels,
      flag: flag,
    );
    // A read that failed is left unseen, so the next open tries it again.
    if (!lookup.isFinal) return;

    if (!context.mounted) return;
    if (FirebaseAuth.instance.currentUser?.uid != uid) return;

    if (lookup.card != null) {
      await LeagueEventCardDialog.show(context, lookup.card!);
    }
    // Settled either way: shown, or the player did not take part. Marking it
    // seen keeps the next open from reloading it to reach the same answer.
    await prefs.setStringList(prefsKey, rememberShown(seen, candidate.eventId));
  }

  Future<List<String>> _followedLeagueIds(String uid) async {
    try {
      final DataSnapshot snapshot = await FirebaseDatabase.instance
          .ref('_users/$uid/favouriteLeagues')
          .get();
      if (snapshot.value is! Map) return const <String>[];
      return Map<dynamic, dynamic>.from(snapshot.value! as Map).keys
          .map((dynamic k) => k.toString())
          .toList();
    } catch (_) {
      return const <String>[];
    }
  }

  /// Loads the candidate and builds this player's card, if they have one.
  ///
  /// Separates "no card for this player" from "could not read the event", so
  /// only the first is allowed to settle the candidate for good.
  Future<LeagueEventCardLookup> _buildCard({
    required String uid,
    required LastRatedEvent candidate,
    required List<String> distanceLabels,
    required String flag,
  }) async {
    try {
      // The league's own name titles the card, so it is read alongside the
      // event rather than after it.
      final List<DataSnapshot> snapshots = await Future.wait(
        <Future<DataSnapshot>>[
          FirebaseDatabase.instance
              .ref('_leagues/${candidate.leagueId}/events/${candidate.eventId}')
              .get(),
          FirebaseDatabase.instance
              .ref('_leagues/${candidate.leagueId}/title')
              .get(),
        ],
      );
      final DataSnapshot snapshot = snapshots.first;
      final String? leagueName = snapshots.last.value?.toString();
      // The pointer outlived the event: there will never be a card for it.
      if (snapshot.value is! Map) {
        return const LeagueEventCardLookup.ineligible();
      }

      final Map<String, dynamic> raw = Map<String, dynamic>.from(
        snapshot.value! as Map,
      );
      final LeagueEvent event = LeagueEvent.fromJson(raw);
      if (raw['_players'] is! Map) {
        return const LeagueEventCardLookup.ineligible();
      }
      final Map<dynamic, dynamic> playersRaw = Map<dynamic, dynamic>.from(
        raw['_players'] as Map,
      );
      if (!playersRaw.containsKey(uid)) {
        return const LeagueEventCardLookup.ineligible();
      }

      if (event.format == EventFormat.cornhole) {
        final LeagueEventCardData? cornholeCard = _buildCornholeCard(
          uid: uid,
          candidate: candidate,
          event: event,
          leagueName: leagueName,
          raw: raw,
          playersRaw: playersRaw,
          distanceLabels: distanceLabels,
          flag: flag,
        );
        return cornholeCard == null
            ? const LeagueEventCardLookup.ineligible()
            : LeagueEventCardLookup.ready(cornholeCard);
      }

      final List<Round> rounds = LeagueEventCardService.roundsFrom(
        (playersRaw[uid] as Map)['rounds'],
      );
      final Map<String, int> places = LeagueEventCardService.placesFromTotals(
        LeagueEventCardService.totalHitsByUid(playersRaw),
      );

      final LeagueEventCardData? card = LeagueEventCardService.buildForPlayer(
        eventId: candidate.eventId,
        eventTitle: event.title ?? candidate.title,
        format: event.format,
        leagueName: leagueName,
        isSingleEvent:
            candidate.leagueId ==
            ActiveLeagueProvider.standaloneSingleEventsLeagueId,
        rounds: rounds,
        place: places[uid] ?? 0,
        fieldSize: playersRaw.length,
        date:
            DateTime.tryParse(event.date ?? '') ??
            candidate.finishedAt ??
            DateTime.now(),
        distanceLabel: LeagueEventCardService.rangeLabel(
          format: event.format ?? EventFormat.stormputt,
          distanceLabels: distanceLabels,
          dstIndex: event.sharedDstIndex,
        ),
        flag: flag,
      );
      return card == null
          ? const LeagueEventCardLookup.ineligible()
          : LeagueEventCardLookup.ready(card);
    } catch (_) {
      // A failed read or a malformed node: retryable, never settled.
      return const LeagueEventCardLookup.failed();
    }
  }

  /// The cornhole card for a player, read straight from the event snapshot.
  ///
  /// Cornhole keeps nothing on a player's event round but a finished flag, so
  /// this goes to the matches through [CornholeStandingsService] - the same
  /// tally the cornhole leaderboard ranks by.
  LeagueEventCardData? _buildCornholeCard({
    required String uid,
    required LastRatedEvent candidate,
    required LeagueEvent event,
    required String? leagueName,
    required Map<String, dynamic> raw,
    required Map<dynamic, dynamic> playersRaw,
    required List<String> distanceLabels,
    required String flag,
  }) {
    final bool isDoubles = event.playerMode == PlayerMode.doubles;
    // Floating teams dissolve each round, so their events are tallied per
    // player and a player's own uid is the entrant.
    final bool floatingTeams =
        isDoubles &&
        event.format == EventFormat.cornhole &&
        event.doublesPairingMode == DoublesPairingMode.float;
    final bool teamEntrants = isDoubles && !floatingTeams;
    final Map<String, String> memberToPair = <String, String>{};
    final Set<String> entrants = <String>{};
    String? myEntrantUid;

    for (final MapEntry<dynamic, dynamic> entry in playersRaw.entries) {
      if (entry.value is! Map) continue;
      final Map<dynamic, dynamic> player = Map<dynamic, dynamic>.from(
        entry.value as Map,
      );
      final String memberUid = (player['uid'] ?? entry.key).toString();
      final String pairId = player['pairId']?.toString() ?? '';
      final String entrantUid = (teamEntrants && pairId.isNotEmpty)
          ? pairId
          : memberUid;
      if (teamEntrants && pairId.isNotEmpty) memberToPair[memberUid] = pairId;
      if (entrantUid.isNotEmpty) entrants.add(entrantUid);
      if (memberUid == uid) myEntrantUid = entrantUid;
    }
    if (myEntrantUid == null) return null;

    final CornholeStandings standings = CornholeStandingsService.build(
      entrantUids: entrants,
      // parseMatches is pure; the ref is only what the service is built with.
      matchesPerRound: CornholeMatchService(
        eventRef: FirebaseDatabase.instance.ref(
          '_leagues/${candidate.leagueId}/events/${candidate.eventId}',
        ),
      ).parseMatches(raw['matches']),
      memberToPair: memberToPair,
      isDoubles: isDoubles,
      floatingTeams: floatingTeams,
    );

    return LeagueEventCardService.buildForCornholeEntrant(
      eventId: candidate.eventId,
      eventTitle: event.title ?? candidate.title,
      standing: standings[myEntrantUid],
      place: standings.placeOf(myEntrantUid),
      fieldSize: entrants.length,
      leagueName: leagueName,
      isSingleEvent:
          candidate.leagueId ==
          ActiveLeagueProvider.standaloneSingleEventsLeagueId,
      date:
          DateTime.tryParse(event.date ?? '') ??
          candidate.finishedAt ??
          DateTime.now(),
      distanceLabel: LeagueEventCardService.rangeLabel(
        format: EventFormat.cornhole,
        distanceLabels: distanceLabels,
        dstIndex: event.sharedDstIndex,
      ),
      flag: flag,
    );
  }
}
