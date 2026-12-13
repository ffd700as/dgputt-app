enum EventState { notStarted, ongoing, finished }

enum EventRegistrationState { open, closed }

enum EventRoundState { notStarted, ongoing, finished }

enum EventType { classic, flex, team, bracket }

enum EventFormat { stormputt, cornhole, stations }

enum PlayerMode { singles, doubles }

/// How doubles teams are formed.
///
/// [manual] and [random] fix a team for the whole event. [float] redraws
/// teams every round and is Cornhole only; see [FloatingTeamsService].
enum DoublesPairingMode { manual, random, float }

/// Whether [DoublesPairingMode.float] can be chosen for an event of this shape.
///
/// Redrawing teams each round needs the match tree only classic cornhole has.
/// Shared by the create and edit forms, which each held their own copy of this
/// rule: the setup form offers the option on it, and normalises a stored float
/// away when it no longer holds. An event can carry a float pairing its format
/// no longer allows, so anywhere a pairing is read back has to ask this before
/// showing it.
bool floatingTeamsAllowed({EventFormat? format, EventType? type}) =>
    format == EventFormat.cornhole && type == EventType.classic;

/// How a bracket's first round is drawn, chosen by the admin at the moment
/// they generate it rather than set up front on the event.
enum BracketDrawMode {
  /// Shuffled. No seeds are reported.
  random,

  /// Ranked by current putting rating, strongest first.
  rating,

  /// Ranked by where players finished in the event they were copied from.
  /// Only offered when at least one of them carries such a placement.
  placement,
}
