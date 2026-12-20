import 'package:dgputt/models/check_in_mode.dart';
import 'package:dgputt/models/format_config.dart';
import 'package:dgputt/models/league_event_enums.dart';
import 'package:dgputt/models/league_models.dart';
import 'package:dgputt/screens/compete/events/components/event_meta.dart';
import 'package:dgputt/services/league/stations/round_format_groups.dart';
import 'package:intl/intl.dart';

/// One label / value line in an About section, with an optional longer
/// explanation under it.
class EventAboutItem {
  const EventAboutItem(this.label, this.value, {this.note});

  final String label;
  final String value;
  final String? note;

  @override
  String toString() => '$label: $value${note == null ? '' : ' ($note)'}';
}

/// What a player needs to know about one station.
class EventAboutStation {
  const EventAboutStation({
    required this.title,
    required this.putts,
    required this.pointsPerHit,
    this.distance,
    this.details = const <String>[],
    this.description,
  });

  /// "S1", or the station's own label.
  final String title;

  /// Distance in the viewer's unit (standard) or the format's (custom).
  final String? distance;
  final int putts;
  final int pointsPerHit;

  /// Scoring, bonuses, tags and other rules for this station.
  final List<String> details;

  /// The admin's own text about the station, if any.
  final String? description;
}

/// A titled group of About lines. [stations] is only set on the Stations
/// section.
class EventAboutSection {
  const EventAboutSection({
    required this.title,
    this.items = const <EventAboutItem>[],
    this.bullets = const <String>[],
    this.stations = const <EventAboutStation>[],
  });

  final String title;
  final List<EventAboutItem> items;

  /// Plain rules that don't fit a label / value line.
  final List<String> bullets;
  final List<EventAboutStation> stations;

  bool get isEmpty => items.isEmpty && bullets.isEmpty && stations.isEmpty;
}

/// The whole About page for an event.
class EventAboutContent {
  const EventAboutContent({
    required this.title,
    required this.sections,
    this.description,
  });

  final String title;
  final String? description;
  final List<EventAboutSection> sections;

  EventAboutSection? section(String title) {
    for (final EventAboutSection s in sections) {
      if (s.title == title) return s;
    }
    return null;
  }
}

/// Builds the About page for a league event: only what applies to it.
///
/// Pure logic: no Firebase, no widgets. [standardDistances] is the viewer's
/// distance list in their unit setting (`SettingsProvider.dst`, i.e.
/// `meterDstFull` or `feetDstFull`), used to resolve stored distance
/// indexes.
class EventAboutService {
  const EventAboutService();

  static const String whenAndWhere = 'When and where';
  static const String formatAndType = 'Format and type';
  static const String rulesAndScoring = 'Rules and scoring';
  static const String stationsTitle = 'Stations';
  static const String rating = 'Rating and standings';
  static const String registration = 'Registration and check-in';

  EventAboutContent build(
    LeagueEvent event, {
    required List<String> standardDistances,
    EventFormat? format,
    EventType? type,
    bool use12HourClock = false,
  }) {
    final EventFormat fmt = format ?? event.format ?? EventFormat.stormputt;
    final EventType evType = type ?? event.eventType;
    final FormatConfig? cfg = fmt == EventFormat.stations
        ? event.formatConfig
        : null;
    // Rounds on different stations get a section each, rules included.
    final List<RoundFormatGroup> perRound = cfg != null && event.hasRoundFormats
        ? groupRoundFormats(event)
        : const <RoundFormatGroup>[];
    final bool split = perRound.length > 1;

    final List<EventAboutSection> sections = <EventAboutSection>[
      _whenAndWhere(event, use12HourClock),
      _formatAndType(event, fmt, evType),
      _rules(event, fmt, evType, split ? null : cfg, standardDistances),
      if (split)
        for (final RoundFormatGroup g in perRound)
          _roundStations(g, evType, standardDistances)
      else if (cfg != null)
        _stations(cfg, standardDistances),
      _rating(event),
      _registration(event),
    ].where((s) => !s.isEmpty).toList();

    final String title = (event.title ?? '').trim();
    final String description = (event.description ?? '').trim();
    return EventAboutContent(
      title: title.isEmpty ? 'Event' : title,
      description: description.isEmpty ? null : description,
      sections: sections,
    );
  }

  // ---------------------------------------------------------------------------
  // When and where
  // ---------------------------------------------------------------------------

  EventAboutSection _whenAndWhere(LeagueEvent event, bool use12HourClock) {
    final List<EventAboutItem> items = <EventAboutItem>[];
    final DateTime? date = DateTime.tryParse(event.date ?? '');
    if (date != null) {
      items.add(
        EventAboutItem('Date', DateFormat('EEEE d MMMM y').format(date)),
      );
      items.add(
        EventAboutItem(
          'Start',
          DateFormat(use12HourClock ? 'h:mm a' : 'HH:mm').format(date),
        ),
      );
      final DateTime? end = event.endDateTime;
      if (end != null) {
        items.add(
          EventAboutItem(
            'Ends',
            DateFormat(
              use12HourClock ? 'EEEE d MMMM, h:mm a' : 'EEEE d MMMM, HH:mm',
            ).format(end),
          ),
        );
      }
    }

    final String name =
        (event.locationData?.displayName ?? '').trim().isNotEmpty
        ? event.locationData!.displayName.trim()
        : (event.location ?? '').trim();
    final String lower = name.toLowerCase();
    if (lower == 'online' || lower == 'remote') {
      items.add(const EventAboutItem('Where', 'Online'));
    } else if (name.isNotEmpty) {
      final String address = (event.locationData?.address ?? '').trim();
      items.add(
        EventAboutItem(
          'Where',
          name,
          note: address.isNotEmpty && address != name ? address : null,
        ),
      );
    }
    return EventAboutSection(title: whenAndWhere, items: items);
  }

  // ---------------------------------------------------------------------------
  // Format and type
  // ---------------------------------------------------------------------------

  EventAboutSection _formatAndType(
    LeagueEvent event,
    EventFormat fmt,
    EventType evType,
  ) {
    final bool doubles = event.playerMode == PlayerMode.doubles;
    final List<EventAboutItem> items = <EventAboutItem>[
      EventAboutItem('Game', eventGameLabel(fmt), note: formatDescription(fmt)),
      EventAboutItem(
        'Competition',
        typeLabel(evType),
        note: typeDescription(evType),
      ),
      EventAboutItem('Players', doubles ? 'Doubles' : 'Singles'),
      if (doubles)
        EventAboutItem(
          'Teams',
          pairingLabel(event.doublesPairingMode),
          note: pairingDescription(event.doublesPairingMode),
        ),
      if ((event.rounds ?? 0) > 1) EventAboutItem('Rounds', '${event.rounds}'),
    ];

    final List<String> divisions = (event.divisions ?? const <String>[])
        .map((d) => d.trim())
        .where((d) => d.isNotEmpty)
        .toList();
    if (event.divisionsEnabled == true && divisions.isNotEmpty) {
      items.add(EventAboutItem('Divisions', divisions.join(', ')));
    }
    return EventAboutSection(title: formatAndType, items: items);
  }

  static String typeLabel(EventType type) => switch (type) {
    EventType.classic => 'Classic',
    EventType.flex => 'Flex',
    EventType.team => 'Team',
    EventType.bracket => 'Bracket',
  };

  static String typeDescription(EventType type) => switch (type) {
    EventType.classic =>
      'The TD starts each round, and everyone plays it together.',
    EventType.flex =>
      'Players complete their rounds when it suits them, within the event '
          'setup.',
    EventType.team =>
      'Teams compete, with teams and results managed by the TD.',
    EventType.bracket =>
      'Single elimination. The TD draws the bracket once everyone is checked '
          'in.',
  };

  static String formatDescription(EventFormat format) => switch (format) {
    EventFormat.stormputt =>
      'Fixed station layout, scored on putts made at each station.',
    EventFormat.cornhole => 'Head-to-head sets with cancellation scoring.',
    EventFormat.stations =>
      'A station setup made by the TD, each with its own distance and putts.',
  };

  static String pairingLabel(DoublesPairingMode mode) => switch (mode) {
    DoublesPairingMode.manual => 'Set by the TD',
    DoublesPairingMode.random => 'Random draw',
    DoublesPairingMode.float => 'Floating',
  };

  static String? pairingDescription(DoublesPairingMode mode) => switch (mode) {
    DoublesPairingMode.manual => null,
    DoublesPairingMode.random => 'Teams are drawn at random once.',
    DoublesPairingMode.float =>
      'Teams are drawn fresh for every round, and nobody partners the same '
          'player twice until every combination has been used. The '
          'leaderboard is per player, not per team.',
  };

  // ---------------------------------------------------------------------------
  // Rules and scoring
  // ---------------------------------------------------------------------------

  EventAboutSection _rules(
    LeagueEvent event,
    EventFormat fmt,
    EventType evType,
    FormatConfig? cfg,
    List<String> standardDistances,
  ) {
    final List<EventAboutItem> items = <EventAboutItem>[];
    final List<String> bullets = <String>[];

    switch (fmt) {
      case EventFormat.stormputt:
        final String? putts = roundValuesText(event, (v) => '$v');
        if (putts != null) items.add(EventAboutItem('Putts per round', putts));
      case EventFormat.cornhole:
        final String? distance = roundValuesText(
          event,
          (v) => v >= 0 && v < standardDistances.length
              ? standardDistances[v]
              : null,
        );
        if (distance != null) items.add(EventAboutItem('Distance', distance));
        items.add(EventAboutItem('First to', '${event.pointsToWin ?? 11}'));
        final int? baskets = event.baskets;
        if (baskets != null) {
          items.add(EventAboutItem('Baskets', '$baskets'));
          bullets.add(
            'Matches 1-$baskets start at once. The rest wait for a free '
            'basket.',
          );
        }
        if (event.winByTwo == true) {
          bullets.add('A set must be won by 2 points.');
        }
        if (event.drawsAllowed) {
          bullets.add(
            'A match level at the points to win is a draw. '
            'A win gives 2 points, a draw 1.',
          );
        }
        if (event.maxSetsEnabled == true && (event.maxSets ?? 0) > 0) {
          items.add(EventAboutItem('Max sets', '${event.maxSets}'));
          bullets.add(
            event.drawsAllowed
                ? 'If level at max sets, the match is a draw.'
                : 'If tied at max sets, play continues until a winner.',
          );
        }
      case EventFormat.stations:
        if (cfg != null) _stationRules(cfg, evType, items, bullets);
    }

    if (event.allowsGrouping == true) {
      final int? min = event.minGroupSize;
      final int? max = event.maxGroupSize;
      final String? size = (min != null && max != null && min != max)
          ? '$min to $max players'
          : (max ?? min) != null
          ? '${max ?? min} players'
          : null;
      if (size != null) items.add(EventAboutItem('Groups', size));
    }

    return EventAboutSection(
      title: rulesAndScoring,
      items: items,
      bullets: bullets,
    );
  }

  void _stationRules(
    FormatConfig cfg,
    EventType evType,
    List<EventAboutItem> items,
    List<String> bullets,
  ) {
    if (cfg.stations.isEmpty) return;
    items.add(
      EventAboutItem(
        'Win condition',
        cfg.roundEnd.label,
        note: winConditionDescription(cfg),
      ),
    );
    if (cfg.savesToStats) {
      items.add(const EventAboutItem('Player statistics', 'Rounds are saved'));
    }

    switch (cfg.roundEnd) {
      case RoundEnd.allStations:
        if (cfg.isByMakes) {
          items.add(EventAboutItem('Station order', cfg.stationOrder.label));
          items.add(EventAboutItem('Attempts', '${cfg.byMakesAttempts}'));
        }
        if (cfg.isTimeLimit) {
          items.add(
            EventAboutItem(
              'Time limit',
              FormatConfig.timeLimitLabel(cfg.timeLimitSeconds),
            ),
          );
        } else {
          items.add(EventAboutItem('Max points', '${cfg.maxPoints}'));
        }
        if (cfg.isScoreTiesOnTime) {
          items.add(EventAboutItem('Clock', cfg.timeMode.label));
        }
      case RoundEnd.targetScore:
        items.add(
          EventAboutItem(
            'Target',
            '${cfg.targetScore} points${cfg.isExactTarget ? ', exactly' : ''}',
          ),
        );
        items.add(EventAboutItem('Lap limit', _laps(cfg)));
      case RoundEnd.survival:
        items.add(
          cfg.usesWord
              ? EventAboutItem('Word', cfg.horseWord, note: _lives(cfg.lives))
              : EventAboutItem('Lives', '${cfg.lives}'),
        );
        items.add(EventAboutItem('Putting', cfg.survivalPutting.label));
        if (cfg.hasLapLimit) {
          items.add(EventAboutItem('Lap limit', _laps(cfg)));
        }
      case RoundEnd.time:
        items.add(EventAboutItem('Clock', cfg.timeMode.label));
        items.add(
          EventAboutItem(
            'Miss penalty',
            cfg.missPenaltySeconds == 0
                ? 'None'
                : '+${cfg.missPenaltySeconds} s per missed putt',
          ),
        );
      case RoundEnd.gauntlet:
        items.add(EventAboutItem('Route', cfg.gauntletRoute.label));
        items.add(
          EventAboutItem(
            'Makes to advance',
            cfg.gauntletMakesToAdvance <= 0
                ? 'All'
                : '${cfg.gauntletMakesToAdvance}',
          ),
        );
        items.add(EventAboutItem('After a miss', cfg.gauntletAfterMiss.label));
        items.add(EventAboutItem('Max attempts', '${cfg.gauntletMaxAttempts}'));
    }

    if (cfg.isTimeLimit) {
      bullets.add(
        'One clock per player counts down from '
        '${FormatConfig.timeLimitLabel(cfg.timeLimitSeconds)} and stops '
        'itself at zero. Putts released before the buzzer count.',
      );
    } else if (cfg.isTimed) {
      bullets.add(switch (cfg.timeMode) {
        TimeMode.perStation =>
          'The clock starts at each station and stops when the player '
              'presses Stop; the score is entered after.',
        TimeMode.continuous =>
          'One clock runs from the first station until the player presses '
              'Stop on the last one; the last score is entered after.',
      });
    }

    if (evType == EventType.bracket &&
        (cfg.roundEnd != RoundEnd.allStations ||
            cfg.isByMakes ||
            cfg.isTimeLimit)) {
      bullets.add(
        'A level bracket match goes to the higher hit percentage, then to '
        'tie-break stations.',
      );
    } else if (evType == EventType.bracket && cfg.isScoreTiesOnTime) {
      bullets.add(
        'A bracket match level on points and time goes to tie-break stations.',
      );
    }
  }

  static String winConditionDescription(FormatConfig cfg) {
    final String rules = _roundRules(cfg);
    // Survival, Time and Gauntlet are not played for points.
    if (cfg.onePointPerHit) return rules;
    final int escalating = cfg.stations
        .where((StationDef s) => s.points.scoring == StationScoring.escalating)
        .length;
    if (escalating == 0) return rules;
    final String where = escalating == cfg.stations.length
        ? 'Points escalate'
        : 'On escalating stations';
    return '$rules $where: each make is worth more than the one before, so '
        'the 2nd make scores twice the 1st and the 3rd three times.';
  }

  static String _roundRules(FormatConfig cfg) {
    switch (cfg.roundEnd) {
      case RoundEnd.allStations:
        if (cfg.isByMakes) {
          final int putts = cfg.stations.first.putts;
          return 'Each player on their own, so a group putts from different '
              'stations. Start on S${cfg.stations.length} and play '
              '${cfg.byMakesAttempts} attempts of $putts '
              'putt${putts == 1 ? '' : 's'}. Your makes pick the next '
              'station: none made sends you to S1, each make one station '
              'further, all made to S${cfg.stations.length}. Most points '
              'wins.';
        }
        if (cfg.isTimeLimit) {
          return 'Play the stations in order, starting again at S1 after the '
              'last one, until your '
              '${FormatConfig.timeLimitLabel(cfg.timeLimitSeconds)} run out. '
              'The station you are putting at when time runs out is the last '
              'one that counts. Most points wins.';
        }
        return cfg.isScoreTiesOnTime
            ? 'Play every station once. Most points wins; equal scores go to '
                  'the lower time.'
            : 'Play every station once. Most points wins.';
      case RoundEnd.targetScore:
        if (cfg.isExactTarget) {
          return 'Play the stations in order, starting again at S1 after the '
              'last one, until you hit exactly ${cfg.targetScore} points. '
              'Close to it, a station\'s putts drop to what can still reach '
              'it; going past it scores 0 for that station. Fewest stations '
              'to get there wins.';
        }
        return 'Play the stations in order, starting again at S1 after the '
            'last one, until you reach ${cfg.targetScore} points. Fewest '
            'stations to get there wins.';
      case RoundEnd.survival:
        final String lives = cfg.usesWord
            ? 'Every miss is a letter of ${cfg.horseWord}; spell it and you '
                  'are out after that station.'
            : 'Every miss costs a life; out of lives and you are out after '
                  'that station.';
        final String putting = switch (cfg.survivalPutting) {
          SurvivalPutting.fixedPutts => "Putt each station's putts once.",
          SurvivalPutting.makeAll =>
            'Keep putting at a station until every putt is made.',
          SurvivalPutting.losePutts =>
            'One station: start with one putt per life and putt them all; '
                'the putts you miss are gone at the next station.',
        };
        return '$lives $putting Stations repeat until one player is left. '
            'Whoever stays in longest ranks higher; out on the same station, '
            'more putts made.';
      case RoundEnd.time:
        return 'Play every station once against the clock. Lowest time, plus '
            'any miss penalty, wins.';
      case RoundEnd.gauntlet:
        final String route = cfg.gauntletThereAndBack
            ? 'Clear the stations from S1 to the last and back down to S1'
            : 'Clear the stations from S1 to the last';
        final String clear = cfg.gauntletMakesToAdvance <= 0
            ? 'Make every putt of an attempt to move on'
            : 'Make ${cfg.gauntletMakesToAdvance} in an attempt to move on '
                  '(all, at a station with fewer putts)';
        final String miss = switch (cfg.gauntletAfterMiss) {
          GauntletMiss.tryAgain => '$clear, otherwise try again.',
          GauntletMiss.backOne =>
            '$clear; miss them all and you go back a station.',
          GauntletMiss.backToStart =>
            '$clear; miss them all and you start again from S1, make just '
                'one and you go back a station.',
        };
        return '$route, each player on their own. $miss Fewest putts wins; '
            'anyone not through after ${cfg.gauntletMaxAttempts} attempts is '
            'out, ranked by how far they got.';
    }
  }

  static String _laps(FormatConfig cfg) => cfg.hasLapLimit
      ? '${cfg.maxLaps} ${cfg.maxLaps == 1 ? 'lap' : 'laps'}'
      : 'No limit';

  static String _lives(int lives) => '$lives ${lives == 1 ? 'life' : 'lives'}';

  // ---------------------------------------------------------------------------
  // Stations
  // ---------------------------------------------------------------------------

  EventAboutSection _stations(
    FormatConfig cfg,
    List<String> standardDistances,
  ) {
    final List<EventAboutStation> stations = <EventAboutStation>[
      for (int i = 0; i < cfg.stations.length; i++)
        stationDetails(cfg, i, standardDistances),
    ];
    final List<EventAboutItem> items = stations.isEmpty
        ? const <EventAboutItem>[]
        : <EventAboutItem>[
            EventAboutItem(
              'Layout',
              '${stations.length} '
                  '${stations.length == 1 ? 'station' : 'stations'}, '
                  '${cfg.totalPutts} putts',
            ),
            if (cfg.distanceMode == StationDistanceMode.custom)
              const EventAboutItem(
                'Distances',
                'Set by the TD',
                note: 'Shown as entered, in the same unit for everyone.',
              ),
          ];
    return EventAboutSection(
      title: stationsTitle,
      items: items,
      stations: stations,
    );
  }

  /// Rules and stations of the rounds in [group], for an event whose rounds
  /// play different formats.
  EventAboutSection _roundStations(
    RoundFormatGroup group,
    EventType evType,
    List<String> standardDistances,
  ) {
    final List<EventAboutItem> items = <EventAboutItem>[];
    final List<String> bullets = <String>[];
    _stationRules(group.format, evType, items, bullets);
    final EventAboutSection layout = _stations(group.format, standardDistances);
    return EventAboutSection(
      title: '${group.label}: ${group.formatName}',
      items: <EventAboutItem>[...items, ...layout.items],
      bullets: bullets,
      stations: layout.stations,
    );
  }

  /// "S1", or "S1 · Uphill" with the station's own label.
  static String stationTitle(StationDef station, int index) {
    final String override = (station.labelOverride ?? '').trim();
    final String key = FormatConfig.autoLabel(index);
    return override.isEmpty ? key : '$key · $override';
  }

  /// Details for the station at [index] in [cfg].
  EventAboutStation stationDetails(
    FormatConfig cfg,
    int index,
    List<String> standardDistances,
  ) {
    final StationDef s = cfg.stations[index];
    final List<String> details = <String>[];
    final StationPointsRules pts = s.points;

    // HORSE, Survival and Time count one point per hit: no points rules.
    final bool plainHits = cfg.onePointPerHit;
    if (!plainHits && pts.scoring == StationScoring.escalating) {
      details.add(
        'Escalating: the Nth make is worth N x ${s.weight} '
        '${s.weight == 1 ? 'point' : 'points'}',
      );
    }
    if (!plainHits && pts.bonusesAllowed) {
      if (pts.firstBonus.enabled) {
        details.add('First putt made: +${pts.firstBonus.points}');
      }
      if (pts.lastBonus.enabled) {
        details.add('Last putt made: +${pts.lastBonus.points}');
      }
      if (pts.allBonus.enabled) {
        details.add('Every putt made: +${pts.allBonus.points}');
      }
    }
    if (cfg.isIncreasingSurvival &&
        cfg.distanceMode != StationDistanceMode.none) {
      details.add(
        cfg.distanceMode == StationDistanceMode.custom
            ? 'Distance steps up ${cfg.survivalDistanceStep} '
                  '${cfg.unitLabel} every time it is played'
            : 'Distance steps up one length every time it is played',
      );
    }
    if (s.tags.isNotEmpty) details.add(s.tags.join(', '));

    return EventAboutStation(
      title: stationTitle(s, index),
      distance: cfg.stationDistanceText(s, standardDistances),
      putts: s.putts,
      pointsPerHit: plainHits ? 1 : s.weight,
      details: details,
      description: s.description,
    );
  }

  // ---------------------------------------------------------------------------
  // Rating and standings
  // ---------------------------------------------------------------------------

  EventAboutSection _rating(LeagueEvent event) {
    final List<EventAboutItem> items = <EventAboutItem>[];
    if (event.playerMode == PlayerMode.doubles) {
      items.add(
        const EventAboutItem(
          'Rating',
          'Not rated',
          note: 'Doubles events are never rated.',
        ),
      );
    } else if (event.ratingEnabled == true) {
      items.add(
        const EventAboutItem(
          'Rating',
          'Rated',
          note: 'Your result counts towards your rating.',
        ),
      );
    } else if (event.ratingEnabled == false) {
      items.add(const EventAboutItem('Rating', 'Not rated'));
    }
    if (!event.countsInAllFormats) {
      items.add(
        const EventAboutItem(
          'Overall leaderboard',
          'Not counted',
          note: 'Points only count on this format\'s leaderboard.',
        ),
      );
    }
    return EventAboutSection(title: rating, items: items);
  }

  // ---------------------------------------------------------------------------
  // Registration and check-in
  // ---------------------------------------------------------------------------

  EventAboutSection _registration(LeagueEvent event) {
    final List<EventAboutItem> items = <EventAboutItem>[];
    if (event.finished != true && event.registration != null) {
      items.add(
        EventAboutItem('Registration', event.registration! ? 'Open' : 'Closed'),
      );
    }
    final int? count = event.registeredPlayerCount;
    final int limit = event.limit ?? 0;
    if (count != null && limit > 0) {
      items.add(EventAboutItem('Players', '$count of $limit spots taken'));
    } else if (limit > 0) {
      items.add(EventAboutItem('Player limit', '$limit'));
    } else if (count != null) {
      items.add(EventAboutItem('Players', '$count registered'));
    }
    final CheckInMode mode = event.resolvedCheckInMode;
    items.add(EventAboutItem('Check-in', mode.label, note: mode.description));
    return EventAboutSection(title: registration, items: items);
  }
}
