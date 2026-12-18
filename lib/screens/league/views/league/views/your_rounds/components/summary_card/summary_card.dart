import 'package:dgputt/screens/league/views/league/views/your_rounds/components/summary_card/summary_card_hits_percent.dart';
import 'package:dgputt/screens/league/views/league/views/your_rounds/components/summary_card/summary_card_summary_trailing.dart';
import 'package:dgputt/screens/league/views/league/views/your_rounds/components/summary_card/summary_card_table.dart';
import 'package:dgputt/screens/league/views/league/views/your_rounds/components/summary_card/summary_card_worst_best.dart';
import 'package:material_ui/material_ui.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';

class SummaryCard extends StatelessWidget {
  final List<String> dst;
  const SummaryCard({super.key, required this.dst});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(2.0),
      child: Card(
        elevation: 0.5,
        margin: const EdgeInsets.all(0),
        child: ExpansionTile(
          initiallyExpanded: true,
          collapsedShape: Border.all(
            color: context.appColors.surface.withValues(alpha: 0),
          ),
          shape: Border.all(
            color: context.appColors.surface.withValues(alpha: 0),
          ),
          title: AppText.body('Summary', fontWeight: FontWeight.bold),
          trailing: const SummaryCardTrailing(),
          children: [
            const SummaryCardWorstBest(),
            const VerticalGap.small(),
            const SummaryCardHitsPercent(),
            SummaryCardTable(dst: dst),
          ],
        ),
      ),
    );
  }
}
