import 'package:dgputt/components/games/summary/summary_section.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/horizontal_gap.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/services/data/round_summary_service.dart';
import 'package:dgputt/models/game_identity.dart';
import 'package:material_ui/material_ui.dart';

/// Progress that outlives the round: the daily putt goal and the game's level
/// ladder, both already counting the round just played.
///
/// The only summary block styled as a surfaced card (matching the design
/// reference) - everything above it sits directly on the page.
class SummaryMilestonesCard extends StatelessWidget {
  const SummaryMilestonesCard({
    super.key,
    required this.level,
    required this.dailyGoal,
    required this.gameKey,
    this.gameName,
    this.gameColor,
  });

  final GameLevel level;

  /// Null when the player hasn't set a daily goal - the row is dropped rather
  /// than shown empty.
  final DailyPuttGoal? dailyGoal;

  /// The game this round was - names its level ladder and tints the card,
  /// both resolved from the one identity the session reads.
  final String gameKey;

  /// Used instead of [gameKey]'s name for a game the player made.
  final String? gameName;

  /// Used instead of [gameKey]'s colour for a game the player made.
  final Color? gameColor;

  /// Whether the round just played is the exact one that crossed into
  /// [level] - round 500 unlocking level 6, say, rather than round 501 still
  /// inside it. Level 1 has no such moment; everyone starts there.
  bool get _justLeveledUp =>
      level.levelStart > 0 && level.rounds == level.levelStart;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final dimensions = context.appDimensions;
    final goal = dailyGoal;

    return SummarySection(
      title: 'Milestones',
      child: Container(
        decoration: BoxDecoration(
          color: colors.surface,
          borderRadius: BorderRadius.circular(dimensions.radiusCard),
        ),
        padding: dimensions.paddingLarge,
        child: Column(
          children: [
            if (goal != null) ...[
              _MilestoneRow(
                label: 'Putts today',
                value: '${goal.putts}/${goal.goal}',
                progress: goal.progress,
                color: colors.secondary,
              ),
              const VerticalGap.tiny(),
            ],
            _MilestoneRow(
              label:
                  '${gameName ?? GameIdentity.forKey(gameKey)?.name ?? gameKey} '
                  'level ${level.level}',
              value: level.nextLevelAt == null
                  ? '${level.rounds} rounds'
                  : '${level.rounds}/${level.nextLevelAt}',
              progress: _justLeveledUp ? 1 : level.progress,
              color: _justLeveledUp
                  ? colors.primary
                  : gameColor ?? GameIdentity.colorForKey(context, gameKey),
              caption: _levelCaption,
              celebratory: _justLeveledUp,
            ),
          ],
        ),
      ),
    );
  }

  String get _levelCaption {
    if (_justLeveledUp) return '${level.levelStart} rounds played';
    return level.nextLevelAt == null
        ? 'Top level reached'
        : 'Progress towards next level';
  }
}

class _MilestoneRow extends StatelessWidget {
  const _MilestoneRow({
    required this.label,
    required this.value,
    required this.progress,
    required this.color,
    this.caption,
    this.celebratory = false,
  });

  final String label;
  final String value;
  final double progress;
  final Color color;
  final String? caption;

  /// Whether this round crossed into a new level. Shown as a full, gold bar
  /// topped with a trophy marker instead of the ordinary game-coloured
  /// progress, and the caption/value pick up the same gold.
  final bool celebratory;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final caption = this.caption;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Flexible(
              child: AppText.bodySmall(
                label,
                context: context,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const HorizontalGap.small(),
            AppText.bodySmall(
              value,
              context: context,
              color: celebratory ? color : null,
              fontWeight: FontWeight.bold,
            ),
          ],
        ),
        const VerticalGap.tiny(),
        Padding(
          // Room for the trophy marker to sit above the bar without
          // clipping, so it reads as a badge rather than crowding the track.
          padding: celebratory
              ? const EdgeInsets.only(top: 6)
              : EdgeInsets.zero,
          child: Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.centerRight,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(999),
                child: LinearProgressIndicator(
                  value: progress.clamp(0.0, 1.0),
                  minHeight: 8,
                  color: color,
                  backgroundColor: colors.textPrimary.withValues(alpha: 0.08),
                ),
              ),
              if (celebratory)
                Positioned(
                  right: -4,
                  top: -10,
                  child: Container(
                    width: 20,
                    height: 20,
                    decoration: BoxDecoration(
                      color: colors.primary,
                      shape: BoxShape.circle,
                      border: Border.all(color: colors.surface, width: 2),
                      boxShadow: [
                        BoxShadow(
                          color: colors.textPrimary.withValues(alpha: 0.25),
                          blurRadius: 3,
                          offset: const Offset(0, 1),
                        ),
                      ],
                    ),
                    child: Icon(
                      Icons.emoji_events,
                      size: 12,
                      // Sits on the brand yellow - see [SummaryCompareCard];
                      // `textPrimary` would go near-white in dark mode.
                      color: colors.onPrimary,
                    ),
                  ),
                ),
            ],
          ),
        ),
        if (caption != null) ...[
          const VerticalGap.tiny(),
          AppText.label(
            caption,
            context: context,
            color: celebratory ? color : colors.textMuted,
            fontWeight: celebratory ? FontWeight.bold : null,
          ),
        ],
      ],
    );
  }
}
