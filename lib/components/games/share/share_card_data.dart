import 'package:material_ui/material_ui.dart';

/// A labelled support stat shown under the score (e.g. label "MADE",
/// value "86%").
class ShareStat {
  const ShareStat(
    this.label,
    this.value, {
    this.valueSuffix,
    this.icon,
    this.iconColor,
  });

  final String label;
  final String value;

  /// A qualifier trailing [value], set smaller and muted so it reads as
  /// subordinate to the number rather than competing with it - a rating's
  /// swing next to the rating itself. Same treatment the hero score gives its
  /// unit.
  final String? valueSuffix;

  /// Optional glyph displayed immediately after [value].
  final IconData? icon;

  /// Optional token-resolved colour for [icon].
  final Color? iconColor;
}

/// AIM's visual result block: basket hit map plus its three key measures.
class ShareAimResult {
  const ShareAimResult({
    required this.score,
    required this.accuracy,
    required this.precision,
    required this.hitOffsets,
    required this.missOffsets,
  });

  final int score;
  final double accuracy;
  final double precision;
  final List<Offset> hitOffsets;
  final List<Offset> missOffsets;
}

/// What kind of thing the hero score is, which is what decides how big it is
/// set. The card owns the sizes; a surface only says which of these it has.
enum ShareScoreLayout {
  /// One number - a drill's result. Set as large as the card allows.
  single,

  /// Two scores and a separator, e.g. `11-7` or `571-406`. Sized down as the
  /// scoreline lengthens so it stays on its own line, and paired with a larger
  /// subtitle, since a match's headline is the standing beneath the numbers.
  scoreline,
}

/// How a [ShareCardData.scoreUnit] relates to the score it trails.
enum ShareScoreUnitStyle {
  /// A qualifier the score is read without - `/ 36`. Set small and muted so it
  /// stays subordinate to the number.
  subordinate,

  /// Part of the value itself - the `m` of `10m`. Set close to the score's own
  /// size and colour, with no gap, so the two read as one word.
  attached,
}

/// Surface-agnostic payload for the shared card frame ([ShareCard]).
///
/// Shape follows the drill session card design: a per-game identity, a hero
/// score with an optional unit, a highlight/PB descriptor, support stats, and
/// a date. Any surface (drill, round, compete, progress) builds one of
/// these and feeds it to the share flow - see `ShareSheet`.
class ShareCardData {
  const ShareCardData({
    required this.gameKey,
    required this.title,
    required this.score,
    required this.date,
    this.scoreLayout = ShareScoreLayout.single,
    this.scoreUnit,
    this.scoreUnitStyle = ShareScoreUnitStyle.subordinate,
    this.scoreUnitScale = 1.0,
    this.scoreCaption,
    this.scoreUnitCaption,
    this.scoreOrdinal,
    this.scoreSubtitle,
    this.aimResult,
    this.highlight,
    this.iconAsset,
    this.iconData,
    this.color,
    this.stat,
    this.secondaryStat,
    this.flag,
  });

  /// Game identifier used to resolve the accent colour + icon
  /// (see [GameIdentity]). E.g. `stormputt`, `jyly`, `cornhole`.
  final String gameKey;

  /// Overrides the accent colour [gameKey] resolves to, for a game the player
  /// made.
  final Color? color;

  /// Drill/game display name. Rendered uppercase in the game's accent colour.
  final String title;

  /// Hero value, e.g. `31`.
  final String score;

  /// What [score] is, which is how the card sizes it and its subtitle.
  final ShareScoreLayout scoreLayout;

  /// Optional unit shown next to [score], e.g. `/ 36` or the `m` of `10m`.
  final String? scoreUnit;

  /// How [scoreUnit] relates to [score].
  final ShareScoreUnitStyle scoreUnitStyle;

  /// Multiplier on a subordinate [scoreUnit]'s size.
  ///
  /// A drill's unit is a qualifier the score is read without ("/ 36") and sits
  /// at the default. Ignored where the unit is a labelled figure of its own:
  /// the card sets those with the score's ordinal so the two match.
  final double scoreUnitScale;

  /// Optional small caps label under [score], naming what the figure is - the
  /// "PLACE" under a league card's placement.
  final String? scoreCaption;

  /// Optional small caps label under a subordinate [scoreUnit], naming what
  /// the unit measures - the "HITS" beneath a league card's hit percentage.
  ///
  /// Set on both sides, the two figures read as two stats rather than a number
  /// and its qualifier, and the card rules a line between them. Ignored on an
  /// attached unit, which is part of the number itself.
  final String? scoreUnitCaption;

  /// Optional ordinal tail set small and tight against [score], for a hero
  /// that is a position rather than a count: the "rd" of "3rd".
  ///
  /// Kept apart from [score] so the number keeps the full hero size while the
  /// letters stay out of its way, and apart from [scoreUnit] because it is
  /// part of the same word rather than a qualifier trailing it.
  final String? scoreOrdinal;

  /// Optional line shown between the game name and [score].
  final String? scoreSubtitle;

  /// AIM-only visual result that replaces the standard hero score.
  final ShareAimResult? aimResult;

  /// Highlight/PB descriptor (e.g. `PERSONAL BEST`). When null/empty the card
  /// shows an evergreen fallback so the badge is never empty or negative.
  ///
  /// Not every surface has an achievement to report - a head-to-head match is
  /// judged by who won, not by beating your own record - and those pass a
  /// standing line of their own here instead.
  final String? highlight;

  /// Optional SVG asset drawn in the identity circle in place of the game
  /// glyph, for a card whose subject is not one of the games - a match
  /// between two players carries the crossed swords rather than the icon of
  /// whichever game it was played with.
  final String? iconAsset;

  /// Optional glyph for the identity circle when the subject is not one of the
  /// games but has no dedicated asset - a league event carries the trophy the
  /// rest of the app already uses for standings. Ignored when [iconAsset] is
  /// set; otherwise it replaces the game's own icon.
  final IconData? iconData;

  /// Optional primary support stat under the score.
  final ShareStat? stat;

  /// Optional second support stat shown beside [stat].
  final ShareStat? secondaryStat;

  /// Optional country flag emoji (from the player's profile nationality),
  /// shown top-right on the card. Null/empty when no nationality is set.
  final String? flag;

  /// When the session happened.
  final DateTime date;
}
