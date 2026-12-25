import 'package:dgputt/components/games/share/recap_parts.dart';
import 'package:dgputt/components/progress/recap_table.dart';
import 'package:dgputt/models/recap.dart';
import 'package:dgputt/screens/recap/widgets/year_recap_parts.dart';
import 'package:dgputt/utils/recap_format.dart';
import 'package:material_ui/material_ui.dart';

/// The hit rate per distance, and the one that rose the most.
class YearRecapDistancesPage extends StatelessWidget {
  const YearRecapDistancesPage({super.key, required this.recap});

  final Recap recap;

  @override
  Widget build(BuildContext context) {
    final improved = recap.mostImproved;
    return YearRecapPage(
      title: 'Your distances',
      children: [
        YearRecapPanel(child: RecapTable(recap: recap)),
        if (improved != null)
          YearRecapStat(
            value: improved.distance,
            label: 'most improved',
            change: RecapChange.forHitPct(improved.hitPctGain),
          ),
      ],
    );
  }
}
