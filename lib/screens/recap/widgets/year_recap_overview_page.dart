import 'package:dgputt/components/games/share/recap_parts.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/models/recap.dart';
import 'package:dgputt/screens/recap/widgets/year_recap_parts.dart';
import 'package:dgputt/utils/recap_format.dart';
import 'package:material_ui/material_ui.dart';

/// The first page: the year's putts, days and key score against the year
/// before.
class YearRecapOverviewPage extends StatelessWidget {
  const YearRecapOverviewPage({super.key, required this.recap});

  final Recap recap;

  /// The share card's type, taken down to the screen.
  static const double scale = 0.42;

  @override
  Widget build(BuildContext context) {
    final year = recap.year!;
    final score = year.keyScore;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Center(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: RecapTitlePill(recap: recap, scale: scale),
          ),
        ),
        const VerticalGap.xLarge(),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: RecapHeadline(recap: recap, scale: scale),
        ),
        const VerticalGap.xLarge(),
        YearRecapStatRow(
          stats: [
            YearRecapStat(
              value: '${recap.activity}',
              label: recap.activity == 1 ? 'day putted' : 'days putted',
              change: recap.activityDelta == null
                  ? null
                  : RecapChange('${recap.activityDelta}'),
            ),
            if (score != null)
              YearRecapStat(
                value: '${score.pct.round()}%',
                label: year.c1x == null ? 'hits' : year.keyScoreName,
                change: RecapChange.forHitPct(score.delta?.toDouble()),
              ),
          ],
        ),
      ],
    );
  }
}
