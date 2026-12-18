import 'package:dgputt/providers/league/active_league/your_rounds_provider.dart';
import 'package:dgputt/providers/league/active_league/active_league_provider.dart';
import 'package:dgputt/models/format_config.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/horizontal_gap.dart';

class SummaryCardHitsPercent extends StatelessWidget {
  const SummaryCardHitsPercent({super.key});

  @override
  Widget build(BuildContext context) {
    final provider = context.read<YourRoundsProvider>();
    final activeLeagueProvider = context.read<ActiveLeagueProvider>();
    final int puttsPerRound = FormatConfigUtils.totalPuttsOf(
      activeLeagueProvider.activeLeague?.events?.isNotEmpty == true
          ? activeLeagueProvider.activeLeague?.events?.first.formatConfig
          : null,
    );
    final int denom = puttsPerRound > 0 ? puttsPerRound : 36;
    return SizedBox(
      height: 50,
      child: ListView.separated(
        separatorBuilder: (context, index) => const HorizontalGap.small(),
        shrinkWrap: true,
        reverse: true,
        scrollDirection: Axis.horizontal,
        itemCount: provider.sortedRoundsHits.length,
        itemBuilder: (context, index) {
          final Map? round = provider.sortedRoundsHits[index]['round'] as Map?;
          final int hits = (round?['hits'] as int?) ?? 0;
          final String hitsText = hits.toString();
          final double percent = denom > 0 ? (hits / denom) * 100.0 : 0.0;
          return Column(
            children: [
              AppText.bodySmall(hitsText, fontWeight: FontWeight.bold),
              AppText.label('${percent.toStringAsFixed(1)}%'),
            ],
          );
        },
      ),
    );
  }
}
