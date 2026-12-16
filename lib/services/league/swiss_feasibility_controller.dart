import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:firebase_database/firebase_database.dart';

import 'package:dgputt/models/league_event_enums.dart';
import 'package:dgputt/models/league_models.dart';
import 'package:dgputt/models/cornhole_models.dart';
import 'package:dgputt/services/league/swiss_pairing_service.dart';

class SwissFeasibilityController {
  bool canGenerateNextRound = true;
  bool canRegenerateCurrentRound = true; // NEW
  Timer? _debounce;

  void scheduleRecheck({
    bool force = false,
    required EventFormat eventFormat,
    required bool isSwiss,
    required int rounds,
    required List<LeaguePlayer> checkedInPlayers,
    required DatabaseReference eventRef,
    required List<LeaguePlayer> players,
    required Map<int, List<CornholeMatch>> matchesPerRound,
    required VoidCallback onChange,
  }) {
    // Only for Cornhole (formerly Cornhole) Swiss
    if (eventFormat != EventFormat.cornhole || !isSwiss) {
      if (!canGenerateNextRound) {
        canGenerateNextRound = true;
        onChange();
      }
      return;
    }

    // Skip unless forced or currently blocked
    if (!force && canGenerateNextRound) return;

    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 100), () {
      final nextRoundIndex = rounds;
      final activeCount = checkedInPlayers.where((p) => p.uid != null).length;

      bool feasibleNext = false;
      bool feasibleRegen = true; // allow when no current round yet
      if (activeCount >= 2) {
        final swiss = SwissPairingService(
          eventRef: eventRef,
          players: players,
          checkedInPlayers: checkedInPlayers,
          matchesPerRound: matchesPerRound,
        );
        feasibleNext = swiss.canSwissRoundNow(nextRoundIndex);

        final int upToRound = (rounds <= 2) ? 0 : (rounds - 1);
        feasibleRegen = (rounds <= 2)
            ? true
            : swiss.canSwissRoundNow(upToRound);
      }

      bool changed = false;
      if (canGenerateNextRound != feasibleNext) {
        canGenerateNextRound = feasibleNext;
        changed = true;
      }
      if (canRegenerateCurrentRound != feasibleRegen) {
        canRegenerateCurrentRound = feasibleRegen;
        changed = true;
      }
      if (changed) onChange();
    });
  }

  void dispose() {
    _debounce?.cancel();
  }
}
