import 'package:dgputt/design_system/horizontal_gap.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/screens/league/views/event/views/results/components/results_position_badge.dart';
import 'package:dgputt/screens/league/views/event/views/results/components/results_table_header.dart';
import 'package:material_ui/material_ui.dart';

/// One row of an event table, whichever format the event is.
///
/// The row is a `ListTile`: position badge and [content] in the title, the hit
/// percentage ending it, and the score in the trailing slot - the columns
/// [ResultsTableHeader] labels. Pass [children] for a row that expands into
/// details, or [onTap] for one that opens a sheet.
class ResultsRowTile extends StatelessWidget {
  const ResultsRowTile({
    super.key,
    this.tileKey,
    required this.position,
    required this.content,
    required this.percentLabel,
    required this.scoreLabel,
    this.scoreFlag = false,
    this.scoreSubLabel,
    this.wideScore = false,
    this.widePercent = false,
    this.positionColor,
    this.showStatus = false,
    this.statusColor,
    this.highlight = false,
    this.compact = false,
    this.background,
    this.verticalPadding = 0,
    this.childrenPadding = EdgeInsets.zero,
    this.onTap,
    this.children,
    this.isExpanded = false,
    this.onExpansionChanged,
  }) : assert(children == null || onTap == null);

  /// Key for the tile itself, keeping expansion state with the right row.
  final Key? tileKey;

  final int? position;

  /// The middle of the row: name, and whatever badges the format adds.
  final Widget content;

  final String percentLabel;
  final String scoreLabel;

  /// Shows a flag before the score: the player reached the target in a
  /// target-score round.
  final bool scoreFlag;

  /// Small muted line under the score, e.g. the time that settles an
  /// equal score.
  final String? scoreSubLabel;

  /// Widens the score column and keeps its text at full size, for times.
  /// Must match the header's [ResultsTableHeader.wideScore].
  final bool wideScore;

  /// Widens the column inside the title, for Survival letters. Must match
  /// the header's [ResultsTableHeader.widePercent].
  final bool widePercent;

  /// Overrides the position number's colour, for podium places.
  final Color? positionColor;

  /// Reserves the match status column between the hit percentage and the score, so every row lines up with the header.
  final bool showStatus;

  /// The status dot's colour, or null for a row with no match to show.
  final Color? statusColor;

  /// Outlines the row, marking it as the viewer's own.
  final bool highlight;

  /// The smaller row used for team members inside an expanded team.
  final bool compact;

  final Color? background;
  final double verticalPadding;
  final EdgeInsetsGeometry childrenPadding;

  final VoidCallback? onTap;
  final List<Widget>? children;
  final bool isExpanded;
  final ValueChanged<bool>? onExpansionChanged;

  @override
  Widget build(BuildContext context) {
    final Color surface =
        background ??
        (compact
            ? context.appColors.surfaceMutedStrong
            : context.appColors.surface);
    final Color invisible = context.appColors.surface.withValues(alpha: 0);

    final Widget title = Padding(
      padding: const EdgeInsets.only(left: ResultsTableMetrics.rowInset),
      child: Row(
        children: [
          ResultsPositionBadge(
            position: position,
            compact: compact,
            textColor: positionColor,
          ),
          Expanded(child: content),
          SizedBox(
            width: ResultsTableMetrics.percentColumn(
              compact,
              tight: showStatus,
              wide: widePercent,
            ),
            // One line always: long labels (Survival letters over several
            // rounds) shrink rather than wrap.
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: AppText.bodySmall(
                percentLabel,
                color: context.appColors.textMuted,
                maxLines: 1,
              ),
            ),
          ),
          if (showStatus)
            SizedBox(
              width: ResultsTableMetrics.statusColumn,
              child: statusColor == null
                  ? null
                  : Align(
                      alignment: Alignment.centerRight,
                      child: Container(
                        width: 12,
                        height: 12,
                        decoration: BoxDecoration(
                          color: statusColor,
                          shape: BoxShape.circle,
                        ),
                      ),
                    ),
            ),
        ],
      ),
    );
    final Widget trailing = SizedBox(
      width: ResultsTableMetrics.scoreColumn(
        compact,
        tight: showStatus,
        wide: wideScore,
      ),
      child: () {
        final Widget main = compact && !wideScore
            ? AppText.bodySmall(scoreLabel, fontWeight: FontWeight.bold)
            : AppText.body(scoreLabel, fontWeight: FontWeight.bold);
        final String? sub = scoreSubLabel;
        final Widget text = sub == null
            ? main
            : Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  main,
                  AppText.label(sub, color: context.appColors.textMuted),
                ],
              );
        // Long labels (HORSE letters) shrink to the column.
        if (!scoreFlag) {
          return FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: text,
          );
        }
        return FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Semantics(
                label: 'Reached the target',
                child: Icon(
                  Icons.flag,
                  size: compact ? 12 : 14,
                  color: context.appColors.success,
                ),
              ),
              const HorizontalGap.tiny(),
              text,
            ],
          ),
        );
      }(),
    );
    final EdgeInsets tilePadding = EdgeInsets.symmetric(
      vertical: verticalPadding,
    );

    // Both branches put the ListTile inside a one pixel border, so the columns
    // land in the same place whether the row expands or opens a sheet.
    final Widget tile = children == null
        ? Container(
            // The border is invisible, but its pixel of padding is what keeps
            // this row's columns level with an expanding row's. The colour
            // goes on the Material so the tap still ripples.
            decoration: BoxDecoration(border: Border.all(color: invisible)),
            child: Material(
              color: surface,
              child: ListTile(
                key: tileKey,
                contentPadding: tilePadding,
                horizontalTitleGap: ResultsTableMetrics.gap(tight: showStatus),
                onTap: onTap,
                title: title,
                trailing: trailing,
              ),
            ),
          )
        : ExpansionTile(
            key: tileKey,
            initiallyExpanded: isExpanded,
            onExpansionChanged: onExpansionChanged,
            backgroundColor: surface,
            collapsedBackgroundColor: surface,
            tilePadding: tilePadding,
            childrenPadding: childrenPadding,
            expansionAnimationStyle: const AnimationStyle(
              curve: Curves.easeInOut,
              duration: Duration(milliseconds: 400),
            ),
            collapsedShape: Border.all(color: invisible),
            shape: Border.all(color: invisible),
            title: title,
            trailing: trailing,
            children: children!,
          );

    return Container(
      margin: EdgeInsets.symmetric(vertical: compact ? 0 : 2),
      decoration: BoxDecoration(
        border: highlight
            ? Border.all(color: context.appColors.primary, width: 2)
            : Border.all(width: 0, color: invisible),
        borderRadius: BorderRadius.circular(8.0),
      ),
      child: ClipRRect(borderRadius: BorderRadius.circular(8.0), child: tile),
    );
  }
}
