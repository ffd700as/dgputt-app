import 'package:dgputt/providers/league/active_league/your_rounds_provider.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:dgputt/design_system/app_text.dart';

class SummaryCardTrailing extends StatelessWidget {
  const SummaryCardTrailing({super.key});

  @override
  Widget build(BuildContext context) {
    final provider = context.read<YourRoundsProvider>();
    return SizedBox(
      width: 100,
      child: Row(
        children: [
          SizedBox(
            width: 50,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                AppText.body(
                  provider.avgHits.toStringAsFixed(1),
                  fontWeight: FontWeight.bold,
                ),
                AppText.label('AVG'),
              ],
            ),
          ),
          Container(
            alignment: Alignment.centerRight,
            width: 40,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                AppText.bodySmall(
                  '${provider.avgPercent.toStringAsFixed(0)}%',
                  fontWeight: FontWeight.bold,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
