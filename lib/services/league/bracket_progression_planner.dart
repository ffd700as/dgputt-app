import 'package:dgputt/utils/map_utils.dart';

/// One slot in a later bracket match that should hold someone else.
class BracketSlotChange {
  const BracketSlotChange({
    required this.roundIndex,
    required this.matchKey,
    required this.sideKey,
    required this.side,
  });

  final int roundIndex;
  final String matchKey;

  /// `player1` or `player2`.
  final String sideKey;

  /// The side to store: the winner who goes through, or an empty slot.
  final Map<String, dynamic> side;

  String get uid => side['uid']?.toString() ?? '';

  /// [match] with this change made, or null when it no longer applies: play
  /// has begun, or the slot already holds the right side. Run on the match as
  /// the database holds it, never on a copy read earlier.
  Map<String, dynamic>? applyTo(Map<String, dynamic> match) {
    if (match['finished'] == true) return null;
    final Map<String, dynamic> current = _map(match[sideKey]);
    if ((current['uid']?.toString() ?? '') == uid) return null;
    if (_sideHasProgress(current)) return null;
    if (uid.isEmpty && _matchHasProgress(match)) return null;
    return <String, dynamic>{
      ...match,
      sideKey: side,
      'finished': false,
      'started': true,
    };
  }
}

/// Works out who belongs in the next matches from the results so far.
class BracketProgressionPlanner {
  const BracketProgressionPlanner();

  /// [tree] as `{round: {matchKey: match}}`, from the stored `matches` node.
  static Map<int, Map<String, Map<String, dynamic>>> parse(Object? tree) {
    final Map<int, Map<String, Map<String, dynamic>>> rounds =
        <int, Map<String, Map<String, dynamic>>>{};
    void add(int? round, Object? raw) {
      if (round == null || raw is! Map) return;
      rounds[round] = <String, Map<String, dynamic>>{
        for (final MapEntry<dynamic, dynamic> e in raw.entries)
          if (e.value is Map) e.key.toString(): _map(e.value),
      };
    }

    if (tree is List) {
      for (int i = 0; i < tree.length; i++) {
        add(i, tree[i]);
      }
    } else if (tree is Map) {
      for (final MapEntry<dynamic, dynamic> e in tree.entries) {
        add(int.tryParse(e.key.toString()), e.value);
      }
    }
    return rounds;
  }

  /// The slots that have to change. Empty when everything is in place, so
  /// phones that all follow the same event don't keep writing.
  List<BracketSlotChange> plan(
    Map<int, Map<String, Map<String, dynamic>>> rounds, {
    required String Function(String uid) displayNameForUid,
  }) {
    final Map<String, (int, String)> placeOf = <String, (int, String)>{
      for (final int r in rounds.keys)
        for (final MapEntry<String, Map<String, dynamic>> e
            in rounds[r]!.entries)
          _idOf(e.key, e.value): (r, e.key),
    };
    final List<BracketSlotChange> out = <BracketSlotChange>[];
    for (final int r in rounds.keys.toList()..sort()) {
      for (final Map<String, dynamic> match in rounds[r]!.values.toList()) {
        final (int, String)? place = placeOf[match['nextMatchId']?.toString()];
        if (place == null) continue;
        final Map<String, dynamic> next = rounds[place.$1]![place.$2]!;
        final bool slotA =
            (match['nextSlot']?.toString() ?? 'A').trim().toUpperCase() == 'A';
        final String winner = winnerUidOf(match) ?? '';
        final BracketSlotChange change = BracketSlotChange(
          roundIndex: place.$1,
          matchKey: place.$2,
          sideKey: slotA ? 'player1' : 'player2',
          side: winner.isEmpty
              ? _emptySide(next[slotA ? 'sourceA' : 'sourceB'])
              : _winnerSide(match, winner, displayNameForUid),
        );
        final Map<String, dynamic>? updated = change.applyTo(next);
        if (updated == null) continue;
        out.add(change);
        // Later rounds build on this one.
        rounds[place.$1]![place.$2] = updated;
      }
    }
    return out;
  }

  /// Who won [match], or null while it is open. A bye is decided at once.
  static String? winnerUidOf(Map<String, dynamic> match) {
    final Map<String, dynamic> p1 = _map(match['player1']);
    final Map<String, dynamic> p2 = _map(match['player2']);
    final String uid1 = p1['uid']?.toString() ?? '';
    final String uid2 = p2['uid']?.toString() ?? '';
    if (uid1 == 'BYE' && uid2.isNotEmpty && uid2 != 'BYE') return uid2;
    if (uid2 == 'BYE' && uid1.isNotEmpty && uid1 != 'BYE') return uid1;
    if (match['finished'] != true) return null;
    if (p1['winner'] == true && uid1.isNotEmpty) return uid1;
    if (p2['winner'] == true && uid2.isNotEmpty) return uid2;
    final num score1 = p1['score'] as num? ?? 0;
    final num score2 = p2['score'] as num? ?? 0;
    if (score1 > score2 && uid1.isNotEmpty) return uid1;
    if (score2 > score1 && uid2.isNotEmpty) return uid2;
    return null;
  }

  static String _idOf(String key, Map<String, dynamic> match) {
    final String id = match['id']?.toString().trim() ?? '';
    return id.isEmpty ? key : id;
  }

  static Map<String, dynamic> _emptySide(Object? source) {
    final String from = source?.toString().trim() ?? '';
    return <String, dynamic>{
      'uid': '',
      'displayName': from.isEmpty ? 'TBD' : 'Winner $from',
      'sequences': <int>[],
      'score': 0,
      'winner': false,
      'members': <Map<String, dynamic>>[],
    };
  }

  static Map<String, dynamic> _winnerSide(
    Map<String, dynamic> match,
    String uid,
    String Function(String uid) displayNameForUid,
  ) {
    final Map<String, dynamic> p1 = _map(match['player1']);
    final Map<String, dynamic> from = p1['uid']?.toString() == uid
        ? p1
        : _map(match['player2']);
    final String stored = from['displayName']?.toString().trim() ?? '';
    final String name = stored.isEmpty ? displayNameForUid(uid) : stored;
    final Object? members = from['members'];
    final List<Map<String, dynamic>> through = <Map<String, dynamic>>[
      if (members is List)
        for (final Map<dynamic, dynamic> m in members.whereType<Map>())
          if ((m['uid']?.toString() ?? '').isNotEmpty)
            <String, dynamic>{
              'uid': m['uid'].toString(),
              'displayName': m['displayName']?.toString() ?? '',
              'sequences': <int>[],
            },
    ];
    return <String, dynamic>{
      'uid': uid,
      'displayName': name,
      'sequences': <int>[],
      'score': 0,
      'winner': false,
      'members': through.isNotEmpty
          ? through
          : <Map<String, dynamic>>[
              <String, dynamic>{
                'uid': uid,
                'displayName': name,
                'sequences': <int>[],
              },
            ],
    };
  }
}

Map<String, dynamic> _map(Object? raw) =>
    raw is Map ? convertKeysToStrings(raw) : <String, dynamic>{};

bool _hasEntries(Object? raw) =>
    raw is List && raw.any((dynamic v) => v != null);

bool _sideHasProgress(Map<String, dynamic> side) {
  if (side['winner'] == true) return true;
  if ((side['score'] as num? ?? 0) != 0) return true;
  if (_hasEntries(side['sequences'])) return true;
  final Object? members = side['members'];
  return members is List &&
      members.whereType<Map>().any(
        (Map<dynamic, dynamic> m) => _hasEntries(m['sequences']),
      );
}

bool _matchHasProgress(Map<String, dynamic> match) =>
    match['finished'] == true ||
    _sideHasProgress(_map(match['player1'])) ||
    _sideHasProgress(_map(match['player2']));
