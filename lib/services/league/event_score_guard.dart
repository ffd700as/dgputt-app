/// Returns true when an event's raw `_players` node contains an entered score.
///
/// Realtime Database may decode indexed collections as either lists or maps,
/// so both shapes are accepted. A round template full of zeroes is not a
/// score; any recorded putt is.
bool eventPlayersHaveEnteredScores(Object? rawPlayers) {
  for (final Object? playerRaw in _collectionValues(rawPlayers)) {
    if (playerRaw is! Map) continue;
    final Object? rounds = playerRaw['rounds'];
    for (final Object? roundRaw in _collectionValues(rounds)) {
      if (_roundHasEnteredScore(roundRaw)) return true;
    }
  }
  return false;
}

bool _roundHasEnteredScore(Object? rawRound) {
  if (rawRound is! Map) return false;
  if (_positiveInt(rawRound['putts'])) return true;
  if (_collectionHasPositiveInt(rawRound['puttsPerSequence'])) return true;
  if (_collectionHasPositiveInt(rawRound['tieBreakPuttsPerSequence'])) {
    return true;
  }
  return false;
}

bool _collectionHasPositiveInt(Object? raw) {
  for (final Object? value in _collectionValues(raw)) {
    if (_positiveInt(value)) return true;
  }
  return false;
}

Iterable<Object?> _collectionValues(Object? raw) sync* {
  if (raw is List) {
    yield* raw;
  } else if (raw is Map) {
    yield* raw.values;
  }
}

bool _positiveInt(Object? raw) {
  if (raw is num) return raw > 0;
  final int? value = int.tryParse('$raw');
  return value != null && value > 0;
}
