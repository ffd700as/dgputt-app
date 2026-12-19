import 'package:material_ui/material_ui.dart';
import 'package:dgputt/components/progress/jyly_round_scores_chart.dart';
import 'package:dgputt/components/progress/jyly_rated_rounds_table.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/vertical_gap.dart';

/// Card displaying jyly ratings: a graph, recent rounds, and a global table.
class JylyRatingCard extends StatelessWidget {
  final List<dynamic>? userRounds;
  final Color color;
  final int? liveRating;
  final int? previousLiveRating;

  const JylyRatingCard({
    super.key,
    required this.userRounds,
    required this.color,
    this.liveRating,
    this.previousLiveRating,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      child: ExpansionTile(
        title: Row(
          children: [
            AppText.body('Live Rating', fontWeight: FontWeight.bold),
            const Spacer(),
            if (liveRating != null) AppText.heading2('${liveRating!}'),
            if (liveRating != null && previousLiveRating != null)
              Container(
                margin: const EdgeInsets.only(left: 8),
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: (liveRating! - previousLiveRating!) >= 0
                      ? context.appColors.success
                      : context.appColors.error,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  '${(liveRating! - previousLiveRating!) >= 0 ? '+' : ''}${liveRating! - previousLiveRating!}',
                  style: const TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
          ],
        ),
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  child: JylyRoundScoresChart(
                    rounds: userRounds ?? [],
                    primaryColor: color,
                  ),
                ),
                const VerticalGap.small(),
                if (userRounds != null)
                  JylyRatedRoundsTable(
                    rounds: userRounds!,
                    liveRating: liveRating,
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
