import 'package:dgputt/components/games/share/share_card_data.dart';
import 'package:dgputt/models/league_event_enums.dart';
import 'package:material_ui/material_ui.dart';

/// One player's finished league event, as the share card needs it.
///
/// Built once when the event is rated and carried through the popup, the
/// event menu's Share entry and the share sheet, so all three show the same
/// numbers without re-deriving them.
class LeagueEventCardData {
  const LeagueEventCardData({
    required this.eventId,
    required this.eventTitle,
    required this.format,
    this.leagueName,
    this.isSingleEvent = false,
    required this.place,
    required this.fieldSize,
    required this.hits,
    required this.putts,
    required this.date,
    this.ratingOld,
    this.ratingNew,
    this.ratingDelta,
    this.distanceLabel,
    this.flag,
  });

  final String eventId;
  final String eventTitle;
  final EventFormat format;

  /// The league this event belongs to, as the card's title. Null or blank
  /// where the league is not known, and the format names the card instead.
  final String? leagueName;

  /// Whether this is a standalone single event rather than a league's.
  ///
  /// A single event has no league over it, so it leads with its own name and
  /// carries the game underneath, where a league event carries its league.
  final bool isSingleEvent;

  /// Finishing position in the event field, shared on a tie.
  final int place;
  final int fieldSize;
  final int hits;
  final int putts;

  /// Null when the event was not rated.
  final int? ratingOld;
  final int? ratingNew;
  final int? ratingDelta;

  /// Putting distance in the viewer's own units, e.g. `7.5m`.
  final String? distanceLabel;

  /// Country flag emoji from the player's profile, shown top-right.
  final String? flag;

  final DateTime date;

  bool get isRated => ratingNew != null && ratingDelta != null;

  /// Percentage of putts made, rounded to a whole number.
  int get hitPercent => putts <= 0 ? 0 : ((hits / putts) * 100).round();
}

/// The card for a finished league event.
///
/// Same card and same sheet the games and matches share through. Where a match
/// reports a scoreline and who it beat, a league event reports where the
/// player came in the field and how much of it they made.
ShareCardData buildLeagueEventShareData(LeagueEventCardData data) {
  return ShareCardData(
    gameKey: shareGameKeyFor(data.format),
    title: data.isSingleEvent
        ? singleEventCardTitle(data.format, eventTitle: data.eventTitle)
        : leagueCardTitle(data.format, leagueName: data.leagueName),
    // No league glyph exists as an asset, and the trophy is already what the
    // app uses for standings everywhere else.
    iconData: Icons.emoji_events,
    // The figure keeps the full hero size; only the ordinal letters shrink.
    score: placeNumber(data.place),
    scoreOrdinal: placeOrdinalSuffix(data.place),
    // Labelled on both sides, so the card rules the two apart and sets them as
    // two figures of one line rather than a score and its qualifier.
    scoreCaption: 'Place',
    scoreUnit: '${data.hitPercent}%',
    // Named, so the figure beside the placement cannot be misread as anything
    // but the share of putts made.
    scoreUnitCaption: 'HITS',
    // A league event names the event under its league; a single event has no
    // league to name, so its own title leads and the game sits under it.
    scoreSubtitle: data.isSingleEvent
        ? leagueGameLabel(data.format).toUpperCase()
        : leagueCardSubtitle(data.format, eventTitle: data.eventTitle),
    highlight: data.isSingleEvent ? singleEventBadge : leagueBadge,
    stat: data.isRated
        ? ShareStat(
            'NEW RATING',
            '${data.ratingNew}',
            valueSuffix: ratingSwingLabel(data.ratingDelta!),
          )
        : null,
    secondaryStat: (data.distanceLabel == null || data.distanceLabel!.isEmpty)
        ? null
        : ShareStat('RANGE', data.distanceLabel!),
    flag: data.flag,
    date: data.date,
  );
}

/// What the card's badge says on a single event, branding the mode the way a
/// match card brands DGPUTT MATCHES.
const String singleEventBadge = 'DGPUTT EVENT';

/// What the card's badge says on a league event, branding the mode the way a
/// match card brands DGPUTT MATCHES.
const String leagueBadge = 'PUTTING LEAGUE';

/// "(+9)" - what this event did to the rating, trailing where it now stands.
String ratingSwingLabel(int delta) => '(${delta > 0 ? '+' : ''}$delta)';

/// Accent and fallback glyph key, matching the keys the games share under.
String shareGameKeyFor(EventFormat? format) {
  switch (format) {
    case EventFormat.cornhole:
      return 'cornhole';
    case EventFormat.stations:
      return 'stations';
    case EventFormat.stormputt:
    default:
      return 'stormputt';
  }
}

/// The card's title line: the league's own name.
///
/// Falls back to the format followed by LEAGUE where the league is unknown,
/// so the card never prints an empty headline.
String leagueCardTitle(EventFormat? format, {String? leagueName}) {
  final String name = leagueName?.trim() ?? '';
  if (name.isNotEmpty) return name;
  return '${leagueGameLabel(format)} League';
}

/// A single event's title line: the event's own name.
///
/// Falls back to the game where the event carries no title, so the card never
/// prints an empty headline.
String singleEventCardTitle(EventFormat? format, {String? eventTitle}) {
  final String title = eventTitle?.trim() ?? '';
  if (title.isNotEmpty) return title;
  return '${leagueGameLabel(format)} Event';
}

/// The card's subtitle: the event's own name, under the league above it.
///
/// Falls back to the game where an event carries no title, so the line is
/// never blank.
String leagueCardSubtitle(EventFormat? format, {String? eventTitle}) {
  final String title = eventTitle?.trim() ?? '';
  if (title.isNotEmpty) return title.toUpperCase();
  return leagueGameLabel(format).toUpperCase();
}

/// The game the event was played in, as the card's subtitle says it.
String leagueGameLabel(EventFormat? format) {
  switch (format) {
    case EventFormat.cornhole:
      return 'Cornhole';
    case EventFormat.stations:
      return 'Stations';
    case EventFormat.stormputt:
    default:
      return 'StormPutt';
  }
}

/// `1st`, `2nd`, `3rd`, `4th` … including the 11th–13th exceptions.
String placeLabel(int place) =>
    '${placeNumber(place)}${placeOrdinalSuffix(place)}';

/// Just the figure: `3` of `3rd`, or `-` when the place is unknown.
String placeNumber(int place) => place <= 0 ? '-' : '$place';

/// Just the ordinal letters: `rd` of `3rd`, empty when the place is unknown.
///
/// Split from the figure so the card can set the number at the full hero size
/// and the letters well under it.
String placeOrdinalSuffix(int place) {
  if (place <= 0) return '';
  final int lastTwo = place % 100;
  if (lastTwo >= 11 && lastTwo <= 13) return 'th';
  switch (place % 10) {
    case 1:
      return 'st';
    case 2:
      return 'nd';
    case 3:
      return 'rd';
    default:
      return 'th';
  }
}
