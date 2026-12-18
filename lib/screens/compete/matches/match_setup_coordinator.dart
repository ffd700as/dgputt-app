import 'dart:async';
import 'dart:math' as math;

import 'package:dgputt/services/compete/match_challenge_service.dart';
import 'package:dgputt/services/compete/match_setup_service.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:material_ui/material_ui.dart';

enum MatchOpponentEntryMode { challenge, dummy }

class MatchSetupSendResult {
  const MatchSetupSendResult._({this.challenge, this.errorMessage});

  const MatchSetupSendResult.success(PendingChallengeResult challenge)
    : this._(challenge: challenge);

  const MatchSetupSendResult.failure(String errorMessage)
    : this._(errorMessage: errorMessage);

  final PendingChallengeResult? challenge;
  final String? errorMessage;

  bool get isSuccess => challenge != null;
}

class MatchSetupCoordinator {
  MatchSetupCoordinator({required this.db, required this.onChanged});

  final DatabaseReference db;
  final VoidCallback onChanged;
  final TextEditingController searchController = TextEditingController();
  final TextEditingController dummyOpponentController = TextEditingController();

  Timer? _debounce;

  String searchWord = '';
  Future<List<ChallengeableUser>>? recentOpponentsFuture;
  Future<List<ChallengeableUser>>? searchFuture;

  bool loadingSetup = true;
  bool isSendingChallenge = false;
  MatchOpponentEntryMode entryMode = MatchOpponentEntryMode.challenge;
  String playerUid = '';
  String playerName = 'Player 1';
  int playerRating = 1500;
  String starterUid = '';

  void dispose() {
    _debounce?.cancel();
    searchController.dispose();
    dummyOpponentController.dispose();
  }

  Future<void> bootstrap({
    required User? currentUser,
    bool loadRecentOpponents = true,
    bool finishLoading = true,
  }) async {
    final CurrentMatchPlayer? currentPlayer =
        await MatchSetupService.resolveCurrentPlayer(
          db: db,
          currentUser: currentUser,
        );
    if (currentPlayer == null) {
      loadingSetup = false;
      onChanged();
      return;
    }

    applyCurrentPlayer(currentPlayer);
    if (loadRecentOpponents) {
      recentOpponentsFuture = MatchSetupService.loadRecentOpponents(
        db: db,
        currentUid: playerUid,
      );
    }
    if (finishLoading) {
      loadingSetup = false;
    }
    onChanged();
  }

  /// Bootstrap for a screen entered with the guest opponent already chosen on
  /// the new-match screen.
  ///
  /// There is no setup view to show, so there are no recent opponents to load
  /// and nothing to reveal in between - the screen holds its spinner all the way
  /// through [startMatch].
  ///
  /// Reports whether the match started. It is the caller's job to act on false:
  /// with setup living on the new-match screen there is nothing here to fall
  /// back to, so a screen that ignores it strands the player on a spinner.
  Future<bool> bootstrapGuest({
    required User? currentUser,
    required String guestName,
    required Future<void> Function() startMatch,
  }) async {
    entryMode = MatchOpponentEntryMode.dummy;
    dummyOpponentController.text = guestName;
    await bootstrap(
      currentUser: currentUser,
      loadRecentOpponents: false,
      finishLoading: false,
    );

    var started = false;
    if (playerUid.isNotEmpty) {
      try {
        await startMatch();
        started = true;
      } catch (_) {
        // Reported through the return value rather than thrown: the caller
        // owns what the player sees.
      }
    }
    loadingSetup = false;
    onChanged();
    return started;
  }

  void applyCurrentPlayer(CurrentMatchPlayer currentPlayer) {
    playerUid = currentPlayer.uid;
    playerName = currentPlayer.name;
    playerRating = currentPlayer.rating;
    starterUid = currentPlayer.uid;
  }

  String chooseStarter(String opponentUid) {
    starterUid = math.Random().nextBool() ? playerUid : opponentUid;
    return starterUid;
  }

  void onSearchChanged(String value) {
    if (_debounce?.isActive ?? false) _debounce!.cancel();
    _debounce = Timer(const Duration(milliseconds: 300), () {
      searchWord = value;
      searchFuture = value.length >= 3
          ? MatchSetupService.searchUsers(
              currentUid: playerUid,
              searchTerm: value,
            )
          : null;
      onChanged();
    });
  }

  Future<MatchSetupSendResult> sendChallenge({
    required String type,
    required ChallengeableUser opponent,
    required Map<String, dynamic> Function(String starterUid) buildExtraData,
  }) async {
    if (playerUid.isEmpty) {
      return const MatchSetupSendResult.failure('Missing current player.');
    }

    isSendingChallenge = true;
    final String selectedStarterUid = chooseStarter(opponent.uid);
    onChanged();

    try {
      final PendingChallengeResult challenge =
          await MatchChallengeService.createPendingChallenge(
            type: type,
            challengerUid: playerUid,
            challengerName: playerName,
            opponentUid: opponent.uid,
            opponentName: opponent.name,
            extraData: buildExtraData(selectedStarterUid),
          );
      return MatchSetupSendResult.success(challenge);
    } on StateError catch (error) {
      return MatchSetupSendResult.failure(error.message.toString());
    } finally {
      isSendingChallenge = false;
      onChanged();
    }
  }
}
