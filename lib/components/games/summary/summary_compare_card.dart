import 'package:dgputt/components/games/summary/summary_section.dart';
import 'package:dgputt/components/games/summary/verdict_color.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/horizontal_gap.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/services/data/normal_range_service.dart';
import 'package:dgputt/services/data/round_summary_service.dart';
import 'package:dgputt/services/data/session_highlight_service.dart';
import 'package:material_ui/material_ui.dart';

/// Names where this round's score fell in the player's normal range - one
/// line of copy, no title, no stat boxes. When [highlight] names a genuine
/// personal achievement (a PB, a flawless round, tying a best, or a first
/// best this year/month), that takes over the row instead - beating your own
/// norm outranks describing where you landed in it, and it's shown the same
/// way the share card marks it: black text on the brand yellow.
class SummaryCompareCard extends StatelessWidget {
  const SummaryCompareCard({
    super.key,
    required this.summary,
    required this.score,
    this.highlight,
    this.formatScore,
  });

  final RoundSummary summary;

  /// The score just posted, placed against [RoundSummary.normal].
  final int score;

  /// The session's [SessionHighlightService] badge text, if any.
  final String? highlight;

  /// Renders a score for reading. The band is computed in whatever unit the
  /// game scores in, which is not always the unit it *shows* - survival
  /// scores by ladder rung and shows a distance. Defaults to the plain
  /// number.
  final String Function(int)? formatScore;

  @override
  Widget build(BuildContext context) {
    final highlight = this.highlight;
    if (highlight != null &&
        SessionHighlightService.personalAchievements.contains(highlight)) {
      return _Achievement(text: highlight);
    }

    final normal = summary.normal;
    if (normal == null) {
      return _NoBand(uncalibrated: summary.spreadUncalibrated);
    }

    final verdict = normal.verdictFor(score);
    final position = normal.positionFor(score);
    final format = formatScore ?? (int value) => '$value';
    final color = verdictColor(
      context,
      verdict,
      lowerIsBetter: summary.lowerIsBetter,
    );

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        // Same light-tint-behind-saturated-text pairing as the distance
        // tiles below, so the two rows read as one colour language.
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(context.appDimensions.radiusCard),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                _iconFor(verdict, lowerIsBetter: summary.lowerIsBetter),
                size: 16,
                color: color,
              ),
              const HorizontalGap.tiny(),
              Flexible(
                child: AppText.bodySmall(
                  '${_copyFor(position)} '
                  '${format(normal.low)}–${format(normal.high)}',
                  context: context,
                  color: color,
                  fontWeight: FontWeight.bold,
                  textAlign: TextAlign.center,
                ),
              ),
            ],
          ),
          // The band's width is sound whatever the history - it comes from
          // the shared rho table. What one or two rounds cannot pin down is
          // where the middle sits, so say that rather than let a shaky
          // centre pass as a verdict.
          if (summary.thinBaseline) ...[
            const VerticalGap.tiny(),
            AppText.label(
              summary.baselineRounds == 1
                  ? 'Based on 1 earlier round - still settling'
                  : 'Based on ${summary.baselineRounds} earlier rounds - '
                        'still settling',
              context: context,
              color: color,
              textAlign: TextAlign.center,
            ),
          ],
        ],
      ),
    );
  }

  /// The arrow points the way the *result* went, not the way the number did -
  /// in hundred, fewer putts is the round trending up.
  static IconData _iconFor(
    RangeVerdict verdict, {
    required bool lowerIsBetter,
  }) {
    switch (verdict) {
      case RangeVerdict.below:
        return lowerIsBetter ? Icons.trending_up : Icons.trending_down;
      case RangeVerdict.normal:
        return Icons.check_circle_outline;
      case RangeVerdict.above:
        return lowerIsBetter ? Icons.trending_down : Icons.trending_up;
    }
  }

  static String _copyFor(RangePosition position) {
    switch (position) {
      case RangePosition.below:
        return 'Below your usual range';
      case RangePosition.lowerEnd:
        return 'Lower end of your usual range';
      case RangePosition.middle:
        return 'In the middle of your usual range';
      case RangePosition.upperEnd:
        return 'Upper end of your usual range';
      case RangePosition.above:
        return 'Above your usual range';
    }
  }
}

/// The compare row's replacement when this round earned a personal
/// achievement - same treatment [ShareCard] gives its badge, so the summary
/// and the card the player is about to share agree with each other.
class _Achievement extends StatelessWidget {
  const _Achievement({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: colors.primary,
        borderRadius: BorderRadius.circular(context.appDimensions.radiusCard),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: AppText.bodySmall(
        text.toUpperCase(),
        context: context,
        // Content on the brand yellow, so `onPrimary` rather than the theme's
        // text colour: this row is drawn in the app's own theme, where
        // `textPrimary` turns near-white in dark mode and vanishes on yellow.
        // The share card can use `textPrimary` for the same badge only because
        // its palette is locked light.
        color: colors.onPrimary,
        fontWeight: FontWeight.bold,
        textAlign: TextAlign.center,
      ),
    );
  }
}

/// Shown when there is no band to place the round against.
///
/// Two different reasons, and they must not read alike: the player has no
/// recent history yet, which more rounds fixes - or the game has no
/// calibrated spread at all, which they cannot fix by playing. Promising
/// "a few more rounds" for the second is a promise the app cannot keep.
class _NoBand extends StatelessWidget {
  const _NoBand({required this.uncalibrated});

  final bool uncalibrated;

  @override
  Widget build(BuildContext context) {
    return SummarySection(
      title: 'Your normal range',
      child: AppText.bodySmall(
        uncalibrated
            ? 'This game does not have a normal range yet.'
            : 'Play a round or two and we can show how this one compares.',
        context: context,
        color: context.appColors.textMuted,
      ),
    );
  }
}
