import 'package:dgputt/models/league_event_enums.dart';
import 'package:dgputt/models/league_models.dart';

class PlayerCopyPlan {
  final List<String> uidsToAdd;
  final int skipped;

  PlayerCopyPlan({required this.uidsToAdd, required this.skipped});
}

class PlayerEnrollmentService {
  String? normalizeDivisionValue(String? value) {
    if (value == null) return null;
    final String trimmed = value.trim();
    if (trimmed.isEmpty) return null;
    final String upper = trimmed.toUpperCase();
    return (upper.length > 4) ? upper.substring(0, 4) : upper;
  }

  List<String> normalizedDivisions(List<String>? raw) {
    final List<String> normalized = <String>[];
    for (final String d in raw ?? const <String>[]) {
      final String? code = normalizeDivisionValue(d);
      if (code == null) continue;
      if (!normalized.contains(code)) {
        normalized.add(code);
      }
    }
    return normalized;
  }

  List<String> resolveDivisions({
    required List<String>? leagueDivisions,
    required List<String>? eventDivisions,
  }) {
    final List<String> league = normalizedDivisions(leagueDivisions);
    if (league.isNotEmpty) return List<String>.unmodifiable(league);
    return List<String>.unmodifiable(normalizedDivisions(eventDivisions));
  }

  List<LeaguePlayer> filterPlayersByDivision({
    required List<LeaguePlayer> players,
    required bool divisionsEnabled,
    required String? selectedDivisionFilter,
    required String? Function(LeaguePlayer player) effectiveDivisionForPlayer,
  }) {
    if (!divisionsEnabled || (selectedDivisionFilter?.isEmpty ?? true)) {
      return List<LeaguePlayer>.from(players);
    }
    final String filter = selectedDivisionFilter!.toUpperCase();
    return players
        .where(
          (p) => (effectiveDivisionForPlayer(p) ?? '').toUpperCase() == filter,
        )
        .toList();
  }

  List<bool> roundsFinishedStatus({
    required int rounds,
    required EventType eventType,
    required bool Function(int roundIndex) roundFinished,
  }) {
    return List<bool>.generate(
      rounds,
      (index) => (eventType == EventType.flex) ? false : roundFinished(index),
    );
  }

  PlayerCopyPlan planCopyPlayers({
    required List<LeaguePlayer> sourcePlayers,
    required List<String>? selectedUids,
    required Set<String> existingUids,
  }) {
    final Set<String> selected = (selectedUids ?? const <String>[])
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toSet();
    final bool addAll = selected.isEmpty;
    final List<String> toAdd = <String>[];
    int skipped = 0;

    for (final LeaguePlayer player in sourcePlayers) {
      final String uid = (player.uid ?? '').trim();
      if (uid.isEmpty) {
        skipped++;
        continue;
      }
      if (!addAll && !selected.contains(uid)) {
        continue;
      }
      if (existingUids.contains(uid)) {
        skipped++;
        continue;
      }
      toAdd.add(uid);
      existingUids.add(uid);
    }

    return PlayerCopyPlan(uidsToAdd: toAdd, skipped: skipped);
  }
}
