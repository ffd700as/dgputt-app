import 'dart:io';

import 'package:dgputt/providers/league/active_league/your_rounds_provider.dart';
import 'package:dgputt/screens/league/views/league/views/your_rounds/components/all_rounds/all_rounds_card.dart';
import 'package:dgputt/models/league_event_enums.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

class AllRoundsContent extends StatelessWidget {
  final List<String> dst;
  const AllRoundsContent({super.key, required this.dst});

  @override
  Widget build(BuildContext context) {
    final route = ModalRoute.of(context);
    if (route != null && !route.isCurrent) {
      return const SizedBox.shrink();
    }
    final provider = context.read<YourRoundsProvider>();

    final String loc = Platform.localeName;
    return ListView.builder(
      padding: const EdgeInsets.all(0),
      physics: const NeverScrollableScrollPhysics(),
      shrinkWrap: true,
      itemCount: provider.filter == 'Score'
          ? provider.sortedRoundsHits.length
          : provider.sortedRoundsDate.length,
      itemBuilder: (context, index) {
        final round = provider.filter == 'Score'
            ? provider.sortedRoundsHits[index]
            : provider.sortedRoundsDate[index];

        // Null-safe access to nested round map
        final Map? r = round['round'] as Map?;
        final List<dynamic> hitsPerDst =
            (r?['hitsPerDst'] as List?) ?? const [];

        // Stations rounds: derive hits/putts from per-sequence arrays
        final List<int> hitsPerSeq =
            ((r?['hitsPerSequence'] as List?) ?? const [])
                .map((e) => (e as num?)?.toInt() ?? 0)
                .toList();
        final List<int> puttsPerSeq =
            ((r?['puttsPerSequence'] as List?) ?? const [])
                .map((e) => (e as num?)?.toInt() ?? 0)
                .toList();
        final List<String>? stationNames = (r?['stations'] as List?)
            ?.map(
              (s) => (s is Map && s['name'] is String)
                  ? s['name'] as String
                  : null,
            )
            .whereType<String>()
            .toList();

        final bool isStations =
            (round['format'] as EventFormat?) == EventFormat.stations;

        int hits;
        int pctHits;
        int putts;
        if (isStations) {
          hits = (r?['hits'] as int?) ?? hitsPerSeq.fold(0, (a, b) => a + b);
          pctHits = hitsPerSeq.fold(0, (a, b) => a + b);
          putts = puttsPerSeq.fold(0, (a, b) => a + b);
        } else {
          hits =
              (r?['hits'] as int?) ??
              (r?['score'] as int?) ??
              hitsPerSeq.fold(0, (a, b) => a + b);
          pctHits = hits;
          putts = (r?['putts'] as int?) ?? puttsPerSeq.fold(0, (a, b) => a + b);
        }

        final double avgHitsPercentage = putts > 0
            ? (pctHits / putts) * 100.0
            : 0.0;

        return AllRoundsCard(
          round: round,
          loc: loc,
          hits: hits,
          avgHitsPercentage: avgHitsPercentage,
          hitsPerDst: hitsPerDst,
          dst: dst,
          isStations: isStations,
          hitsPerSeq: hitsPerSeq,
          puttsPerSeq: puttsPerSeq,
          stationNames: stationNames,
        );
      },
    );
  }
}
