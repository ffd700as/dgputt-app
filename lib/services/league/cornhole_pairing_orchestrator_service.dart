import 'package:dgputt/models/league_models.dart';
import 'package:dgputt/models/cornhole_models.dart';
import 'package:dgputt/services/league/round_robin_pairing_service.dart';
import 'package:dgputt/services/league/swiss_pairing_service.dart';
import 'package:firebase_database/firebase_database.dart';

class CornholePairingOrchestrationResult {
  final int rrEpochStartRound;
  final int rrEpochSize;
  final List<String> rrSeatOrder;
  final bool swissNoMoreRounds;
  final bool generatedRoundRobin;
  final bool generatedSwiss;

  const CornholePairingOrchestrationResult({
    required this.rrEpochStartRound,
    required this.rrEpochSize,
    required this.rrSeatOrder,
    required this.swissNoMoreRounds,
    required this.generatedRoundRobin,
    required this.generatedSwiss,
  });
}

class CornholePairingOrchestratorService {
  Future<CornholePairingOrchestrationResult> generateForRound({
    required DatabaseReference eventRef,
    required int roundNumber,
    required bool useRoundRobin,
    required bool useSwiss,
    required List<LeaguePlayer> activeRoster,
    required Map<int, List<CornholeMatch>> matchesPerRound,
    required int rrEpochStartRound,
    required int rrEpochSize,
    required List<String> rrSeatOrder,
    Map<String, List<LeaguePlayer>>? teamMembers,
    bool allowRematches = false,
  }) async {
    final List<LeaguePlayer> pairingRoster = activeRoster;
    int nextEpochStartRound = rrEpochStartRound;
    int nextEpochSize = rrEpochSize;
    List<String> nextSeatOrder = rrSeatOrder;
    bool swissNoMoreRounds = false;
    bool generatedRoundRobin = false;
    bool generatedSwiss = false;

    if (useRoundRobin) {
      final RoundRobinPairingService rrEnsureService = RoundRobinPairingService(
        eventRef: eventRef,
        players: pairingRoster,
        checkedInPlayers: pairingRoster,
        rrEpochStartRound: rrEpochStartRound,
        rrSeatOrder: rrSeatOrder,
        teamMembers: teamMembers,
      );
      final state = await rrEnsureService.ensureEpoch(
        roundNumber: roundNumber,
        checkedInPlayers: pairingRoster,
        currentSeatOrder: rrSeatOrder,
        currentEpochStartRound: rrEpochStartRound,
        currentEpochSize: rrEpochSize,
      );
      nextEpochStartRound = state.epochStartRound;
      nextEpochSize = state.epochSize;
      nextSeatOrder = state.seatOrder;

      final RoundRobinPairingService rrGenerateService =
          RoundRobinPairingService(
            eventRef: eventRef,
            players: pairingRoster,
            checkedInPlayers: pairingRoster,
            rrEpochStartRound: nextEpochStartRound,
            rrSeatOrder: nextSeatOrder,
            teamMembers: teamMembers,
          );
      await rrGenerateService.generateRRMatchesForRound(roundNumber);
      generatedRoundRobin = true;
    } else if (useSwiss) {
      final SwissPairingService swissService = SwissPairingService(
        eventRef: eventRef,
        players: pairingRoster,
        checkedInPlayers: pairingRoster,
        matchesPerRound: matchesPerRound,
        teamMembers: teamMembers,
      );
      // Rematches are the TD's explicit choice once fresh matchups run out.
      final bool ok = allowRematches
          ? await swissService.generateRematchRound(roundNumber)
          : await swissService.generateSwissMatchesForRound(roundNumber);
      swissNoMoreRounds = !ok;
      generatedSwiss = ok;
    }

    return CornholePairingOrchestrationResult(
      rrEpochStartRound: nextEpochStartRound,
      rrEpochSize: nextEpochSize,
      rrSeatOrder: nextSeatOrder,
      swissNoMoreRounds: swissNoMoreRounds,
      generatedRoundRobin: generatedRoundRobin,
      generatedSwiss: generatedSwiss,
    );
  }
}
