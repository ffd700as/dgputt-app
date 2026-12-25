import 'package:dgputt/components/games/summary/summary_box_strip.dart';
import 'package:dgputt/components/games/summary/summary_compare_card.dart';
import 'package:dgputt/components/games/summary/summary_milestones_card.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/horizontal_gap.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/models/game_identity.dart';
import 'package:dgputt/services/data/round_summary_service.dart';
import 'package:material_ui/material_ui.dart';

/// The post-round summary body: how the round compares with the player's
/// norm, and what it moved forward.
///
/// Sits in [GameSummaryPanel]'s `summaryContent` slot, so the save/share/back
/// actions stay where they are, and pairs with [SessionSummaryHero] in its
/// `header` slot. The game's name is already in the app bar and is
/// deliberately not repeated here - the game icon on the hero carries the
/// identity.
class SessionSummaryView extends StatelessWidget {
  const SessionSummaryView({
    super.key,
    required this.summary,
    required this.score,
    required this.gameKey,
    this.gameName,
    this.gameColor,
    this.highlight,
    this.formatScore,
    this.showMilestones = true,
  });

  /// False for a round that doesn't count in the totals: it moves neither the
  /// daily goal nor a level.
  final bool showMilestones;

  final RoundSummary summary;

  /// This round's score, placed against [RoundSummary.normal].
  final int score;

  /// The game this round was. Names the level ladder ("Stormputt level 3") and
  /// tints it, from the one identity the rest of the session reads.
  final String gameKey;

  /// Names the level ladder for a game [gameKey] has no name for: one the
  /// player made.
  final String? gameName;

  /// Tints the level ladder for such a game.
  final Color? gameColor;

  /// The session's [SessionHighlightService] badge text, if any. When it
  /// names a personal achievement, the compare row shows that instead of the
  /// usual range position.
  final String? highlight;

  /// Renders a score for reading, where the scoring unit is not the shown
  /// one - survival scores by ladder rung and shows a distance.
  final String Function(int)? formatScore;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        SummaryCompareCard(
          summary: summary,
          score: score,
          highlight: highlight,
          formatScore: formatScore,
        ),
        const VerticalGap.tiny(),
        // Some games have nothing to break down - streak is one distance and
        // one unbroken run of putts, so a strip would only invent structure.
        if (summary.boxes.isNotEmpty) ...[
          SummaryBoxStrip(boxes: summary.boxes, title: summary.stripTitle),
          const VerticalGap.tiny(),
        ],
        if (showMilestones)
          SummaryMilestonesCard(
            level: summary.level,
            dailyGoal: summary.dailyGoal,
            gameKey: gameKey,
            gameName: gameName,
            gameColor: gameColor,
          ),
      ],
    );
  }
}

/// The full-bleed band above the scrollable summary: the game icon, the
/// score, and the hit rate, tinted to match [GameAppBar]'s background so it
/// reads as a continuation of the app bar rather than a card of its own.
///
/// Meant for [GameSummaryPanel]'s `header` slot - it renders outside that
/// panel's page padding, so it alone gets no side or top inset.
class SessionSummaryHero extends StatelessWidget {
  const SessionSummaryHero({
    super.key,
    required this.value,
    required this.hits,
    required this.putts,
    required this.gameKey,
    this.gameColor,
    this.gameIcon,
    this.outOf,
    this.valueCaption,
    this.distanceLabel,
    this.showHitRate = true,
    this.valueText,
    this.captionIcon,
    this.captionIconColor,
  });

  /// The headline number. Putts made for most games; putts *taken* for the
  /// count-of-putts games, where that is the score.
  final int value;

  /// Shown instead of [value] where the score is not a count - survival is
  /// scored by how far up the ladder you got, so its headline is a distance.
  final String? valueText;

  /// Putts made and taken this round, which give the hit rate underneath.
  final int hits;
  final int putts;

  /// Denominator shown after [value], e.g. "/36". Null for the games whose
  /// score isn't out of a fixed number.
  final int? outOf;

  /// Optional line naming what [value] counts, for scores that aren't
  /// self-evident (hundred's "putts for 100 hits").
  final String? valueCaption;

  /// The distance the whole round was putted from, for the games that pick
  /// one at setup. The multi-distance games leave this null - their strip
  /// already says where the putts came from, and a single label would be a
  /// lie there.
  final String? distanceLabel;

  /// Whether to state the hit rate. False where it says nothing: a streak
  /// always ends on its one miss, so its rate is just `n / (n + 1)` however
  /// the round went.
  final bool showHitRate;

  /// Optional glyph set just ahead of [valueCaption], for a caption that
  /// counts something the game already has a symbol for - survival's hearts
  /// and discs. Flows inline with the text so it wraps with it.
  final IconData? captionIcon;
  final Color? captionIconColor;

  /// The game this round was, which resolves both the glyph and the band's
  /// tint - the same key and the same two lookups the share card uses, so a
  /// game never wears one identity in the app and another on the card.
  final String gameKey;

  /// Overrides the tint [gameKey] resolves to, for a mode that runs on its own
  /// colour - survival's rienk, whose app bar the band has to match.
  final Color? gameColor;

  /// Overrides the glyph [gameKey] resolves to, for a game the player made.
  final IconData? gameIcon;

  @override
  Widget build(BuildContext context) {
    final gameColor =
        this.gameColor ?? GameIdentity.colorForKey(context, gameKey);
    final gameIcon = this.gameIcon ?? GameIdentity.iconForKey(gameKey);
    final colors = context.appColors;
    final text = context.appText;
    final dimensions = context.appDimensions;
    final percent = putts > 0 ? (hits / putts * 100).round() : 0;
    final outOf = this.outOf;
    final valueCaption = this.valueCaption;
    final distance = distanceLabel;
    final parts = [?valueCaption, if (showHitRate) '$percent% made'];
    var caption = parts.join(' · ');
    if (distance != null && distance.isNotEmpty) {
      caption = caption.isEmpty ? 'from $distance' : '$caption from $distance';
    }

    return Container(
      width: double.infinity,
      // Same tint GameAppBar gives the game colour, so this reads as a
      // continuation of the app bar rather than a card of its own.
      color: gameColor.withAlpha(20),
      // No side inset comes from the panel here (that's the point), so the
      // hero supplies the page's own horizontal margin to line its centred
      // text up with the cards below.
      padding: EdgeInsets.fromLTRB(
        dimensions.paddingPage.left,
        dimensions.paddingLarge.top,
        dimensions.paddingPage.right,
        dimensions.paddingLarge.bottom,
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(gameIcon, size: 16, color: gameColor),
              const HorizontalGap.tiny(),
              AppText.label(
                'SESSION COMPLETE',
                context: context,
                color: colors.textMuted,
                fontWeight: FontWeight.w600,
              ),
            ],
          ),
          const VerticalGap.tiny(),
          Text.rich(
            TextSpan(
              text: valueText ?? '$value',
              style: text.heading1.copyWith(
                fontSize: 36,
                fontWeight: FontWeight.w700,
                height: 1,
              ),
              children: [
                if (outOf != null && valueText == null)
                  TextSpan(
                    text: '/$outOf',
                    style: text.heading1.copyWith(
                      fontSize: 18,
                      color: colors.textMuted,
                    ),
                  ),
              ],
            ),
            textAlign: TextAlign.center,
          ),
          if (caption.isNotEmpty) ...[
            const VerticalGap.tiny(),
            Text.rich(
              TextSpan(
                children: [
                  if (captionIcon != null)
                    WidgetSpan(
                      alignment: PlaceholderAlignment.middle,
                      child: Padding(
                        padding: const EdgeInsets.only(right: 3),
                        child: Icon(
                          captionIcon,
                          size: 13,
                          color: captionIconColor ?? colors.textMuted,
                        ),
                      ),
                    ),
                  TextSpan(text: caption),
                ],
              ),
              style: text.bodySmall.copyWith(color: colors.textMuted),
              textAlign: TextAlign.center,
              // Matches the clamp AppText applies everywhere else.
              textScaler: TextScaler.linear(
                MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 1.3),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
