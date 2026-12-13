import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// A day's record against one opponent.
class CornholeDayRecord {
  const CornholeDayRecord({this.wins = 0, this.losses = 0});

  final int wins;
  final int losses;

  int get matches => wins + losses;

  CornholeDayRecord plus({required bool won}) => CornholeDayRecord(
    wins: wins + (won ? 1 : 0),
    losses: losses + (won ? 0 : 1),
  );

  /// "2–1", with an en dash, as a score line is written.
  String get score => '$wins–$losses';
}

/// Today's cornhole results, per opponent.
///
/// Deliberately only ever today's. A day's worth of matches is the span over
/// which "am I beating Sam" is a live question - carrying it further would
/// make a record the player cannot reset by coming back tomorrow, which is a
/// different, heavier promise than this card wants to make.
class CornholeDayStandings {
  const CornholeDayStandings(this.records);

  static const CornholeDayStandings empty = CornholeDayStandings({});

  /// Keyed by [Opponent.dbIndex]; opponents not yet played today are absent.
  final Map<int, CornholeDayRecord> records;

  int get matches =>
      records.values.fold(0, (total, record) => total + record.matches);

  int get wins =>
      records.values.fold(0, (total, record) => total + record.wins);

  int get losses =>
      records.values.fold(0, (total, record) => total + record.losses);

  CornholeDayRecord recordFor(int opponent) =>
      records[opponent] ?? const CornholeDayRecord();

  /// This standings table with one more result folded in, without storing it.
  ///
  /// Lets the summary count the match on screen before it is saved, so the
  /// card never shows a table that disagrees with the result above it.
  CornholeDayStandings plus({required int opponent, required bool won}) =>
      CornholeDayStandings({
        ...records,
        opponent: recordFor(opponent).plus(won: won),
      });
}

/// Stores the day's cornhole results on the device.
///
/// One key, overwritten as the day goes and reset the first time it is read
/// on a new day - there is no history to keep here, so nothing accumulates.
/// Local rather than in the round data: this is a scoreboard for the session
/// the player is in, and it should survive leaving the game screen but
/// nothing more.
class CornholeDayService {
  const CornholeDayService();

  static const String storageKey = 'cornhole_day_standings';

  /// Today's standings, or [CornholeDayStandings.empty] when the stored day
  /// is not [today] - a stale day is simply ignored and overwritten on the
  /// next save.
  Future<CornholeDayStandings> load(DateTime today) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return _decode(prefs.getString(storageKey), today);
    } catch (_) {
      // A scoreboard is not worth failing a summary over.
      return CornholeDayStandings.empty;
    }
  }

  /// Add a result and return the updated standings.
  Future<CornholeDayStandings> record({
    required int opponent,
    required bool won,
    required DateTime today,
  }) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final updated = _decode(
        prefs.getString(storageKey),
        today,
      ).plus(opponent: opponent, won: won);
      await prefs.setString(storageKey, _encode(updated, today));
      return updated;
    } catch (_) {
      return CornholeDayStandings.empty;
    }
  }

  static String _dayKey(DateTime date) =>
      '${date.year}-${date.month}-${date.day}';

  static String _encode(CornholeDayStandings standings, DateTime today) =>
      jsonEncode({
        'day': _dayKey(today),
        'records': {
          for (final entry in standings.records.entries)
            '${entry.key}': {'w': entry.value.wins, 'l': entry.value.losses},
        },
      });

  static CornholeDayStandings _decode(String? stored, DateTime today) {
    if (stored == null) return CornholeDayStandings.empty;
    final dynamic decoded;
    try {
      decoded = jsonDecode(stored);
    } catch (_) {
      return CornholeDayStandings.empty;
    }
    if (decoded is! Map) return CornholeDayStandings.empty;
    if (decoded['day'] != _dayKey(today)) return CornholeDayStandings.empty;

    final records = decoded['records'];
    if (records is! Map) return CornholeDayStandings.empty;
    final parsed = <int, CornholeDayRecord>{};
    for (final entry in records.entries) {
      final opponent = int.tryParse('${entry.key}');
      final value = entry.value;
      if (opponent == null || value is! Map) continue;
      final wins = value['w'];
      final losses = value['l'];
      parsed[opponent] = CornholeDayRecord(
        wins: wins is num ? wins.toInt() : 0,
        losses: losses is num ? losses.toInt() : 0,
      );
    }
    return CornholeDayStandings(parsed);
  }
}
