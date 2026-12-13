import 'dart:math';

import 'package:dgputt/models/cornhole_models.dart';
import 'package:dgputt/models/league_event_enums.dart';
import 'package:dgputt/models/round_timer.dart';

/// One round of a finished event, as the TD summary shows it.
class TdRoundSummary {
  const TdRoundSummary({
    required this.roundIndex,
    required this.playTime,
    required this.players,
    required this.putts,
  });

  /// 0-based round index.
  final int roundIndex;

  /// Time the round's clock ran, from `roundTimes/{roundIndex}`. Pauses are
  /// not counted. Null when the round has no stopped timer stored, which is
  /// the case for rounds played before timers existed or never started from
  /// TD Tools.
  final Duration? playTime;

  /// Players who played the round.
  final int players;

  /// Putts taken in the round. Null when the format does not record putts
  /// (Cornhole).
  final int? putts;
}

/// Summary of a finished league event for the TD screen.
class TdEventSummaryData {
  const TdEventSummaryData({
    required this.rounds,
    required this.totalPlayTime,
    required this.timedRounds,
    required this.totalPlayers,
    required this.totalPutts,
    required this.format,
    required this.type,
    required this.playerMode,
    required this.rated,
  });

  final List<TdRoundSummary> rounds;

  /// Sum of the rounds that have a stored play time, or null when none do.
  final Duration? totalPlayTime;

  /// How many rounds [totalPlayTime] is made of.
  final int timedRounds;

  /// Distinct players who played at least one round.
  final int totalPlayers;

  /// Null when the format does not record putts.
  final int? totalPutts;

  final EventFormat format;
  final EventType type;
  final PlayerMode playerMode;
  final bool rated;

  /// True when some rounds have no stored play time, so [totalPlayTime]
  /// covers only part of the event.
  bool get playTimeIsPartial =>
      totalPlayTime != null && timedRounds < rounds.length;
}

/// Builds the TD summary of a finished event from the event's stored data.
///
/// Classic, flex and team events keep each player's putts in
/// `_players/{uid}/rounds/{i}`. Brackets keep them in their matches
/// (`matches/{round}/{matchId}`), and their round indexes come from the
/// match rounds rather than the event's `rounds`, which stays 1.
class LeagueEventTdSummaryService {
  const LeagueEventTdSummaryService._();

  static const String _bye = 'BYE';

  static TdEventSummaryData build({
    required EventFormat format,
    required EventType type,
    PlayerMode playerMode = PlayerMode.singles,
    bool rated = false,
    required int roundCount,
    Map<String, dynamic>? players,
    Map<int, RoundTimer> roundTimers = const {},
    Map<int, List<CornholeMatch>> matchesPerRound = const {},
  }) {
    final bool fromMatches =
        type == EventType.bracket || format == EventFormat.cornhole;
    final bool tracksPutts = format != EventFormat.cornhole;

    final List<_RoundTally> tallies = fromMatches
        ? _tallyMatches(
            matchesPerRound,
            roundCount: type == EventType.bracket ? 0 : roundCount,
          )
        : _tallyPlayerRounds(players, roundCount: roundCount);

    final List<TdRoundSummary> rounds = [];
    final Set<String> everyone = {};
    int totalPutts = 0;
    int totalMs = 0;
    int timedRounds = 0;
    for (int i = 0; i < tallies.length; i++) {
      final _RoundTally tally = tallies[i];
      final Duration? playTime = _playTime(roundTimers[i]);
      if (playTime != null) {
        timedRounds++;
        totalMs += playTime.inMilliseconds;
      }
      everyone.addAll(tally.uids);
      totalPutts += tally.putts;
      rounds.add(
        TdRoundSummary(
          roundIndex: i,
          playTime: playTime,
          players: tally.uids.length,
          putts: tracksPutts ? tally.putts : null,
        ),
      );
    }

    return TdEventSummaryData(
      rounds: rounds,
      totalPlayTime: timedRounds > 0 ? Duration(milliseconds: totalMs) : null,
      timedRounds: timedRounds,
      totalPlayers: everyone.length,
      totalPutts: tracksPutts ? totalPutts : null,
      format: format,
      type: type,
      playerMode: playerMode,
      rated: rated,
    );
  }

  /// A stopped timer's banked time. A timer still running on a finished
  /// event, or one that never banked any time, says nothing reliable.
  static Duration? _playTime(RoundTimer? timer) {
    if (timer == null || timer.isRunning || timer.elapsedMs <= 0) return null;
    return Duration(milliseconds: timer.elapsedMs);
  }

  static List<_RoundTally> _tallyPlayerRounds(
    Map<String, dynamic>? players, {
    required int roundCount,
  }) {
    final List<_RoundTally> tallies = List.generate(
      max(roundCount, 0),
      (_) => _RoundTally(),
    );
    if (players == null) return tallies;

    for (final MapEntry<String, dynamic> entry in players.entries) {
      final Object? player = entry.value;
      if (player is! Map) continue;
      final String uid = player['uid']?.toString() ?? entry.key;
      final Map<int, Map> rounds = _indexedRounds(player['rounds']);
      for (final MapEntry<int, Map> round in rounds.entries) {
        if (round.key < 0 || round.key >= tallies.length) continue;
        if (!_played(round.value)) continue;
        tallies[round.key].uids.add(uid);
        tallies[round.key].putts += _roundPutts(round.value);
      }
    }
    return tallies;
  }

  /// A player's rounds keyed by their stored index. RTDB hands back a list
  /// (with nulls for gaps) or a map keyed by the index as a string.
  static Map<int, Map> _indexedRounds(Object? raw) {
    final Map<int, Map> result = {};
    if (raw is List) {
      for (int i = 0; i < raw.length; i++) {
        final Object? round = raw[i];
        if (round is Map) result[i] = round;
      }
    } else if (raw is Map) {
      raw.forEach((key, round) {
        final int? index = int.tryParse(key.toString());
        if (index != null && round is Map) result[index] = round;
      });
    }
    return result;
  }

  static bool _played(Map round) {
    if (round['dns'] == true) return false;
    return round['finished'] == true || _roundPutts(round) > 0;
  }

  static int _roundPutts(Map round) {
    final Object? putts = round['putts'];
    if (putts is num) return putts.toInt();
    return _sum(round['puttsPerSequence']) +
        _sum(round['tieBreakPuttsPerSequence']);
  }

  static List<_RoundTally> _tallyMatches(
    Map<int, List<CornholeMatch>> matchesPerRound, {
    required int roundCount,
  }) {
    final int fromMatches = matchesPerRound.isEmpty
        ? 0
        : matchesPerRound.keys.reduce(max) + 1;
    final List<_RoundTally> tallies = List.generate(
      max(fromMatches, roundCount),
      (_) => _RoundTally(),
    );
    matchesPerRound.forEach((roundIndex, matches) {
      if (roundIndex < 0 || roundIndex >= tallies.length) return;
      final _RoundTally tally = tallies[roundIndex];
      for (final CornholeMatch match in matches) {
        // A bye is a free pass, not a played match.
        if (_isBye(match.player1) || _isBye(match.player2)) continue;
        _tallySide(match.player1, tally);
        _tallySide(match.player2, tally);
      }
    });
    return tallies;
  }

  static bool _isBye(Map<String, dynamic> side) {
    final String uid = side['uid']?.toString().trim() ?? '';
    return uid == _bye;
  }

  static void _tallySide(Map<String, dynamic> side, _RoundTally tally) {
    final List<Map> members = (side['members'] is List)
        ? (side['members'] as List).whereType<Map>().toList()
        : const <Map>[];
    final bool membersHavePutts = members.any(
      (m) => m['puttsPerSequence'] is List,
    );

    if (members.isEmpty) {
      _addUid(side['uid'], tally);
    } else {
      for (final Map member in members) {
        _addUid(member['uid'], tally);
      }
    }

    if (membersHavePutts) {
      for (final Map member in members) {
        tally.putts += _sum(member['puttsPerSequence']);
      }
    } else {
      tally.putts += _sum(side['puttsPerSequence']);
    }
  }

  static void _addUid(Object? raw, _RoundTally tally) {
    final String uid = raw?.toString().trim() ?? '';
    if (uid.isEmpty || uid == _bye) return;
    tally.uids.add(uid);
  }

  static int _sum(Object? raw) {
    if (raw is! List) return 0;
    int total = 0;
    for (final Object? v in raw) {
      if (v is num) total += v.toInt();
    }
    return total;
  }
}

class _RoundTally {
  final Set<String> uids = {};
  int putts = 0;
}
