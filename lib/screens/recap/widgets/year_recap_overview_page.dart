import 'package:dgputt/components/games/share/recap_parts.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/models/recap.dart';
import 'package:dgputt/screens/recap/widgets/year_recap_gauge.dart';
import 'package:dgputt/screens/recap/widgets/year_recap_ring.dart';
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
    final daysInYear = DateTime.utc(recap.start.year + 1)
        .difference(DateTime.utc(recap.start.year))
        .inDays;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        YearRecapRing(
          year: year,
          start: recap.start,
          child: Column(
            children: [
              RecapTitlePill(recap: recap, scale: scale * 0.75),
              const VerticalGap.medium(),
              RecapHeadline(recap: recap, scale: scale),
            ],
          ),
        ),
        const VerticalGap.large(),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: YearRecapGauge(
                value: '${recap.activity}',
                label: recap.activity == 1 ? 'day putted' : 'days putted',
                share: recap.activity / daysInYear,
                color: context.appColors.textPrimary,
                change: recap.activityDelta == null
                    ? null
                    : RecapChange('${recap.activityDelta}'),
              ),
            ),
            if (score != null)
              Expanded(
                child: YearRecapGauge(
                  value: '${score.pct.round()}%',
                  label: year.c1x == null ? 'hits' : year.keyScoreName,
                  share: score.pct / 100,
                  color: context.gameColors.twenty,
                  change: RecapChange.forHitPct(score.delta?.toDouble()),
                ),
              ),
          ],
        ),
      ],
    );
  }
}
