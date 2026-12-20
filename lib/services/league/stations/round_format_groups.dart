import 'dart:convert';
import 'dart:math';

import 'package:dgputt/models/format_config.dart';
import 'package:dgputt/models/league_event_enums.dart';
import 'package:dgputt/models/league_models.dart';

/// Rounds of a stations event that play the same format.
class RoundFormatGroup {
  const RoundFormatGroup({
    required this.rounds,
    required this.format,
    this.andLater = false,
  });

  /// Round indexes (0-based), in order.
  final List<int> rounds;
  final FormatConfig format;

  /// Brackets: rounds still to be drawn play this format too.
  final bool andLater;

  /// "Round 2", "Rounds 1 and 3" or "Round 2 on".
  String get label => '${roundsLabel(rounds)}${andLater ? ' on' : ''}';

  String get formatName {
    final String name = format.name.trim();
    return name.isEmpty ? 'Stations' : name;
  }
}

/// "Round 2", "Rounds 1 and 3", "Rounds 1, 2 and 4" for 0-based [rounds].
String roundsLabel(List<int> rounds) {
  final List<String> numbers = [for (final int r in rounds) '${r + 1}'];
  if (numbers.length < 2) return 'Round ${numbers.join()}';
  final String last = numbers.removeLast();
  return 'Rounds ${numbers.join(', ')} and $last';
}

String _key(FormatConfig format) => jsonEncode(format.toJson());

/// True when [a] and [b] are the same format.
bool sameRoundFormat(FormatConfig? a, FormatConfig? b) =>
    identical(a, b) || (a != null && b != null && _key(a) == _key(b));

/// What [event] stores once the rounds in [changed] play those formats and
/// every other round keeps its own.
///
/// The newest of the [roundCount] rounds always plays the event's format, so
/// the next round starts with it; rounds that differ are in `own`.
({FormatConfig? format, Map<int, FormatConfig> own}) assignRoundFormats(
  LeagueEvent event, {
  required int roundCount,
  Map<int, FormatConfig> changed = const <int, FormatConfig>{},
}) {
  FormatConfig? at(int i) => changed[i] ?? event.formatConfigForRound(i);
  final FormatConfig? newest = at(max(roundCount - 1, 0));
  return (
    format: newest,
    own: <int, FormatConfig>{
      for (int i = 0; i < roundCount - 1; i++)
        if (at(i) case final FormatConfig f when !sameRoundFormat(f, newest))
          i: f,
    },
  );
}

/// The rounds of [event] grouped by the format they play, in the order the
/// formats first appear.
List<RoundFormatGroup> groupRoundFormats(LeagueEvent event) {
  final int newestOwn = event.roundFormats.keys.fold(-1, max);
  final bool openEnded = event.eventType == EventType.bracket;
  final int count = max(
    max(event.rounds ?? 1, 1),
    newestOwn + (openEnded ? 2 : 1),
  );

  final Map<String, List<int>> byFormat = <String, List<int>>{};
  for (int i = 0; i < count; i++) {
    final FormatConfig? format = event.formatConfigForRound(i);
    if (format == null) continue;
    byFormat.putIfAbsent(_key(format), () => <int>[]).add(i);
  }
  return <RoundFormatGroup>[
    for (final List<int> group in byFormat.values)
      RoundFormatGroup(
        rounds: group,
        format: event.formatConfigForRound(group.first)!,
        andLater: openEnded && group.last == count - 1,
      ),
  ];
}
