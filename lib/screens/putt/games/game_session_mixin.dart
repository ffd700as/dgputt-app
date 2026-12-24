import 'package:dgputt/components/games/share/share_card_data.dart';
import 'package:dgputt/components/games/share/share_sheet.dart';
import 'package:dgputt/components/success_snackbar.dart';
import 'package:dgputt/providers/profile_provider.dart';
import 'package:dgputt/screens/home/home.dart';
import 'package:dgputt/services/countries/countries.dart';
import 'package:dgputt/services/data/db_service.dart';
import 'package:dgputt/services/data/recap_trigger.dart';
import 'package:dgputt/services/data/session_highlight_service.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// Shared finish-flow plumbing for the putt game screens.
///
/// Centralises the parts that were copy-pasted across every game with a share
/// card: loading the player's pre-round stats snapshot, resolving the
/// nationality flag from the global [ProfileProvider], and the
/// save → (optional) share preview → home navigation. Games mix this in and
/// supply only their game-specific save closure and [ShareCardData].
mixin GameSessionMixin<T extends StatefulWidget> on State<T> {
  /// Player stats snapshot, loaded *before* this session is saved so the
  /// highlight badge (PB / best-this-month / milestone / …) reflects the
  /// previous state rather than the round just played.
  Map? sessionStats;

  DateTime? _sessionDate;

  /// When this round happened, fixed the first time it is asked for and held
  /// for the rest of the finish flow.
  ///
  /// The summary, the highlight badge and the share card all date the same
  /// round, and each calling `DateTime.now()` for itself means a round finished
  /// near midnight can be filed under two different days by its own summary.
  /// Cleared by [loadSessionStats], so playing again starts a new round's date.
  DateTime get sessionDate => _sessionDate ??= DateTime.now();

  /// Nationality flag emoji resolved at session start (see [nationalityFlag]).
  String _flag = '';

  /// Load the player's stats snapshot and nationality flag. Call once from
  /// `initState`.
  Future<void> loadSessionStats() async {
    // Read the provider before the first await - it's a plain `read`, valid in
    // `initState`, and keeps the context out of the async gap.
    final loadedCountry = _profileCountry;
    final stats = await SessionHighlightService().loadStats();
    final country = loadedCountry ?? await DbService().fetchUserCountry();
    if (!mounted) return;
    setState(() {
      sessionStats = stats;
      _flag = getCountryFlag(country ?? '');
      // A fresh snapshot means a fresh round - the one just stored is behind
      // us, and the next one is dated when it finishes, not when this did.
      _sessionDate = null;
    });
  }

  /// The player's nationality flag emoji, shown on the share card. Empty when
  /// no nationality is set.
  ///
  /// Resolved once at session start rather than read from [ProfileProvider] at
  /// finish time: that provider is registered lazily and fills `country` from
  /// an async RTDB fetch, so a game reached without visiting a profile-reading
  /// screen first would build its card while `country` is still null and drop
  /// the flag. The provider is still preferred when it already holds the
  /// value - the `_users/{uid}/country` read is only the fallback.
  String get nationalityFlag =>
      _flag.isNotEmpty ? _flag : getCountryFlag(_profileCountry ?? '');

  /// The profile's country when the global profile has already loaded it.
  String? get _profileCountry {
    final country = context.read<ProfileProvider>().country;
    return (country != null && country.isNotEmpty) ? country : null;
  }

  /// Save the round with [save]; only on success continue. When [shareData] is
  /// given, open the share preview and return home once it's dismissed;
  /// otherwise show the saved confirmation and return home. Never navigates
  /// away from a round that failed to save (the error is surfaced by the save
  /// itself), so a share card always represents a stored result.
  Future<void> finishSession({
    required Future<bool> Function() save,
    ShareCardData? shareData,
  }) async {
    final ok = await save();
    if (!mounted || !ok) return;
    if (shareData != null) {
      await ShareSheet.forData(context, data: shareData);
      if (!mounted) return;
    } else {
      showSuccessSnackbar('Success', 'Score saved', context);
    }
    navigateHome();
  }

  /// Save the round with [save], then start the same game over via [restart] -
  /// same setup, back at the first score entry. Stays on the game screen, so a
  /// failed save leaves the finished result intact to retry.
  ///
  /// The stats snapshot is reloaded afterwards so the next round's highlight
  /// badge is measured against the round just stored.
  Future<void> finishSessionAndRestart({
    required Future<bool> Function() save,
    required VoidCallback restart,
  }) async {
    final ok = await save();
    if (!mounted || !ok) return;
    restart();
    showSuccessSnackbar('Success', 'Score saved', context);
    await prepareNextRound();
  }

  /// After a saved round when staying on the game screen: refresh the stats
  /// snapshot, and show today's recap if the round made it due. On the way home
  /// it is [Home] that shows it.
  Future<void> prepareNextRound() => Future.wait([
    loadSessionStats(),
    const RecapTrigger().showTodayIfDue(context),
  ]);

  /// Return to the Home screen after a saved round, clearing the game route stack.
  void navigateHome() {
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(
        builder: (_) => const Home(btmNavBarIndex: 2, gameSaved: true),
      ),
      (route) => false,
    );
  }
}

/// The standard finish flow, for a game whose round is stored, shared and
/// restarted the way every other one's is.
///
/// A game states only what it alone knows - how to store the round, what card
/// it posts as, how to reset for another - and gets the three summary-panel
/// callbacks from here, so the wiring between the panel and the flow is written
/// once instead of once per game.
///
/// Cornhole and aim run finish flows of their own (a saved-match guard, an
/// error path, their own summaries) and deliberately stay off this.
mixin GameRoundActions<T extends StatefulWidget> on GameSessionMixin<T> {
  /// Store the round. Reports whether it landed - the flow goes no further if
  /// it didn't, so a share card always represents a stored result.
  Future<bool> saveRound();

  /// The card this round posts as.
  ShareCardData buildShareData();

  /// Reset the scoring state for another round from the same setup.
  void restartRound();

  /// Store the round, then leave for home.
  void saveAndFinish() => finishSession(save: saveRound);

  /// Store the round, then open the share preview on the way home.
  void saveAndShare() =>
      finishSession(save: saveRound, shareData: buildShareData());

  /// Store the round, then set up the next one without leaving.
  void saveAndPlayAgain() =>
      finishSessionAndRestart(save: saveRound, restart: restartRound);
}
