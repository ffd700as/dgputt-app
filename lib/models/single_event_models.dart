import 'package:dgputt/models/check_in_mode.dart';
import 'package:dgputt/models/event_location.dart';
import 'package:dgputt/models/league_event_enums.dart';
import 'package:dgputt/models/league_models.dart';

class SingleEventInstance {
  String? id;
  String? title;
  String? date;

  /// End of a Flex event's playing window. See [LeagueEvent.endDate].
  String? endDate;
  String? description;
  String? location;

  /// Structured location with lat/lng. Stored alongside [location] for backwards compatibility.
  EventLocation? locationData;

  EventFormat? format;
  String? type;
  bool? isFeatured;
  bool? archived;
  bool? started;
  bool? finished;
  bool? checkIn;
  CheckInMode? checkInMode;
  bool? registration;
  bool? divisionsEnabled;
  int? limit;
  int? rounds;
  int? dstIndex;
  bool? winByTwo;
  int? pointsToWin;
  bool? maxSetsEnabled;
  int? maxSets;
  String? createdBy;
  List<String>? admins;
  bool? usePin;
  String? pin;
  List<String>? divisions;
  PlayerMode playerMode;
  DoublesPairingMode doublesPairingMode;
  int? stormPuttPutts;
  int? playerCount;

  SingleEventInstance({
    this.id,
    this.title,
    this.date,
    this.endDate,
    this.description,
    this.location,
    this.locationData,
    this.format,
    this.type,
    this.isFeatured,
    this.archived,
    this.started,
    this.finished,
    this.checkIn,
    this.checkInMode,
    this.registration,
    this.divisionsEnabled,
    this.limit,
    this.rounds,
    this.dstIndex,
    this.winByTwo,
    this.pointsToWin,
    this.maxSetsEnabled,
    this.maxSets,
    this.createdBy,
    this.admins,
    this.usePin,
    this.pin,
    this.divisions,
    this.playerMode = PlayerMode.singles,
    this.doublesPairingMode = DoublesPairingMode.random,
    this.stormPuttPutts,
    this.playerCount,
  });

  SingleEventInstance copyWith({
    String? id,
    String? title,
    String? date,
    String? endDate,
    String? description,
    String? location,
    EventLocation? locationData,
    EventFormat? format,
    String? type,
    bool? isFeatured,
    bool? archived,
    bool? started,
    bool? finished,
    bool? checkIn,
    CheckInMode? checkInMode,
    bool? registration,
    bool? divisionsEnabled,
    int? limit,
    int? rounds,
    int? dstIndex,
    bool? winByTwo,
    int? pointsToWin,
    bool? maxSetsEnabled,
    int? maxSets,
    String? createdBy,
    List<String>? admins,
    bool? usePin,
    String? pin,
    List<String>? divisions,
    PlayerMode? playerMode,
    DoublesPairingMode? doublesPairingMode,
    int? stormPuttPutts,
    int? playerCount,
  }) {
    return SingleEventInstance(
      id: id ?? this.id,
      title: title ?? this.title,
      date: date ?? this.date,
      endDate: endDate ?? this.endDate,
      description: description ?? this.description,
      location: location ?? this.location,
      locationData: locationData ?? this.locationData,
      format: format ?? this.format,
      type: type ?? this.type,
      isFeatured: isFeatured ?? this.isFeatured,
      archived: archived ?? this.archived,
      started: started ?? this.started,
      finished: finished ?? this.finished,
      checkIn: checkIn ?? this.checkIn,
      checkInMode: checkInMode ?? this.checkInMode,
      registration: registration ?? this.registration,
      divisionsEnabled: divisionsEnabled ?? this.divisionsEnabled,
      limit: limit ?? this.limit,
      rounds: rounds ?? this.rounds,
      dstIndex: dstIndex ?? this.dstIndex,
      winByTwo: winByTwo ?? this.winByTwo,
      pointsToWin: pointsToWin ?? this.pointsToWin,
      maxSetsEnabled: maxSetsEnabled ?? this.maxSetsEnabled,
      maxSets: maxSets ?? this.maxSets,
      createdBy: createdBy ?? this.createdBy,
      admins: admins ?? this.admins,
      usePin: usePin ?? this.usePin,
      pin: pin ?? this.pin,
      divisions: divisions ?? this.divisions,
      playerMode: playerMode ?? this.playerMode,
      doublesPairingMode: doublesPairingMode ?? this.doublesPairingMode,
      stormPuttPutts: stormPuttPutts ?? this.stormPuttPutts,
      playerCount: playerCount ?? this.playerCount,
    );
  }

  factory SingleEventInstance.fromJson(Map<String, dynamic> json) {
    final LeagueEvent parsedEvent = LeagueEvent.fromJson(json);
    return SingleEventInstance(
      id: json['id']?.toString(),
      title: parsedEvent.title,
      date: parsedEvent.date,
      endDate: parsedEvent.endDate,
      description: parsedEvent.description,
      location: parsedEvent.location,
      locationData: parsedEvent.locationData,
      format: parsedEvent.format,
      type: parsedEvent.type,
      isFeatured: json['isFeatured'] == true,
      archived: json['archived'] == true,
      started: parsedEvent.started == true,
      finished: parsedEvent.finished == true,
      checkIn: parsedEvent.checkIn == true,
      checkInMode: parsedEvent.resolvedCheckInMode,
      registration: parsedEvent.registration == true,
      divisionsEnabled: parsedEvent.divisionsEnabled == true,
      limit: parsedEvent.limit,
      rounds: parsedEvent.rounds,
      dstIndex: parsedEvent.dstIndex,
      winByTwo: parsedEvent.winByTwo == true,
      pointsToWin: parsedEvent.pointsToWin,
      maxSetsEnabled: parsedEvent.maxSetsEnabled,
      maxSets: parsedEvent.maxSets,
      createdBy: json['createdBy']?.toString(),
      admins: json['admins'] is List
          ? List<String>.from(json['admins'] as List)
          : null,
      usePin: json['usePin'] == true,
      pin: json['pin']?.toString() ?? '',
      divisions: parsedEvent.divisions,
      playerMode: parsedEvent.playerMode,
      doublesPairingMode: parsedEvent.doublesPairingMode,
      stormPuttPutts: parsedEvent.stormPuttPutts,
      playerCount: (json['playerCount'] as num?)?.toInt(),
    );
  }

  Map<String, dynamic> toJson() {
    final LeagueEvent event = LeagueEvent(
      id: id,
      title: title,
      date: date,
      endDate: endDate,
      description: description,
      location: location,
      locationData: locationData,
      format: format,
      type: type,
      checkIn: checkIn,
      checkInMode: checkInMode,
      started: started,
      limit: limit,
      rounds: rounds,
      finished: finished,
      registration: registration,
      divisionsEnabled: divisionsEnabled,
      divisions: divisions,
      dstIndex: dstIndex,
      winByTwo: winByTwo,
      pointsToWin: pointsToWin,
      maxSetsEnabled: maxSetsEnabled ?? false,
      maxSets: maxSets,
      playerMode: playerMode,
      doublesPairingMode: doublesPairingMode,
      stormPuttPutts: stormPuttPutts,
    );
    final Map<String, dynamic> payload = event.toJson();
    payload['isFeatured'] = isFeatured ?? false;
    payload['archived'] = archived ?? false;
    payload['createdBy'] = createdBy;
    payload['admins'] = admins ?? const <String>[];
    payload['usePin'] = usePin ?? false;
    payload['pin'] = pin ?? '';
    return payload;
  }

  Map<String, dynamic> toDataJson() {
    return {
      'title': title,
      'date': date,
      'endDate': endDate,
      'description': description,
      'location': location,
      if (locationData != null) 'locationData': locationData!.toJson(),
      'type': type,
      'format': () {
        if (format == EventFormat.stormputt) {
          return (stormPuttPutts == 18) ? 'stormputt18' : 'stormputt';
        }
        return format?.name;
      }(),
      'started': started ?? false,
      'finished': finished ?? false,
      'archived': archived ?? false,
      'isFeatured': isFeatured ?? false,
      'limit': limit,
      'dstIndex': dstIndex,
      'divisionsEnabled': divisionsEnabled ?? false,
      if (divisions != null && divisions!.isNotEmpty) 'divisions': divisions,
      'playerMode': playerMode.name,
      'createdBy': createdBy,
      'playerCount': playerCount ?? 0,
    };
  }

  LeagueEvent toLeagueEvent() {
    return LeagueEvent(
      id: id,
      title: title,
      date: date,
      endDate: endDate,
      description: description,
      location: location,
      locationData: locationData,
      type: type,
      format: format,
      checkIn: checkIn,
      checkInMode: checkInMode,
      started: started,
      limit: limit,
      rounds: rounds,
      finished: finished,
      registration: registration,
      divisionsEnabled: divisionsEnabled,
      divisions: divisions,
      currentRound: 0,
      dstIndex: dstIndex,
      winByTwo: winByTwo,
      pointsToWin: pointsToWin,
      maxSetsEnabled: maxSetsEnabled ?? false,
      maxSets: maxSets,
      playerMode: playerMode,
      doublesPairingMode: doublesPairingMode,
      stormPuttPutts: stormPuttPutts,
    );
  }

  /// The Flex end time in local time, or null when there is none.
  DateTime? get parsedEndDate {
    if (eventType != EventType.flex) return null;
    final String raw = endDate?.trim() ?? '';
    if (raw.isEmpty) return null;
    return DateTime.tryParse(raw)?.toLocal();
  }

  /// The date this event is shown and sorted by. See [LeagueEvent.listDate].
  DateTime? listDate([DateTime? now]) {
    final DateTime? start = parsedDate;
    final DateTime? end = parsedEndDate;
    if (start == null || end == null) return start;
    final bool begun =
        finished == true || !(now ?? DateTime.now()).isBefore(start);
    return begun ? end : start;
  }

  /// Whether [listDate] is the end time rather than the start.
  bool listsByEnd([DateTime? now]) {
    final DateTime? end = parsedEndDate;
    return end != null && listDate(now) == end;
  }

  DateTime? get parsedDate {
    final String raw = date?.trim() ?? '';
    if (raw.isEmpty) return null;
    return DateTime.tryParse(raw);
  }

  /// Competition mode (classic / flex / team / bracket).
  EventType get eventType => parseEventType(type);

  /// The check-in mode, from the legacy [checkIn] flag when none is stored.
  CheckInMode get resolvedCheckInMode =>
      checkInMode ?? (checkIn == true ? CheckInMode.player : CheckInMode.none);

  /// True when the event has no physical venue.
  ///
  /// 'remote' is the old wording and still occurs in stored events.
  bool get isOnline {
    final String? normalized = location?.toLowerCase().trim();
    return normalized == 'online' || normalized == 'remote';
  }
}
