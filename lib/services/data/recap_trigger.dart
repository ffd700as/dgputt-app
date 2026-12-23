import 'package:dgputt/components/progress/recap_dialog.dart';
import 'package:dgputt/models/recap.dart';
import 'package:dgputt/providers/progress_provider.dart';
import 'package:dgputt/providers/setting_provider.dart';
import 'package:dgputt/services/data/recap_service.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Decides which recaps are current and whether their popup is due, and shows
/// it.
///
/// The monthly recap covers the month that just ended, so it pops up once on
/// the first app open after the month turns. The yearly one does the same for
/// the year that just ended, but only through January.
class RecapTrigger {
  const RecapTrigger();

  static String prefsKeyForUser(RecapPeriod period, String uid) =>
      '${_prefsKey(period)}:$uid';

  static String _prefsKey(RecapPeriod period) => switch (period) {
    RecapPeriod.month => 'monthlyRecapShownFor',
    RecapPeriod.year => 'yearlyRecapShownFor',
  };

  /// The finished periods with a recap to offer on [now], in the order they
  /// are shown: last year through January, and always last month.
  static List<RecapPeriod> finishedPeriods(DateTime now) => [
    if (now.month == DateTime.january) RecapPeriod.year,
    RecapPeriod.month,
  ];

  /// Show the recaps that are due and qualify, one after the other.
  ///
  /// Safe to call on every app open: once the current recaps have been handled
  /// it returns without touching the network.
  Future<void> showIfDue(BuildContext context) async {
    final now = DateTime.now();
    for (final period in finishedPeriods(now)) {
      if (!context.mounted) return;
      await _showFinishedIfDue(context, period, period.before(now));
    }
  }

  Future<void> _showFinishedIfDue(
    BuildContext context,
    RecapPeriod period,
    DateTime start,
  ) async {
    final String? uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;
    final progress = context.read<ProgressProvider>();
    final dst = context.read<SettingsProvider>().dst;

    final prefs = await SharedPreferences.getInstance();
    final prefsKey = prefsKeyForUser(period, uid);
    final key = period.keyFor(start);
    if (prefs.getString(prefsKey) == key) return;

    final recap = await _build(progress, dst, period, start);
    if (FirebaseAuth.instance.currentUser?.uid != uid) return;
    // A period whose stats failed to load is left unmarked so the next open
    // retries; one that loaded but missed the volume gate is marked, so we
    // don't refetch for a verdict that can't change. An empty tree counts as a
    // failure rather than a verdict: a read that lands before the database is
    // ready looks exactly like a player with no stats, and marking on it would
    // spend the period's one showing on a race the app lost.
    final totals = progress.totalUserData;
    if (recap == null) {
      if (totals != null && totals.isNotEmpty) {
        await prefs.setString(prefsKey, key);
      }
      return;
    }

    // Marked only once it has actually been on screen. Marking before that
    // would spend the period's one showing on a screen the player never saw -
    // if the app was dismissed while the stats loaded, say.
    if (!context.mounted) return;
    await RecapDialog.show(context, recap);
    await prefs.setString(prefsKey, key);
  }

  /// The recaps the progress tab offers on [now], loading the totals tree if
  /// needed. Periods with too little putting to be worth showing are left out.
  Future<List<Recap>> loadCurrent(
    BuildContext context, {
    required DateTime now,
  }) async {
    final progress = context.read<ProgressProvider>();
    final dst = context.read<SettingsProvider>().dst;
    return [
      for (final period in finishedPeriods(now))
        ?await _build(progress, dst, period, period.before(now)),
    ];
  }

  Future<Recap?> _build(
    ProgressProvider progress,
    List<String> dst,
    RecapPeriod period,
    DateTime start,
  ) async {
    await progress.ensureTotalUserData();
    return const RecapService().buildFor(
      totalUserData: progress.totalUserData,
      dst: dst,
      date: start,
      period: period,
    );
  }
}
