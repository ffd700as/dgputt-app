import 'package:dgputt/models/format_config.dart';
import 'package:dgputt/models/league_event_enums.dart';
import 'package:dgputt/models/league_models.dart';
import 'package:dgputt/utils/futures.dart';

/// Hits and putts added up, in all and per distance.
class PuttTotals {
  int hits = 0;
  int putts = 0;

  /// Rounds and matches the putts come from.
  int rounds = 0;

  /// Putts from a known distance, in any format. Indexed like the app's
  /// standard distances: 0 is 4 m, 11 is 15 m.
  final List<int> hitsPerDst = List<int>.filled(
    FormatConfig.standardDistanceCount,
    0,
  );
  final List<int> puttsPerDst = List<int>.filled(
    FormatConfig.standardDistanceCount,
    0,
  );

  double? get hitPercent => putts > 0 ? hits / putts * 100 : null;

  // The same formulas as the Progress tab. Null until there are putts from
  // every distance the score is made of.
  double? get c1Core => c1CoreScore(hitsPerDst, puttsPerDst);
  double? get c1Edge => c1EdgeScore(hitsPerDst, puttsPerDst);
  double? get c1x => c1xScore(hitsPerDst, puttsPerDst);

  bool get hasDistances => puttsPerDst.any((p) => p > 0);

  void add(int hits, int putts, List<DistancePutts> distances) {
    this.hits += hits;
    this.putts += putts;
    if (putts > 0) rounds++;
    for (final DistancePutts d in distances) {
      hitsPerDst[d.index] += d.hits;
      puttsPerDst[d.index] += d.putts;
    }
  }
}

/// Putts from one standard distance.
typedef DistancePutts = ({int index, int hits, int putts});

/// One event the player putted in, next to everyone in it.
class EventPutts {
  EventPutts(this.event);

  final LeagueEvent event;
  final PuttTotals player = PuttTotals();

  /// Every putt in the event, the player's own included.
  final PuttTotals field = PuttTotals();
}

/// One player's numbers next to those of the whole league.
class LeagueStatsTotals {
  PuttTotals player = PuttTotals();

  /// Every putt in the league, the player's own included.
  final PuttTotals league = PuttTotals();

  /// Everyone who has putted, by uid.
  final Map<String, PuttTotals> byUid = <String, PuttTotals>{};

  /// Events the player has putted in.
  final List<EventPutts> events = <EventPutts>[];

  /// Cornhole matches the player has played against each opponent, by uid.
  final Map<String, int> met = <String, int>{};
}

/// Adds up the putts of a set of league events.
///
/// Putts live in two places: in each player's rounds, or, for Cornhole and
/// brackets, in the matches.
class LeagueStatsTotalsService {
  const LeagueStatsTotalsService._();

  static const String _bye = 'BYE';

  /// [matches] is the raw `matches` node of each event, by event id.
  static LeagueStatsTotals of({
    required Iterable<LeagueEvent> events,
    required Map<String, Object?> matches,
    required String uid,
  }) {
    final LeagueStatsTotals totals = LeagueStatsTotals();
    for (final LeagueEvent event in events) {
      final EventPutts here = EventPutts(event);
      void add(String who, int hits, int putts, List<DistancePutts> distances) {
        for (final PuttTotals t in [
          totals.league,
          totals.byUid.putIfAbsent(who, PuttTotals.new),
          here.field,
          if (who == uid) here.player,
        ]) {
          t.add(hits, putts, distances);
        }
      }

      if (event.format == EventFormat.cornhole ||
          event.eventType == EventType.bracket) {
        _addMatches(event, matches[event.id], add, uid, totals.met);
      } else {
        _addRounds(event, add);
      }
      if (here.player.putts > 0) totals.events.add(here);
    }
    totals.player = totals.byUid[uid] ?? totals.player;
    return totals;
  }

  static void _addRounds(LeagueEvent event, _Add add) {
    event.players?.forEach((uid, player) {
      if (player is! Map) return;
      for (final (int index, Object? round) in _indexed(player['rounds'])) {
        if (round is! Map) continue;
        // Left out here as in the rest of the Stats tab.
        if (_isTrue(round['dns']) || _isTrue(round['dnf'])) continue;
        if (event.format == EventFormat.stations) {
          // `hits` holds the points in Stations, not the putts made.
          final List<int> hits = _ints(round['hitsPerSequence']);
          final List<int> putts = _ints(round['puttsPerSequence']);
          add(
            uid,
            _sum(hits),
            _sum(putts),
            _stationDistances(event.formatConfigForRound(index), hits, putts),
          );
        } else {
          add(
            uid,
            _int(round['hits']),
            _int(round['putts']),
            _stormputtDistances(
              _ints(round['hitsPerDst']),
              _ints(round['puttsPerDst']),
            ),
          );
        }
      }
    });
  }

  static void _addMatches(
    LeagueEvent event,
    Object? tree,
    _Add add,
    String me,
    Map<String, int> met,
  ) {
    final bool cornhole = event.format == EventFormat.cornhole;
    for (final (int index, Object? round) in _indexed(tree)) {
      for (final Map match in _maps(round)) {
        final List<Map> sides = [
          for (final String key in const ['player1', 'player2'])
            if (match[key] is Map) match[key] as Map,
        ];
        if (sides.length < 2 || sides.any((s) => s['uid'] == _bye)) continue;
        // A Cornhole match nobody scored in was given away, not played.
        if (cornhole && sides.every((s) => _int(s['score']) == 0)) continue;
        final List<List<Map>> teams = [
          for (final Map side in sides)
            if (_maps(side['members']).toList() case final List<Map> members)
              members.isEmpty ? [side] : members,
        ];
        for (final Map player in teams.expand((t) => t)) {
          _addMatchPlayer(event, index, player, add);
        }
        final int mine = teams.indexWhere((t) => t.any((p) => p['uid'] == me));
        if (cornhole && mine >= 0) {
          for (final Map player in teams[1 - mine]) {
            final String uid = player['uid']?.toString() ?? '';
            if (uid.isNotEmpty) met[uid] = (met[uid] ?? 0) + 1;
          }
        }
      }
    }
  }

  static void _addMatchPlayer(
    LeagueEvent event,
    int roundIndex,
    Map player,
    _Add add,
  ) {
    final String uid = player['uid']?.toString() ?? '';
    if (uid.isEmpty || uid == _bye) return;
    final List<int> hits = _ints(player['sequences']);
    if (event.format == EventFormat.cornhole) {
      // Two putts per set, all from the round's distance; only the hits are
      // stored.
      final List<int> sets = hits.where((h) => h >= 0 && h <= 2).toList();
      final int made = _sum(sets);
      final int putts = sets.length * 2;
      final int? index = _known(event.roundValueFor(roundIndex));
      add(uid, made, putts, [
        if (index != null) (index: index, hits: made, putts: putts),
      ]);
      return;
    }
    final List<int> putts = _ints(player['puttsPerSequence']);
    add(
      uid,
      _sum(hits),
      _sum(putts),
      event.format == EventFormat.stormputt
          // The first station is at the second distance (5 m).
          ? _stormputtDistances([0, ...hits], [0, ...putts])
          : _stationDistances(
              event.formatConfigForRound(roundIndex),
              hits,
              putts,
            ),
    );
  }

  /// StormPutt is putted from 5 to 10 m, index 1 to 6.
  static List<DistancePutts> _stormputtDistances(
    List<int> hits,
    List<int> putts,
  ) => [
    for (int i = 1; i <= 6 && i < putts.length; i++)
      (index: i, hits: i < hits.length ? hits[i] : 0, putts: putts[i]),
  ];

  /// Stations putted from a distance the app has. Stations without one, or
  /// with a typed distance far from all of them, are left out.
  static List<DistancePutts> _stationDistances(
    FormatConfig? cfg,
    List<int> hits,
    List<int> putts,
  ) {
    if (cfg == null || cfg.stations.isEmpty) return const [];
    final List<DistancePutts> out = <DistancePutts>[];
    for (int s = 0; s < putts.length; s++) {
      if (putts[s] <= 0) continue;
      final StationDef station = cfg.perPlayerStation
          ? cfg.stations[cfg
                .ownStationAt(hits, putts, s)
                .clamp(0, cfg.stations.length - 1)]
          : cfg.stationAtSequence(s);
      final int? index = switch (cfg.distanceMode) {
        StationDistanceMode.none => null,
        // Increasing Survival can step past the list, where players stay at
        // the longest distance.
        StationDistanceMode.standard =>
          cfg.isIncreasingSurvival &&
                  (station.distanceIndex ?? -1) >=
                      FormatConfig.standardDistanceCount
              ? FormatConfig.standardDistanceCount - 1
              : _known(station.distanceIndex),
        StationDistanceMode.custom => _nearest(
          station.customDistance,
          feet: cfg.distanceUnit != 'meter',
        ),
      };
      if (index == null) continue;
      out.add((
        index: index,
        hits: s < hits.length ? hits[s] : 0,
        putts: putts[s],
      ));
    }
    return out;
  }

  static int? _known(int? index) =>
      index != null && index >= 0 && index < FormatConfig.standardDistanceCount
      ? index
      : null;

  /// The standard distance closest to a typed one; they are 1 m apart from
  /// 4 m up.
  static int? _nearest(String? typed, {required bool feet}) {
    final double? value = double.tryParse(
      (typed ?? '').trim().replaceAll(',', '.'),
    );
    if (value == null || !value.isFinite) return null;
    return _known((feet ? value * 0.3048 : value).round() - 4);
  }

  /// RTDB hands back a list or a map for the same node, depending on its keys.
  static Iterable<Object?> _values(Object? node) => switch (node) {
    final List<Object?> list => list,
    final Map<Object?, Object?> map => map.values,
    _ => const <Object?>[],
  };

  /// The same, with each entry's index: the round it belongs to.
  static Iterable<(int, Object?)> _indexed(Object? node) => switch (node) {
    final List<Object?> list => list.indexed,
    final Map<Object?, Object?> map => [
      for (final MapEntry<Object?, Object?> e in map.entries)
        (int.tryParse('${e.key}') ?? 0, e.value),
    ],
    _ => const <(int, Object?)>[],
  };

  static Iterable<Map> _maps(Object? node) => _values(node).whereType<Map>();

  static List<int> _ints(Object? node) =>
      node is List ? node.map(_int).toList() : const <int>[];

  static int _int(Object? v) =>
      v is num ? v.toInt() : (v is String ? int.tryParse(v) ?? 0 : 0);

  static int _sum(List<int> values) => values.fold(0, (a, b) => a + b);

  static bool _isTrue(Object? v) =>
      v == true || v == 1 || v == 'true' || v == '1';
}

typedef _Add = void Function(
  String uid,
  int hits,
  int putts,
  List<DistancePutts> distances,
);
