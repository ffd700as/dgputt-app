import 'package:dgputt/design_system/app_text.dart';
import 'package:material_ui/material_ui.dart';

/// Column geometry shared by the results rows and their header.
///
/// A row is a `ListTile` (inside an `ExpansionTile` when it expands), so the
/// score sits in the tile's `trailing` slot: `ListTile` pins that flush right
/// and leaves a 16px gap before the title. Keeping the numbers here means the
/// header cannot drift away from the columns it labels.
class ResultsTableMetrics {
  const ResultsTableMetrics._();

  /// Left inset of a row's position badge.
  static const double rowInset = 8;

  /// `ListTile`'s gap between the title and the trailing slot.
  static const double trailingGap = 16;

  /// A row's border insets its `ListTile` by a pixel on each side, so the
  /// header has to give up the same pixel.
  static const double tileBorder = 1;

  static double positionColumn(bool compact) => compact ? 22 : 28;

  /// Hit percentage, the last column inside the row title. [tight] squeezes
  /// the trailing columns to make room for the match status column; [wide]
  /// makes room for Survival letters.
  static double percentColumn(
    bool compact, {
    bool tight = false,
    bool wide = false,
  }) => wide
      ? (tight ? 60 : (compact ? 64 : 72))
      : (tight ? 36 : (compact ? 40 : 48));

  /// Score, the tile's trailing slot. [wide] makes room for HORSE letters
  /// at full size.
  static double scoreColumn(
    bool compact, {
    bool tight = false,
    bool wide = false,
  }) => wide
      ? (tight ? 52 : (compact ? 58 : 64))
      : (tight ? 30 : (compact ? 36 : 40));

  /// Match status dot, ahead of the hit percentage.
  static const double statusColumn = 20;

  /// The title-to-trailing gap, which [trailingGap] gives up when [tight].
  static double gap({bool tight = false}) => tight ? 8 : trailingGap;
}

/// Header above an event table: position, player, hit percentage and the
/// score the format counts.
class ResultsTableHeader extends StatelessWidget {
  const ResultsTableHeader({
    super.key,
    this.compact = false,
    this.playerLabel = 'Player',
    this.scoreLabel = 'Score',
    this.percentLabel = 'Hit%',
    this.showStatus = false,
    this.wideScore = false,
    this.widePercent = false,
  });

  /// Widens the column inside the row title, for Survival letters. Must
  /// match the rows' [ResultsRowTile.widePercent].
  final bool widePercent;

  /// Widens the score column, for HORSE letters.
  final bool wideScore;

  /// Adds the live match status column between the hit percentage and the score.
  final bool showStatus;

  final bool compact;

  /// 'Player' for singles rows, 'Team' when the list is teams.
  final String playerLabel;

  /// What the trailing column counts: hits for the putting formats, won
  /// matches for cornhole.
  final String scoreLabel;

  /// The column inside the row title: hit percentage, or the score where
  /// the trailing column holds something else (Survival lives).
  final String percentLabel;

  @override
  Widget build(BuildContext context) {
    Widget cell(double width, String label) => SizedBox(
      width: width,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: AppText.bodySmall(label, fontWeight: FontWeight.bold),
      ),
    );

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        ResultsTableMetrics.tileBorder,
        0,
        ResultsTableMetrics.tileBorder,
        2,
      ),
      child: Row(
        children: [
          const SizedBox(width: ResultsTableMetrics.rowInset),
          cell(ResultsTableMetrics.positionColumn(compact), '#'),
          Expanded(
            child: AppText.bodySmall(
              playerLabel,
              fontWeight: FontWeight.bold,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          cell(
            ResultsTableMetrics.percentColumn(
              compact,
              tight: showStatus,
              wide: widePercent,
            ),
            percentLabel,
          ),
          if (showStatus)
            const SizedBox(width: ResultsTableMetrics.statusColumn),
          SizedBox(width: ResultsTableMetrics.gap(tight: showStatus)),
          cell(
            ResultsTableMetrics.scoreColumn(
              compact,
              tight: showStatus,
              wide: wideScore,
            ),
            scoreLabel,
          ),
        ],
      ),
    );
  }
}
