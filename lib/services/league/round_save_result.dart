import 'package:dgputt/models/league_models.dart';
import 'package:dgputt/models/round.dart';

/// What came of saving a round for a set of players.
class RoundSaveResult {
  const RoundSaveResult({
    this.notSaved = const <String>[],
    this.withoutScores = const <String>[],
  });

  /// Names of players whose round could not be confirmed as saved.
  final List<String> notSaved;

  /// Names of players left unsaved because they have no scores and nobody
  /// agreed to mark them as DNS.
  final List<String> withoutScores;

  bool get isComplete => notSaved.isEmpty && withoutScores.isEmpty;
}

/// True once [player]'s round [roundIndex] is confirmed and saved.
bool isRoundSaved(LeaguePlayer player, int roundIndex) {
  final List<Round>? rounds = player.rounds;
  if (rounds == null || roundIndex < 0 || roundIndex >= rounds.length) {
    return false;
  }
  return rounds[roundIndex].finished ?? false;
}

/// True once round [roundIndex] is saved for every one of [players]. False
/// for no players at all.
bool areRoundsSaved(Iterable<LeaguePlayer> players, int roundIndex) =>
    players.isNotEmpty &&
    players.every((LeaguePlayer p) => isRoundSaved(p, roundIndex));

/// The [players] whose round [roundIndex] is saved, but missing from their
/// statistics. Saving it again adds it.
List<LeaguePlayer> playersMissingStatistics(
  Iterable<LeaguePlayer> players,
  int roundIndex,
) => <LeaguePlayer>[
  for (final LeaguePlayer p in players)
    if (isRoundSaved(p, roundIndex) && p.rounds![roundIndex].statsPending) p,
];

/// The [players] whose round [roundIndex] is still open with no putts
/// entered. Saving the round marks them as DNS.
List<LeaguePlayer> playersWithoutScores(
  Iterable<LeaguePlayer> players,
  int roundIndex,
) {
  return <LeaguePlayer>[
    for (final LeaguePlayer player in players)
      if (_isOpenWithoutPutts(player.rounds, roundIndex)) player,
  ];
}

bool _isOpenWithoutPutts(List<Round>? rounds, int roundIndex) {
  if (rounds == null || roundIndex < 0 || roundIndex >= rounds.length) {
    return false;
  }
  final Round round = rounds[roundIndex];
  if (round.finished ?? false) return false;
  return !(round.puttsPerSequence ?? const <dynamic>[]).any(
    (dynamic putts) => putts is num && putts > 0,
  );
}
