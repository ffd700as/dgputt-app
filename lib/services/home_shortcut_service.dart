import 'package:dgputt/models/practice_home.dart';
import 'package:dgputt/models/single_event_models.dart';
import 'package:dgputt/services/compete/compete_match_service.dart';
import 'package:dgputt/services/data/db_service.dart';
import 'package:dgputt/services/league/league_next_event_service.dart';
import 'package:dgputt/utils/custom_game_round.dart';
import 'package:dgputt/utils/stats_array.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';

/// What a shortcut card says right now.
typedef ShortcutInfo = ({String title, String value, String detail});

/// Reads what the shortcut cards on the practice page show.
class HomeShortcutService {
  /// Loads [shortcuts] and hands each to [onLoaded] as it arrives, with null
  /// for one that couldn't be read.
  Future<void> load(
    Iterable<HomeShortcut> shortcuts,
    String uid,
    void Function(HomeShortcut shortcut, ShortcutInfo? info) onLoaded,
  ) async {
    final now = DateTime.now();
    // Read from the rounds and not the totals, which a Cloud Function updates
    // some time after a round is saved.
    late final Future<Object?> rounds = DbService()
        .fetchUserRoundsSince(uid, now.subtract(const Duration(days: 30)))
        .then((snapshot) => snapshot.value);
    await Future.wait([
      for (final shortcut in shortcuts)
        () async {
          ShortcutInfo? info;
          try {
            info = switch (shortcut) {
              HomeShortcut.nextEvent => nextEvent(
                await _followedLeagues(uid, now),
                now,
              ),
              HomeShortcut.c1 => c1(await rounds, now),
              HomeShortcut.week => week(await rounds, now),
              HomeShortcut.challenges => challenges(await _matches(uid)),
              HomeShortcut.round => (
                title: 'Round',
                value: 'Start',
                detail: 'Track a round',
              ),
            };
          } catch (error) {
            debugPrint('Shortcut ${shortcut.name} not loaded: $error');
          }
          onLoaded(shortcut, info);
        }(),
    ]);
  }

  static Future<Object?> _matches(String uid) async =>
      (await CompeteMatchService.userByUserRef(
        FirebaseDatabase.instance.ref(),
        uid,
      ).orderByChild('updatedAt').limitToLast(20).get()).value;

  /// The `_leaguesData` nodes of the leagues [uid] follows.
  static Future<List<Map<Object?, Object?>>> _followedLeagues(
    String uid,
    DateTime now,
  ) async {
    final db = FirebaseDatabase.instance.ref();
    final followed =
        (await db.child('_users/$uid/favouriteLeagues').get()).value;
    if (followed is! Map) return const [];
    // With a listener on the user, the read can return the whole user.
    final ids = followed['favouriteLeagues'] ?? followed;
    if (ids is! Map) return const [];

    Future<Map<Object?, Object?>?> read(String id) async {
      final value = (await db.child('_leaguesData/$id').get()).value;
      return value is Map ? value : null;
    }

    final leagues = await Future.wait([
      for (final id in ids.keys)
        () async {
          final league = await read('$id');
          if (league == null || !_isStale(league, now)) return league;
          // The league's event has been: look for the next, as the leagues
          // page does, once a day.
          await LeagueNextEventService().tryRefreshNextEvent('$id');
          return read('$id');
        }(),
    ]);
    return [for (final league in leagues) ?league];
  }

  static SingleEventInstance? _eventOf(Map<Object?, Object?> league) {
    final event = league[LeagueNextEventService.nextEventKey];
    return event is Map
        ? SingleEventInstance.fromJson(Map<String, dynamic>.from(event))
        : null;
  }

  static bool _isStale(Map<Object?, Object?> league, DateTime now) =>
      LeagueNextEventService.needsRecompute(
        cachedDate: _eventOf(league)?.listDate(now),
        checkedAt: DateTime.tryParse(
          '${league[LeagueNextEventService.nextEventCheckedAtKey]}',
        ),
        now: now,
      );

  /// The soonest event to come in [leagues].
  @visibleForTesting
  static ShortcutInfo nextEvent(
    List<Map<Object?, Object?>> leagues,
    DateTime now,
  ) {
    ({DateTime date, ShortcutInfo info})? soonest;
    for (final league in leagues) {
      final event = _eventOf(league);
      final date = event?.listDate(now);
      if (event == null ||
          date == null ||
          event.finished == true ||
          !LeagueNextEventService.isUpcoming(date, now)) {
        continue;
      }
      if (soonest != null && !date.isBefore(soonest.date)) continue;
      final until = event.listsByEnd(now) ? 'Until ' : '';
      soonest = (
        date: date,
        info: (
          title: '${league['title'] ?? 'League'}',
          value: '$until${_when(date, now)}',
          detail: event.title ?? '',
        ),
      );
    }
    return soonest?.info ??
        (title: 'Next event', value: 'None', detail: 'In leagues you follow');
  }

  static String _when(DateTime date, DateTime now) {
    final days = DateTime.utc(
      date.year,
      date.month,
      date.day,
    ).difference(DateTime.utc(now.year, now.month, now.day)).inDays;
    return switch (days) {
      0 => DateFormat("'Today' HH:mm").format(date),
      < 7 => DateFormat('E HH:mm').format(date),
      _ => DateFormat('d MMM').format(date),
    };
  }

  /// The rounds in [rounds] that count, from [days] days up to [now].
  static List<Map<Object?, Object?>> _recent(
    Object? rounds,
    DateTime now,
    int days,
  ) {
    final from = DateTime(now.year, now.month, now.day - days + 1);
    return [
      if (rounds is Map)
        for (final round in rounds.values)
          if (round is Map &&
              round['isDeleted'] != true &&
              countsInTotals(round) &&
              !(DateTime.tryParse('${round['dateTime']}')?.isBefore(from) ??
                  true))
            round,
    ];
  }

  /// Distances in circle 1: 4 to 10 m.
  static const int _c1Distances = 7;

  @visibleForTesting
  static ShortcutInfo c1(Object? rounds, DateTime now) {
    int hits = 0;
    int putts = 0;
    for (final round in _recent(rounds, now, 30)) {
      for (int i = 0; i < _c1Distances; i++) {
        hits += statsIntAt(round['hitsPerDst'], i) ?? 0;
        putts += statsIntAt(round['puttsPerDst'], i) ?? 0;
      }
    }
    return (
      title: 'C1 putting',
      value: putts == 0 ? '-' : '${(hits / putts * 100).round()}%',
      detail: 'Last 30 days',
    );
  }

  @visibleForTesting
  static ShortcutInfo week(Object? rounds, DateTime now) {
    int putts = 0;
    final days = <String>{};
    for (final round in _recent(rounds, now, 7)) {
      final taken = (round['putts'] as num?)?.toInt() ?? 0;
      if (taken == 0) continue;
      putts += taken;
      days.add('${round['dateTime']}'.substring(0, 10));
    }
    return (
      title: 'Last 7 days',
      value: '$putts ${putts == 1 ? 'putt' : 'putts'}',
      detail: '${days.length} practice ${days.length == 1 ? 'day' : 'days'}',
    );
  }

  @visibleForTesting
  static ShortcutInfo challenges(Object? matches) {
    final open = [
      if (matches is Map)
        for (final match in matches.values)
          if (match is Map) match,
    ];
    final waiting = open
        .where((m) => m['status'] == 'pending' && m['role'] == 'opponent')
        .length;
    if (waiting > 0) {
      return (
        title: 'Challenges',
        value: '$waiting',
        detail: 'Waiting for you',
      );
    }
    final ongoing = open.where((m) => m['status'] == 'active').firstOrNull;
    return ongoing != null
        ? (
            title: 'Match',
            value: 'Ongoing',
            detail: 'vs ${ongoing['otherPlayerName'] ?? 'Unknown'}',
          )
        : (title: 'Challenges', value: 'None', detail: 'Start a match');
  }
}
