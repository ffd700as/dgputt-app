import 'package:dgputt/models/check_in_mode.dart';
import 'package:dgputt/models/valid_rounds_share.dart';
import 'package:dgputt/models/points_system.dart';
import 'package:dgputt/models/event_location.dart';
import 'package:dgputt/models/round.dart';
import 'package:dgputt/models/league_event_enums.dart';
import 'package:dgputt/models/season_mode.dart';
import 'package:dgputt/models/format_config.dart';
import 'package:dgputt/models/single_event_models.dart';

EventType parseEventType(String? s) {
  switch ((s ?? 'classic').toLowerCase()) {
    case 'flex':
      return EventType.flex;
    case 'team':
      return EventType.team;
    case 'bracket':
      return EventType.bracket;
    default:
      return EventType.classic;
  }
}

EventFormat _parseEventFormat(String? s) {
  switch ((s ?? 'stormputt').toLowerCase()) {
    case 'cornhole':
      return EventFormat.cornhole;
    case 'stations':
      return EventFormat.stations;
    case 'stormputt18':
    case 'stormputt':
    default:
      return EventFormat.stormputt;
  }
}

PlayerMode _parsePlayerMode(String? s) {
  switch ((s ?? 'singles').toLowerCase()) {
    case 'doubles':
      return PlayerMode.doubles;
    case 'singles':
    default:
      return PlayerMode.singles;
  }
}

DoublesPairingMode _parseDoublesPairingMode(String? s) {
  switch ((s ?? 'manual').toLowerCase()) {
    case 'random':
      return DoublesPairingMode.random;
    case 'float':
      return DoublesPairingMode.float;
    case 'manual':
    default:
      return DoublesPairingMode.manual;
  }
}

List<String> _parseDivisions(dynamic raw) {
  if (raw == null) return <String>[];
  final List<String> normalized = <String>[];
  final Iterable<dynamic> entries = raw is List
      ? raw
      : raw is Map
      ? raw.values
      : const <dynamic>[];
  for (final entry in entries) {
    if (entry is! String) continue;
    final String trimmed = entry.trim().toUpperCase();
    if (trimmed.isEmpty) continue;
    final String limited = trimmed.length > 4
        ? trimmed.substring(0, 4)
        : trimmed;
    if (!normalized.contains(limited)) {
      normalized.add(limited);
    }
  }
  return normalized;
}

List<LeagueSeason>? _parseSeasons(dynamic raw) {
  if (raw == null) return null;
  final List<LeagueSeason> seasons = [];
  if (raw is List) {
    for (final e in raw) {
      if (e is Map) {
        seasons.add(LeagueSeason.fromJson(Map<String, dynamic>.from(e)));
      }
    }
  } else if (raw is Map) {
    raw.forEach((key, value) {
      if (value is Map) {
        final map = Map<String, dynamic>.from(value);
        map['id'] ??= key.toString();
        seasons.add(LeagueSeason.fromJson(map));
      }
    });
  }
  return seasons;
}

class LeagueSeason {
  final String id;
  final String title;

  const LeagueSeason({required this.id, required this.title});

  factory LeagueSeason.fromJson(Map<String, dynamic> json) {
    return LeagueSeason(
      id: (json['id'] ?? '').toString(),
      title: (json['title'] ?? '').toString(),
    );
  }

  Map<String, dynamic> toJson() => {'id': id, 'title': title};
}

class LeagueInstance {
  String? id;
  String? title;
  String? pin;
  EventType? competitionType;
  EventFormat? format;
  String? location;
  String? imagePath;
  String? contactEmail;
  ValidRoundsShare? validRoundsShare;
  PointsSystem? pointsSystem;
  bool? usePin;
  List<String>? admins;
  List<LeagueEvent>? events;
  bool? isFeatured; // New property
  bool? seasonsEnabled;
  List<LeagueSeason>? seasons;
  String? activeSeasonId;

  /// How seasons are kept; manual unless the league asked for automatic ones.
  SeasonMode seasonMode;
  List<String>? divisions;

  LeagueInstance({
    this.id,
    this.title,
    this.pin,
    this.competitionType,
    this.format,
    this.location,
    this.imagePath,
    this.contactEmail,
    this.validRoundsShare,
    this.pointsSystem,
    this.usePin,
    this.admins,
    this.events,
    this.isFeatured,
    this.seasonsEnabled,
    this.seasons,
    this.activeSeasonId,
    this.seasonMode = SeasonMode.manual,
    this.divisions,
  });

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'pin': pin,
    if (competitionType != null) 'competitionType': competitionType!.name,
    if (format != null) 'format': format!.name,
    'location': location,
    'imagePath': imagePath,
    'contactEmail': contactEmail,
    'validRoundsShare': (validRoundsShare ?? ValidRoundsShare.defaultShare).key,
    'pointsSystem': (pointsSystem ?? PointsSystem.standard).toJson(),
    'usePin': usePin,
    'admins': admins,
    'events': events?.map((e) => e.toJson()).toList(),
    'isFeatured': isFeatured,
    'seasonsEnabled': seasonsEnabled,
    if (seasons != null) 'seasons': seasons!.map((s) => s.toJson()).toList(),
    'activeSeasonId': activeSeasonId,
    'seasonMode': seasonMode.key,
    if (divisions != null) 'divisions': _parseDivisions(divisions),
  };

  factory LeagueInstance.fromJson(Map<String, dynamic> json) {
    List<LeagueEvent>? eventsList;
    final EventType? leagueType = (json['competitionType'] is String)
        ? parseEventType(json['competitionType'] as String?)
        : null;
    final EventFormat? leagueFormat = (json['format'] is String)
        ? _parseEventFormat(json['format'] as String?)
        : null;

    if (json['events'] is Map) {
      var rawEvents = json['events'] as Map;
      eventsList = rawEvents.entries.map((entry) {
        var eventMap = Map<String, dynamic>.from(entry.value);
        return LeagueEvent.fromJson(
          eventMap,
          defaultCompetitionType: leagueType,
          defaultFormat: leagueFormat,
        );
      }).toList();
    }

    return LeagueInstance(
      id: json['id'],
      title: json['title'],
      pin: json['pin'],
      competitionType: leagueType,
      format: leagueFormat,
      location: json['location'] ?? '',
      imagePath: json['imagePath'] ?? '',
      contactEmail: json['contactEmail'] ?? '',
      validRoundsShare: ValidRoundsShare.parse(json['validRoundsShare']),
      pointsSystem: PointsSystem.parse(json['pointsSystem']),
      usePin: json['usePin'] ?? true,
      admins: json['admins'] is List
          ? List<String>.from(json['admins'] as List)
          : null,
      events: eventsList,
      isFeatured: json['isFeatured'] ?? false,
      seasonsEnabled: json['seasonsEnabled'] ?? false,
      seasons: _parseSeasons(json['seasons']),
      activeSeasonId: json['activeSeasonId'],
      seasonMode: SeasonMode.parse(json['seasonMode']),
      divisions: _parseDivisions(json['divisions']),
    );
  }

  @override
  String toString() {
    return 'LeagueInstance: {location: $location}';
  }
}

class LeagueEvent {
  String? id;
  String? title;
  String? date;

  /// When a Flex event stops taking new rounds, as an ISO string like [date].
  /// Null means open-ended: the event runs until the TD finishes it.
  String? endDate;
  String? description;
  String? location;

  /// Structured location with lat/lng from Google Places. Stored alongside
  /// [location] (plain string) for backwards compatibility.
  EventLocation? locationData;

  String? type;
  EventFormat? format;
  String? seasonId;

  /// Stations format configuration (typed). Null for non-Stations formats.
  /// The format of the newest rounds; earlier rounds played with another
  /// format keep theirs in [roundFormats].
  FormatConfig? formatConfig;

  /// Stations: the format a round was played with, for rounds whose format
  /// differs from [formatConfig] (the format changed after they were
  /// created). Keyed by 0-based round index. Read through
  /// [formatConfigForRound].
  Map<int, FormatConfig> roundFormats;

  /// The format round [roundIndex] (0-based) is played with: its own, or
  /// the event's. Null [roundIndex] is the event's (newest) format.
  FormatConfig? formatConfigForRound(int? roundIndex) =>
      (roundIndex == null ? null : roundFormats[roundIndex]) ?? formatConfig;

  /// StormPutt: putts, Cornhole: distance index, for rounds that differ from
  /// the event's own ([stormPuttPutts], [dstIndex]), which the newest round
  /// plays. Keyed by 0-based round index. Read through [roundValueFor].
  Map<int, int> roundValues;

  /// The database field [roundValues] hold, or null for other formats.
  static String? roundValueKey(EventFormat? format) => switch (format) {
    EventFormat.stormputt => 'stormPuttPutts',
    EventFormat.cornhole => 'dstIndex',
    _ => null,
  };

  /// Putts (StormPutt) or distance index (Cornhole) of round [roundIndex];
  /// null [roundIndex] is the event's own.
  int? roundValueFor(int? roundIndex) {
    final int? own = roundIndex == null ? null : roundValues[roundIndex];
    return switch (format) {
      EventFormat.stormputt => (own ?? stormPuttPutts) == 18 ? 18 : 36,
      EventFormat.cornhole => own ?? dstIndex,
      _ => null,
    };
  }

  /// Cornhole distance of every round, or null when rounds differ.
  int? get sharedDstIndex => roundValues.isEmpty ? dstIndex : null;

  /// True when some rounds are played with another format than others.
  bool get hasRoundFormats => roundFormats.isNotEmpty || roundValues.isNotEmpty;

  bool? checkIn;

  /// How players are checked in. Null on events built without one, which read
  /// through [resolvedCheckInMode] as the mode their [checkIn] flag implies.
  CheckInMode? checkInMode;
  bool? started;
  int? limit;
  Map<String, dynamic>? players;

  /// How many players are registered, when that is known without the roster.
  ///
  /// An event loaded from its short summary carries this instead of
  /// [players], since the whole point of a summary is not to carry rosters.
  /// Read it through [registeredPlayerCount], which copes with either.
  int? playerCount;
  int? rounds;
  bool? finished;
  bool? registration;
  bool? divisionsEnabled;
  List<String>? divisions;
  int? currentRound;
  int? dstIndex;
  bool? winByTwo;
  bool? ratingEnabled;
  int? pointsToWin;
  bool? maxSetsEnabled;
  int? maxSets;

  /// Whether a cornhole match may end level. Off by default.
  ///
  /// Read it through [drawsAllowed], which also rules out the formats where a
  /// draw cannot stand.
  bool allowDraws;

  /// How many baskets the event has to play on, or null where it was never
  /// set. Matches 1 to [baskets] start at once; the rest wait for one to free.
  int? baskets;

  /// Whether the bracket was drawn with seeding.
  ///
  /// Written when the bracket is generated, from the draw the admin picked
  /// there. It is a record of what happened, not a setting to change
  /// beforehand.
  bool seedingEnabled;

  /// Whether this event's points count on the Overall league leaderboard, the
  /// one that is not filtered to a single format.
  ///
  /// A one-off or a side format can be left out of Overall while still ranking
  /// on its own format's. Defaults to true, so every event that predates the
  /// setting keeps counting. The stored key keeps its original spelling; only
  /// the label people read became "Overall".
  bool countsInAllFormats;

  bool? allowsGrouping;

  int? maxGroupSize;

  int? minGroupSize;

  PlayerMode playerMode;

  DoublesPairingMode doublesPairingMode;

  /// StormPutt total putts when format == EventFormat.stormputt. Allowed: 18 or 36.
  int? stormPuttPutts;

  LeagueEvent({
    this.id,
    this.title,
    this.date,
    this.endDate,
    this.description,
    this.location,
    this.locationData,
    this.type,
    this.format,
    this.seasonId,
    this.formatConfig,
    Map<int, FormatConfig>? roundFormats,
    Map<int, int>? roundValues,
    this.checkIn,
    this.checkInMode,
    this.started,
    this.limit,
    this.players,
    this.playerCount,
    this.rounds,
    this.finished,
    this.registration,
    this.divisionsEnabled,
    this.divisions,
    this.currentRound,
    this.dstIndex,
    this.winByTwo,
    this.ratingEnabled,
    this.pointsToWin,
    this.maxSetsEnabled = false,
    this.maxSets,
    this.allowDraws = false,
    this.baskets,
    this.seedingEnabled = false,
    this.countsInAllFormats = true,
    this.allowsGrouping,
    this.maxGroupSize = 5,
    this.minGroupSize = 1,
    this.playerMode = PlayerMode.singles,
    this.doublesPairingMode = DoublesPairingMode.random,
    this.stormPuttPutts,
  }) : roundFormats = roundFormats ?? <int, FormatConfig>{},
       roundValues = roundValues ?? <int, int>{};

  @override
  String toString() {
    return 'LeagueEvent: {id: $id, title: $title, date: $date, players: $players}}';
  }

  factory LeagueEvent.fromJson(
    Map<String, dynamic> json, {
    EventType? defaultCompetitionType,
    EventFormat? defaultFormat,
  }) {
    final int? parsedPlayerCount = (json['playerCount'] as num?)?.toInt();

    Map<String, dynamic>? processedPlayers;
    if (json['_players'] is Map) {
      Map<Object?, Object?> rawPlayers =
          json['_players'] as Map<Object?, Object?>;
      processedPlayers = rawPlayers.map(
        (k, v) =>
            MapEntry(k.toString(), v is Map ? Map<String, dynamic>.from(v) : v),
      );
    }

    // Read raw values
    final String rawType =
        (json['type'] as String?) ?? defaultCompetitionType?.name ?? 'classic';

    final String rawFormatStr =
        (json['format'] as String?)?.toLowerCase() ??
        defaultFormat?.name ??
        'stormputt';
    final EventFormat parsedFormat = _parseEventFormat(rawFormatStr);

    // Stations-only config; ignore when not stations
    final FormatConfig? parsedFormatConfig = (json['formatConfig'] is Map)
        ? FormatConfig.fromJson(
            Map<String, dynamic>.from(json['formatConfig'] as Map),
          )
        : null;

    int? parsedStormPuttPutts;
    if (parsedFormat == EventFormat.stormputt) {
      // Prefer explicit field if present; else infer from legacy game name
      parsedStormPuttPutts = (json['stormPuttPutts'] as num?)?.toInt();
      parsedStormPuttPutts ??= (rawFormatStr == 'stormputt18') ? 18 : 36;
    }
    int? parsedPointsToWin = (json['pointsToWin'] as num?)?.toInt();
    if (parsedPointsToWin == null && parsedFormat == EventFormat.cornhole) {
      parsedPointsToWin = 11;
    }
    final bool parsedMaxSetsEnabled =
        (json['maxSetsEnabled'] as bool?) ?? false;
    int? parsedMaxSets = (json['maxSets'] as num?)?.toInt();
    if (parsedMaxSets != null && parsedMaxSets <= 0) {
      parsedMaxSets = null;
    }

    // Backward compatibility: derive allowsGrouping from legacy fields
    bool? derivedAllowsGrouping = json['allowsGrouping'] as bool?;
    if (derivedAllowsGrouping == null) {
      final String? legacyFlexMode =
          json['flexMode'] as String?; // 'online' | 'groups'
      final bool legacyGroupsEnabled =
          (json['groupsEnabled'] as bool?) ?? false;
      if (rawType == 'flex') {
        if (legacyFlexMode != null) {
          derivedAllowsGrouping =
              (legacyGroupsEnabled || legacyFlexMode == 'groups');
        } else {
          derivedAllowsGrouping = legacyGroupsEnabled;
        }
      } else {
        // Classic and team: grouping allowed by default in classic, optional in team
        derivedAllowsGrouping = (rawType == 'classic')
            ? true
            : (json['allowsGrouping'] as bool?);
      }
    }

    return LeagueEvent(
      id: json['id'],
      title: json['title'],
      date: json['date'],
      endDate: json['endDate'] as String?,
      description: json['description'],
      location: json['location'] is String
          ? json['location'] as String
          : (json['locationData']?['displayName'] as String?),
      locationData: json['locationData'] is Map
          ? EventLocation.fromJson(
              Map<String, dynamic>.from(json['locationData'] as Map),
            )
          : null,
      type: rawType,
      format: parsedFormat,
      seasonId: json['seasonId'],
      formatConfig: parsedFormat == EventFormat.stations
          ? parsedFormatConfig
          : null,
      roundFormats: parsedFormat == EventFormat.stations
          ? parseRoundFormats(json['roundFormats'])
          : null,
      roundValues: parseRoundValues(json['roundFormats'], parsedFormat),
      checkIn: json['checkIn'] ?? false,
      checkInMode: CheckInMode.parse(
        json['checkInMode'],
        legacyCheckIn: json['checkIn'] == true,
      ),
      started: json['started'],
      limit: json['limit'],
      players: processedPlayers,
      playerCount: parsedPlayerCount,
      rounds: json['rounds'],
      finished: json['finished'],
      registration: json['registration'],
      divisionsEnabled: json['divisionsEnabled'] ?? false,
      divisions: _parseDivisions(json['divisions']),
      currentRound: json['currentRound'],
      dstIndex: json['dstIndex'],
      winByTwo: json['winByTwo'] ?? false,
      ratingEnabled: (json['ratingEnabled'] ?? false) as bool,
      pointsToWin: parsedPointsToWin,
      maxSetsEnabled: parsedFormat == EventFormat.cornhole
          ? parsedMaxSetsEnabled
          : false,
      maxSets: parsedFormat == EventFormat.cornhole ? parsedMaxSets : null,
      allowDraws:
          parsedFormat == EventFormat.cornhole &&
          (json['allowDraws'] as bool?) == true,
      baskets: parsedFormat == EventFormat.cornhole
          ? _parseBaskets(json['baskets'])
          : null,
      seedingEnabled: (json['seedingEnabled'] as bool?) ?? false,
      countsInAllFormats: (json['countsInAllFormats'] as bool?) ?? true,
      allowsGrouping: derivedAllowsGrouping,
      maxGroupSize: (json['maxGroupSize'] as num?)?.toInt(),
      minGroupSize: (json['minGroupSize'] as num?)?.toInt(),
      playerMode: _parsePlayerMode(json['playerMode'] as String?),
      doublesPairingMode: _parseDoublesPairingMode(
        json['doublesPairingMode'] as String?,
      ),
      stormPuttPutts: parsedStormPuttPutts,
    );
  }

  Map<String, dynamic> toJson() {
    final String persistedType = type ?? eventType.name;
    return {
      'id': id,
      'title': title,
      'date': date,
      'endDate': endDate,
      'description': description,
      'location': location,
      if (locationData != null) 'locationData': locationData!.toJson(),
      'type': persistedType,
      'format': () {
        if (format == EventFormat.stormputt) {
          return (stormPuttPutts == 18) ? 'stormputt18' : 'stormputt';
        }
        return format?.name; // 'stations' | 'cornhole'
      }(),
      if (seasonId != null) 'seasonId': seasonId,
      if (format == EventFormat.stormputt) 'stormPuttPutts': stormPuttPutts,
      if (format == EventFormat.stations && formatConfig != null)
        'formatConfig': formatConfig!.toJson(),
      if (format == EventFormat.stations && roundFormats.isNotEmpty)
        'roundFormats': roundFormatsToJson(roundFormats),
      if (roundValueKey(format) case final String key
          when roundValues.isNotEmpty)
        'roundFormats': roundValuesToJson(roundValues, key),
      'checkIn': resolvedCheckInMode.requiresCheckIn,
      'checkInMode': resolvedCheckInMode.name,
      'started': started,
      'limit': limit,
      '_players': players,
      'rounds': rounds,
      'finished': finished,
      'registration': registration,
      if (divisionsEnabled != null)
        'divisionsEnabled': divisionsEnabled ?? false,
      if (divisions != null) 'divisions': _parseDivisions(divisions),
      'currentRound': currentRound,
      'dstIndex': dstIndex,
      'winByTwo': winByTwo,
      'ratingEnabled': ratingEnabled ?? false,
      if (format == EventFormat.cornhole) 'pointsToWin': pointsToWin ?? 11,
      if (format == EventFormat.cornhole)
        'maxSetsEnabled': maxSetsEnabled ?? false,
      if (format == EventFormat.cornhole &&
          (maxSetsEnabled ?? false) &&
          maxSets != null)
        'maxSets': maxSets,
      if (format == EventFormat.cornhole) 'allowDraws': allowDraws,
      if (format == EventFormat.cornhole && baskets != null) 'baskets': baskets,
      if (eventType == EventType.bracket) 'seedingEnabled': seedingEnabled,
      'countsInAllFormats': countsInAllFormats,
      'allowsGrouping': allowsGrouping,
      'maxGroupSize': maxGroupSize,
      'minGroupSize': minGroupSize,
      'playerMode': playerMode.name,
      'doublesPairingMode': doublesPairingMode.name,
    };
  }

  /// Per-round formats from the database. The Realtime Database turns a
  /// map keyed '0', '1', ... into a list (with nulls for gaps), so both
  /// shapes are read.
  static Map<int, FormatConfig> parseRoundFormats(
    Object? raw,
  ) => <int, FormatConfig>{
    for (final MapEntry<int, Map<dynamic, dynamic>> e in _perRound(raw).entries)
      e.key: FormatConfig.fromJson(Map<String, dynamic>.from(e.value)),
  };

  /// [roundValues] of an event of [format] from the same database field.
  static Map<int, int> parseRoundValues(Object? raw, EventFormat? format) {
    final String? key = roundValueKey(format);
    return <int, int>{
      if (key != null)
        for (final MapEntry<int, Map<dynamic, dynamic>> e in _perRound(
          raw,
        ).entries)
          if (e.value[key] case final num value) e.key: value.toInt(),
    };
  }

  /// [roundValues] as stored, under [key] for each round.
  static Map<String, dynamic> roundValuesToJson(
    Map<int, int> values,
    String key,
  ) => <String, dynamic>{
    for (final MapEntry<int, int> e in values.entries)
      '${e.key}': <String, int>{key: e.value},
  };

  static Map<int, Map<dynamic, dynamic>> _perRound(Object? raw) {
    final Map<int, Map<dynamic, dynamic>> out = <int, Map<dynamic, dynamic>>{};
    void add(Object? key, Object? value) {
      final int? i = int.tryParse('$key');
      if (i == null || i < 0 || value is! Map) return;
      out[i] = value;
    }

    if (raw is List) {
      for (int i = 0; i < raw.length; i++) {
        add(i, raw[i]);
      }
    } else if (raw is Map) {
      raw.forEach(add);
    }
    return out;
  }

  /// [roundFormats] as stored: keyed by the round index as a string.
  static Map<String, dynamic> roundFormatsToJson(
    Map<int, FormatConfig> formats,
  ) => <String, dynamic>{
    for (final MapEntry<int, FormatConfig> e in formats.entries)
      '${e.key}': e.value.toJson(),
  };

  /// Registered players, whether this event came with its roster or without.
  ///
  /// A full event has the roster and counts it. One loaded from its short
  /// summary has only the number. Null when neither is known, which the cards
  /// render as no count rather than as zero.
  int? get registeredPlayerCount => players?.length ?? playerCount;

  /// The check-in mode, from the legacy [checkIn] flag when none is stored.
  CheckInMode get resolvedCheckInMode =>
      checkInMode ?? (checkIn == true ? CheckInMode.player : CheckInMode.none);

  /// This event in the shape the single-event card widgets render, so a
  /// league's own event list can share that card format.
  SingleEventInstance toSingleEventInstance() {
    return SingleEventInstance(
      id: id,
      title: title,
      date: date,
      endDate: endDate,
      description: description,
      location: location,
      locationData: locationData,
      format: format,
      type: type,
      started: started,
      finished: finished,
      checkIn: checkIn,
      checkInMode: resolvedCheckInMode,
      registration: registration,
      divisionsEnabled: divisionsEnabled,
      limit: limit,
      rounds: rounds,
      dstIndex: dstIndex,
      winByTwo: winByTwo,
      pointsToWin: pointsToWin,
      maxSetsEnabled: maxSetsEnabled ?? false,
      maxSets: maxSets,
      divisions: divisions,
      playerMode: playerMode,
      doublesPairingMode: doublesPairingMode,
      stormPuttPutts: stormPuttPutts,
      playerCount: registeredPlayerCount,
    );
  }

  /// Parsed competition type for this event (defaults to classic).
  EventType get eventType => parseEventType(type);

  /// True when this event's type is Flex.
  bool get isFlex => eventType == EventType.flex;

  /// The parsed [endDate] in local time, for Flex events only.
  DateTime? get endDateTime {
    if (!isFlex) return null;
    final String? raw = endDate;
    if (raw == null || raw.isEmpty) return null;
    return DateTime.tryParse(raw)?.toLocal();
  }

  /// The date this event is shown and sorted by in lists.
  ///
  /// A Flex event with an end time moves to its end once its start has
  /// passed: that is the date players care about while it runs, and when it
  /// happened once it is over. Every other event uses its start.
  DateTime? listDate([DateTime? now]) {
    final DateTime? start = DateTime.tryParse(date ?? '');
    final DateTime? end = endDateTime;
    if (start == null || end == null) return start;
    final bool begun =
        finished == true || !(now ?? DateTime.now()).isBefore(start);
    return begun ? end : start;
  }

  /// Whether [listDate] is the end time rather than the start.
  bool listsByEnd([DateTime? now]) {
    final DateTime? end = endDateTime;
    return end != null && listDate(now) == end;
  }

  /// True once a Flex event's end time has passed. New rounds are closed from
  /// then on; a round already under way can still be saved, and the event
  /// stays open until the TD finishes it.
  bool hasEndedAt(DateTime now) {
    final DateTime? end = endDateTime;
    return end != null && !now.isBefore(end);
  }

  /// A stored basket count, or null where it is missing or not a positive
  /// whole number.
  static int? _parseBaskets(Object? raw) {
    final int? parsed = raw is num ? raw.toInt() : int.tryParse('${raw ?? ''}');
    return parsed != null && parsed > 0 ? parsed : null;
  }

  /// Whether a match in this event ends as a draw when both sides are level
  /// at the points to win. Cornhole only, and never in a bracket, where a
  /// match must send someone through.
  bool get drawsAllowed =>
      allowDraws &&
      format == EventFormat.cornhole &&
      eventType != EventType.bracket;

  bool get isDoubles => playerMode == PlayerMode.doubles;

  /// Doubles whose teams are redrawn every round.
  ///
  /// Still a doubles event everywhere it is counted or filtered; it is only
  /// scored per player, because a team here lasts a single round.
  bool get isFloatingTeams =>
      isDoubles &&
      format == EventFormat.cornhole &&
      doublesPairingMode == DoublesPairingMode.float;

  // --- Cached views of Stations formatConfig for efficient access ---
  List<int>? _cachedDistanceIdx;
  List<int>? _cachedPuttsPerStation;
  List<int>? _cachedStationWeights;
  int? _cachedTotalPutts;

  void _ensureFormatParsed() {
    if (format != EventFormat.stations) {
      _cachedDistanceIdx = const <int>[];
      _cachedPuttsPerStation = const <int>[];
      _cachedStationWeights = const <int>[];
      _cachedTotalPutts = 0;
      return;
    }
    if (_cachedDistanceIdx != null &&
        _cachedPuttsPerStation != null &&
        _cachedStationWeights != null &&
        _cachedTotalPutts != null) {
      return;
    }

    final FormatConfig? cfg = formatConfig;
    final List<int> di = <int>[];
    final List<int> pp = <int>[];
    final List<int> weights = <int>[];
    int total = 0;

    if (cfg != null) {
      for (final s in cfg.stations) {
        final int? diVal = s.distanceIndex;
        final int p = s.putts;
        if (diVal != null) di.add(diVal);
        pp.add(p);
        weights.add(s.weight);
        total += p;
      }
    }

    _cachedDistanceIdx = di;
    _cachedPuttsPerStation = pp;
    _cachedStationWeights = weights;
    _cachedTotalPutts = total;
  }

  /// Required putts per station.
  /// - StormPutt: 6 stations; each station gets stormPuttPutts / 6 (3 or 6).
  /// - Stations: read from flexible formatConfig.
  List<int> get requiredPuttsPerStation {
    if (format == EventFormat.stormputt) {
      final int total = (stormPuttPutts == 18 || stormPuttPutts == 36)
          ? stormPuttPutts!
          : 36; // default to 36
      final int per = total ~/ 6; // 3 for 18; 6 for 36
      return List<int>.filled(6, per, growable: false);
    }
    _ensureFormatParsed();
    return List<int>.unmodifiable(_cachedPuttsPerStation ?? const <int>[]);
  }

  /// Total required putts across all stations in the flexible format.
  int get totalPuttsFromConfig {
    _ensureFormatParsed();
    return _cachedTotalPutts ?? 0;
  }

  /// Weight (points per make) per station (Stations format only).
  List<int> get stationWeights {
    if (format != EventFormat.stations) return const <int>[];
    _ensureFormatParsed();
    return List<int>.unmodifiable(_cachedStationWeights ?? const <int>[]);
  }

  /// Total required putts for this event depending on format.
  int get totalPuttsRequired {
    switch (format) {
      case EventFormat.stormputt:
        final sp = stormPuttPutts;
        if (sp == 18 || sp == 36) return sp!;
        return 36; // default StormPutt to 36
      case EventFormat.stations:
        return totalPuttsFromConfig; // uses stations config cache
      case EventFormat.cornhole:
        return 0;
      default:
        return totalPuttsFromConfig;
    }
  }

  /// Number of stations in the flexible format.
  int get stationsCount {
    _ensureFormatParsed();
    return (_cachedDistanceIdx ?? const <int>[]).length;
  }

  /// [requiredPuttsPerStation] for round [roundIndex], which may have its
  /// own format.
  List<int> requiredPuttsPerStationForRound(int? roundIndex) {
    if (format == EventFormat.stormputt) {
      return List<int>.filled(6, roundValueFor(roundIndex)! ~/ 6);
    }
    final FormatConfig? own = roundIndex == null
        ? null
        : roundFormats[roundIndex];
    if (own == null || format != EventFormat.stations) {
      return requiredPuttsPerStation;
    }
    return List<int>.unmodifiable([for (final s in own.stations) s.putts]);
  }

  /// [stationWeights] for round [roundIndex].
  List<int> stationWeightsForRound(int? roundIndex) {
    final FormatConfig? own = roundIndex == null
        ? null
        : roundFormats[roundIndex];
    if (own == null || format != EventFormat.stations) return stationWeights;
    return List<int>.unmodifiable([for (final s in own.stations) s.weight]);
  }

  /// [totalPuttsRequired] for round [roundIndex].
  int totalPuttsRequiredForRound(int? roundIndex) {
    if (format == EventFormat.stormputt) return roundValueFor(roundIndex)!;
    final FormatConfig? own = roundIndex == null
        ? null
        : roundFormats[roundIndex];
    if (own == null || format != EventFormat.stations) {
      return totalPuttsRequired;
    }
    return own.stations.fold<int>(0, (sum, s) => sum + s.putts);
  }

  /// Call this if you mutate `formatConfig` after construction to rebuild caches.
  void invalidateFormatCache() {
    _cachedDistanceIdx = null;
    _cachedPuttsPerStation = null;
    _cachedStationWeights = null;
    _cachedTotalPutts = null;
  }
}

class LeaguePlayer {
  String? uid;
  String? displayName;
  List<Round>? rounds;
  bool? isDummy;
  String? joined;
  String? pdgaNumber;
  bool? checkedIn;
  bool? checkedOut;
  int? lastRoundGroup;
  int? totalScore;
  String? country;
  String? division;
  String? pairId;
  int? seedingNumber;

  /// The seed this player was actually given when the bracket was drawn.
  ///
  /// [seedingNumber] is the input a TD set or a copied field carried in;
  /// this is what the generator made of it once ratings were folded in. Kept
  /// apart so an explicit rank is never overwritten, and so the two can be
  /// compared when a draw looks wrong.
  int? bracketSeed;

  /// The putting rating the draw seeded on, where it seeded on rating.
  ///
  /// Kept as it stood when the bracket was drawn, because that is the number
  /// that explains the seed. A rating read later has moved on and would not.
  int? bracketSeedRating;

  LeaguePlayer({
    this.uid,
    this.displayName,
    this.rounds,
    this.isDummy,
    this.joined,
    this.pdgaNumber,
    this.checkedIn,
    this.checkedOut,
    this.lastRoundGroup,
    this.totalScore,
    this.country,
    this.division,
    this.pairId,
    this.seedingNumber,
    this.bracketSeed,
    this.bracketSeedRating,
  });

  @override
  String toString() {
    return 'LeaguePlayer: {displayName: $displayName, pdgaNumber: $pdgaNumber, totalScore: $totalScore, country: $country}';
  }

  factory LeaguePlayer.fromJson(Map<String, dynamic> json) {
    // Defensive parse for rounds: RTDB may store as List, Map, or null
    List<Round>? roundsList;
    final rawRounds = json['rounds'];
    if (rawRounds is List) {
      roundsList = rawRounds
          .whereType<Map>()
          .map((m) => Round.fromJson(Map<String, dynamic>.from(m)))
          .toList();
    } else if (rawRounds is Map) {
      roundsList = rawRounds.values
          .whereType<Map>()
          .map((m) => Round.fromJson(Map<String, dynamic>.from(m)))
          .toList();
    } else {
      roundsList = null; // no rounds
    }

    return LeaguePlayer(
      uid: json['uid'] as String?,
      displayName: json['displayName'] as String?,
      rounds: roundsList,
      isDummy: json['isDummy'] as bool?,
      joined: json['joined'] as String?,
      pdgaNumber: json['pdgaNumber'] as String?,
      checkedIn: (json['checkedIn'] as bool?) ?? false,
      checkedOut: (json['checkedOut'] as bool?) ?? false,
      lastRoundGroup: json['lastRoundGroup'] is int
          ? json['lastRoundGroup'] as int
          : null,
      totalScore: json['totalScore'] is int ? json['totalScore'] as int : null,
      country: json['country'] as String?,
      division: (json['division'] as String?)?.toUpperCase(),
      pairId: json['pairId'] as String?,
      seedingNumber: (json['seedingNumber'] as num?)?.toInt(),
      bracketSeed: (json['bracketSeed'] as num?)?.toInt(),
      bracketSeedRating: (json['bracketSeedRating'] as num?)?.toInt(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'uid': uid,
      'displayName': displayName,
      'rounds': rounds?.map((r) => r.toJson()).toList(),
      'isDummy': isDummy,
      'joined': joined,
      'pdgaNumber': pdgaNumber,
      'checkedIn': checkedIn,
      'checkedOut': checkedOut,
      'lastRoundGroup': lastRoundGroup,
      'totalScore': totalScore,
      'country': country,
      'division': division,
      'pairId': pairId,
      'seedingNumber': seedingNumber,
      'bracketSeed': bracketSeed,
      'bracketSeedRating': bracketSeedRating,
    };
  }
}

class LeagueGroup {
  int groupNumber;
  List<LeaguePlayer> players;

  LeagueGroup({required this.groupNumber, required this.players});

  @override
  String toString() {
    return 'LeagueGroup: {groupNumber: $groupNumber, players: $players}';
  }
}

class CornholeGroup {
  int groupNumber;
  LeaguePlayer player1;
  LeaguePlayer player2;
  int points;

  CornholeGroup({
    required this.groupNumber,
    required this.player1,
    required this.player2,
    required this.points,
  });
}
