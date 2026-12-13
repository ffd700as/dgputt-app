import 'package:dgputt/models/league_models.dart';

class DoublesTeamService {
  String? pairNameForId(Map<String, String> pairNames, String? pairId) {
    if (pairId == null || pairId.isEmpty) return null;
    final String? name = pairNames[pairId];
    if (name == null || name.trim().isEmpty) return null;
    return name.trim();
  }

  String? pairDivisionForId({
    required Map<String, String> pairDivisions,
    required String? pairId,
    required String? Function(String? raw) normalizeDivision,
  }) {
    if (pairId == null || pairId.isEmpty) return null;
    final String? division = pairDivisions[pairId];
    if (division == null || division.trim().isEmpty) return null;
    return normalizeDivision(division);
  }

  bool allDoublesPaired({
    required bool isDoubles,
    required List<LeaguePlayer> roster,
  }) {
    if (!isDoubles) return true;
    int unpaired = 0;
    int total = 0;
    for (final p in roster) {
      if (p.uid == null) continue;
      total += 1;
      final String? pid = p.pairId;
      if (pid == null || pid.isEmpty) {
        unpaired += 1;
      }
    }
    if (total == 0) return true;
    if (total.isOdd) {
      return unpaired <= 1;
    }
    return unpaired == 0;
  }

  String? pairIdForUid(List<LeaguePlayer> players, String? uid) {
    if (uid == null) return null;
    final Iterable<LeaguePlayer> match = players.where((p) => p.uid == uid);
    if (match.isEmpty) return null;
    final String? pid = match.first.pairId;
    return (pid != null && pid.isNotEmpty) ? pid : null;
  }

  LeaguePlayer? pairMateForUid(List<LeaguePlayer> players, String? uid) {
    final String? pid = pairIdForUid(players, uid);
    if (pid == null) return null;
    final Iterable<LeaguePlayer> mates = players.where(
      (p) => p.pairId == pid && p.uid != uid,
    );
    return mates.isNotEmpty ? mates.first : null;
  }

  /// What joins two names into a team label.
  ///
  /// Floating teams are never named, so their label is only ever the players
  /// in it and it reads as a team rather than a fixture: "Erlend & Jonathan".
  static const String defaultSeparator = ' / ';
  static const String floatingSeparator = ' & ';

  String pairLabelForPlayer({
    required LeaguePlayer player,
    required List<LeaguePlayer> players,
    required Map<String, String> pairNames,
    String separator = defaultSeparator,
  }) {
    final String selfName = player.displayName ?? player.uid ?? 'Unknown';
    final String? pid = pairIdForUid(players, player.uid);
    final String? teamName = pairNameForId(pairNames, pid);
    if (teamName != null) return teamName;
    final LeaguePlayer? mate = pairMateForUid(players, player.uid);
    if (mate == null) return '$selfName single';
    final String mateName = mate.displayName ?? mate.uid ?? 'Unknown';
    return '$selfName$separator$mateName';
  }

  String teamLabelForMembers({
    required List<LeaguePlayer> members,
    required Map<String, String> pairNames,
    String? pairId,
    String separator = defaultSeparator,
  }) {
    final String? teamName = pairNameForId(pairNames, pairId);
    if (teamName != null && teamName.isNotEmpty) return teamName;
    if (members.isEmpty) return 'Team';
    if (members.length == 1) {
      return members.first.displayName ?? members.first.uid ?? 'Player';
    }
    final List<String> names = [
      for (final m in members) (m.displayName ?? m.uid ?? 'Player').trim(),
    ];
    return names.join(separator);
  }
}
