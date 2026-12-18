import 'package:dgputt/components/progress/monthly_recap_dialog.dart';
import 'package:dgputt/models/monthly_recap.dart';
import 'package:dgputt/providers/progress_provider.dart';
import 'package:dgputt/providers/setting_provider.dart';
import 'package:dgputt/services/data/monthly_recap_service.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Decides whether the monthly recap popup is due, and shows it.
///
/// The recap covers the month that just ended, so it appears once on the first
/// app open after the month turns and never again for that month.
class MonthlyRecapTrigger {
  const MonthlyRecapTrigger();

  static const String _prefsKey = 'monthlyRecapShownFor';

  static String prefsKeyForUser(String uid) => '$_prefsKey:$uid';

  /// The month a recap opened on [now] would cover - the one just finished.
  static DateTime recapMonth(DateTime now) => DateTime(now.year, now.month - 1);

  /// Show the recap for last month if it's due and the month qualifies.
  ///
  /// Safe to call on every app open: once this month's recap has been handled
  /// it returns without touching the network.
  Future<void> showIfDue(BuildContext context) async {
    final String? uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;
    final month = recapMonth(DateTime.now());
    final progress = context.read<ProgressProvider>();
    final dst = context.read<SettingsProvider>().dst;

    final prefs = await SharedPreferences.getInstance();
    final prefsKey = prefsKeyForUser(uid);
    final key = MonthlyRecap.keyFor(month);
    if (prefs.getString(prefsKey) == key) return;

    final recap = await _build(progress, dst, month);
    if (FirebaseAuth.instance.currentUser?.uid != uid) return;
    // A month whose stats failed to load is left unmarked so the next open
    // retries; one that loaded but missed the volume gate is marked, so we
    // don't refetch for a verdict that can't change. An empty tree counts as a
    // failure rather than a verdict: a read that lands before the database is
    // ready looks exactly like a player with no stats, and marking on it would
    // spend the month's one showing on a race the app lost.
    final totals = progress.totalUserData;
    if (recap == null) {
      if (totals != null && totals.isNotEmpty) {
        await prefs.setString(prefsKey, key);
      }
      return;
    }

    // Marked only once it has actually been on screen. Marking before that
    // would spend the month's one showing on a screen the player never saw -
    // if the app was dismissed while the stats loaded, say.
    if (!context.mounted) return;
    await MonthlyRecapDialog.show(context, recap);
    await prefs.setString(prefsKey, key);
  }

  /// Build the recap for [month], loading the totals tree if needed. Returns
  /// null when the month has too little putting to be worth showing.
  Future<MonthlyRecap?> load(BuildContext context, {required DateTime month}) {
    return _build(
      context.read<ProgressProvider>(),
      context.read<SettingsProvider>().dst,
      month,
    );
  }

  Future<MonthlyRecap?> _build(
    ProgressProvider progress,
    List<String> dst,
    DateTime month,
  ) async {
    await progress.ensureTotalUserData();
    return const MonthlyRecapService().buildFor(
      totalUserData: progress.totalUserData,
      dst: dst,
      date: month,
    );
  }
}
