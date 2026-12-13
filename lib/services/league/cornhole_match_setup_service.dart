import 'package:dgputt/models/cornhole_models.dart';
import 'package:dgputt/models/league_models.dart';
import 'package:dgputt/services/league/cornhole_match_service.dart';

class PairingStateSnapshot {
  final bool checkIn;
  final Map<String, String> pairNames;
  final Map<String, String> pairDivisions;
  final List<LeaguePlayer> players;
  final List<LeaguePlayer> checkedInPlayers;
  final Map<int, List<CornholeMatch>> matchesPerRound;

  PairingStateSnapshot({
    required this.checkIn,
    required this.pairNames,
    required this.pairDivisions,
    required this.players,
    required this.checkedInPlayers,
    required this.matchesPerRound,
  });
}

class CornholeMatchSetupService {
  bool isValidUid(String? uid) {
    final String? id = uid?.trim();
    if (id == null || id.isEmpty) return false;
    final String lower = id.toLowerCase();
    return lower != 'null' && lower != 'undefined';
  }

  bool isValidPairId(String? pairId) {
    final String? pid = pairId?.trim();
    if (pid == null || pid.isEmpty) return false;
    final String lower = pid.toLowerCase();
    return lower != 'null' && lower != 'undefined';
  }

  List<LeaguePlayer> activeRosterForMatchSetup(List<LeaguePlayer> players) {
    return players
        .where((p) {
          if (!isValidUid(p.uid)) return false;
          if (p.checkedOut ?? false) return false;
          if (!(p.checkedIn ?? false)) return false;
          return true;
        })
        .toList(growable: false);
  }

  Map<String, List<LeaguePlayer>> eligibleDoublesTeamsForMatchSetup(
    List<LeaguePlayer> players,
  ) {
    final Map<String, List<LeaguePlayer>> allTeams =
        <String, List<LeaguePlayer>>{};
    for (final LeaguePlayer p in players) {
      if (!isValidUid(p.uid) || !isValidPairId(p.pairId)) continue;
      allTeams.putIfAbsent(p.pairId!, () => <LeaguePlayer>[]).add(p);
    }

    final Map<String, List<LeaguePlayer>> eligible =
        <String, List<LeaguePlayer>>{};
    for (final MapEntry<String, List<LeaguePlayer>> entry in allTeams.entries) {
      final List<LeaguePlayer> members = entry.value;
      if (members.isEmpty || members.length > 2) continue;
      final bool hasViolation = members.any(
        (m) => !(m.checkedIn ?? false) || (m.checkedOut ?? false),
      );
      if (hasViolation) continue;
      eligible[entry.key] = members;
    }
    return eligible;
  }

  ({Map<String, List<LeaguePlayer>> teamMembers, List<LeaguePlayer> teamRoster})
  buildDoublesPairingRoster({
    required List<LeaguePlayer> players,
    required String Function(List<LeaguePlayer> members, {String? pairId})
    teamLabelForMembers,
  }) {
    final Map<String, List<LeaguePlayer>> teamMembers =
        eligibleDoublesTeamsForMatchSetup(players);
    final List<LeaguePlayer> teamRoster = <LeaguePlayer>[
      for (final MapEntry<String, List<LeaguePlayer>> entry
          in teamMembers.entries)
        LeaguePlayer(
          uid: entry.key,
          displayName: teamLabelForMembers(entry.value, pairId: entry.key),
        ),
    ];
    return (teamMembers: teamMembers, teamRoster: teamRoster);
  }

  PairingStateSnapshot parsePairingStateFromEventData({
    required Map<String, dynamic> eventData,
    required bool currentCheckIn,
    required CornholeMatchService? cornholeService,
  }) {
    final dynamic checkInRaw = eventData['checkIn'];
    final bool checkIn = checkInRaw is bool ? checkInRaw : currentCheckIn;

    final Map<String, String> pairNames = <String, String>{};
    final Map<String, String> pairDivisions = <String, String>{};
    final Object? pairsRaw = eventData['_pairs'];
    if (pairsRaw is Map) {
      final Map<dynamic, dynamic> pairsMap = Map<dynamic, dynamic>.from(
        pairsRaw,
      );
      pairsMap.forEach((pid, val) {
        if (val is! Map) return;
        final String? name = val['name']?.toString();
        if (name != null && name.trim().isNotEmpty) {
          pairNames[pid.toString()] = name.trim();
        }
        final String? division = val['division']?.toString();
        if (division != null && division.trim().isNotEmpty) {
          pairDivisions[pid.toString()] = division.trim();
        }
      });
    }

    final List<LeaguePlayer> parsedPlayers = <LeaguePlayer>[];
    final Object? playersRaw = eventData['_players'];
    if (playersRaw is Map) {
      final Map<dynamic, dynamic> mapPlayers = Map<dynamic, dynamic>.from(
        playersRaw,
      );
      mapPlayers.forEach((uidKey, playerData) {
        if (playerData is! Map) return;
        final String uidText = uidKey.toString().trim();
        if (!isValidUid(uidText)) return;
        final Map<String, dynamic> playerMap = Map<String, dynamic>.from(
          playerData,
        );
        playerMap.putIfAbsent('uid', () => uidText);
        final LeaguePlayer parsed = LeaguePlayer.fromJson(playerMap);
        if (!isValidUid(parsed.uid)) return;
        parsedPlayers.add(parsed);
      });
    }

    final List<LeaguePlayer> checkedInPlayers = parsedPlayers
        .where((p) => (p.checkedIn ?? false) && !(p.checkedOut ?? false))
        .toList();

    final Map<int, List<CornholeMatch>> matchesPerRound =
        cornholeService == null
        ? <int, List<CornholeMatch>>{}
        : cornholeService.parseMatches(eventData['matches']);

    return PairingStateSnapshot(
      checkIn: checkIn,
      pairNames: pairNames,
      pairDivisions: pairDivisions,
      players: parsedPlayers,
      checkedInPlayers: checkedInPlayers,
      matchesPerRound: matchesPerRound,
    );
  }
}
