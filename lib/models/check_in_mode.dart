/// How players are confirmed as present at an event.
///
/// Stored as `checkInMode` on the event. Events created before the modes
/// existed only carry the `checkIn` flag, which [CheckInMode.parse] maps to
/// [none] or [player]. The flag is still written alongside the mode (true for
/// every mode but [none]) so code that only asks "does this event use
/// check-in" keeps working.
enum CheckInMode {
  /// Everyone is checked in the moment they register.
  none,

  /// Players check themselves in from 15 minutes before the start.
  player,

  /// Nobody starts until an admin has checked them in.
  admin,

  /// Like [player], but a player at the venue is checked in automatically.
  auto;

  /// Metres from the venue within which [auto] checks a player in.
  static const double autoCheckInRadiusMeters = 100;

  /// Whether players are held back until checked in.
  bool get requiresCheckIn => this != none;

  /// Whether a player gets the Check In button themselves.
  ///
  /// [admin] leaves it to the admin, and [none] has nothing to check in.
  bool get playersCheckInThemselves => this == player || this == auto;

  String get label => switch (this) {
    none => 'No check-in',
    player => 'Player check-in',
    admin => 'Admin check-in',
    auto => 'Auto check-in',
  };

  String get description => switch (this) {
    none => 'Everyone is checked in as soon as they register.',
    player => 'Players check themselves in from 15 minutes before the start.',
    admin =>
      'Every player must be checked in by an admin before they can start.',
    auto =>
      'A player within '
          '${autoCheckInRadiusMeters.round()} m of the venue is checked in '
          'automatically from 15 minutes before the start, as long as the app '
          'is open. Players can always check in by hand.',
  };

  /// Reads the stored mode, falling back to the legacy `checkIn` flag.
  static CheckInMode parse(Object? raw, {required bool legacyCheckIn}) {
    if (raw is String) {
      for (final CheckInMode mode in CheckInMode.values) {
        if (mode.name == raw) return mode;
      }
    }
    return legacyCheckIn ? player : none;
  }
}
