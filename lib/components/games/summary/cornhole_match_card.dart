import 'package:dgputt/components/games/summary/summary_section.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/horizontal_gap.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/services/data/cornhole_match_service.dart';
import 'package:material_ui/material_ui.dart';

/// The cornhole summary's centrepiece: the match read as a *matchup* rather
/// than a score. A verdict line sized to how likely the result was, the
/// pre-match win odds as a bar, and the opponent's form when it strayed from
/// their skill level.
///
/// Cornhole has no "normal range" - the score depends on a simulated
/// opponent - so where the other games place the round in the player's own
/// band, this card places the player against the opponent.
class CornholeMatchCard extends StatelessWidget {
  const CornholeMatchCard({super.key, required this.insight});

  final CornholeMatchInsight insight;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;

    // Same colour language as the range verdicts: green for the expected
    // good result, blue for beating expectations (an upset win), orange for
    // the wrong side.
    final verdictColor = insight.won
        ? (insight.underdog ? colors.secondary : colors.success)
        : colors.warning;
    final formLine = insight.formLine;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          decoration: BoxDecoration(
            color: verdictColor.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(
              context.appDimensions.radiusCard,
            ),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                insight.won ? Icons.emoji_events : Icons.sports_mma,
                size: 16,
                color: verdictColor,
              ),
              const HorizontalGap.tiny(),
              Flexible(
                child: AppText.bodySmall(
                  insight.headline,
                  context: context,
                  color: verdictColor,
                  fontWeight: FontWeight.bold,
                  textAlign: TextAlign.center,
                ),
              ),
            ],
          ),
        ),
        const VerticalGap.tiny(),
        SummarySection(
          title: 'The matchup',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _OddsBar(
                winPercent: insight.winPercent,
                opponentName: insight.opponentName,
              ),
              const VerticalGap.tiny(),
              AppText.bodySmall(insight.oddsLine, context: context),
              if (formLine != null) ...[
                const VerticalGap.tiny(),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Icon(
                        insight.opponentForm == OpponentForm.hot
                            ? Icons.local_fire_department
                            : Icons.ac_unit,
                        size: 14,
                        color: colors.textMuted,
                      ),
                    ),
                    const HorizontalGap.tiny(),
                    Expanded(
                      child: AppText.bodySmall(
                        formLine,
                        context: context,
                        color: colors.textMuted,
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

/// The pre-match odds as one bar: the player's share filled, the opponent's
/// left muted, with the two percentages at the ends.
class _OddsBar extends StatelessWidget {
  const _OddsBar({required this.winPercent, required this.opponentName});

  final int winPercent;
  final String opponentName;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            AppText.label(
              'YOU $winPercent%',
              context: context,
              color: colors.textPrimary,
              fontWeight: FontWeight.bold,
            ),
            AppText.label(
              '${opponentName.toUpperCase()} ${100 - winPercent}%',
              context: context,
              color: colors.textMuted,
              fontWeight: FontWeight.bold,
            ),
          ],
        ),
        const VerticalGap.tiny(),
        ClipRRect(
          borderRadius: BorderRadius.circular(999),
          child: LinearProgressIndicator(
            value: winPercent / 100,
            minHeight: 8,
            color: context.gameColors.cornhole,
            backgroundColor: colors.textPrimary.withValues(alpha: 0.08),
          ),
        ),
      ],
    );
  }
}
