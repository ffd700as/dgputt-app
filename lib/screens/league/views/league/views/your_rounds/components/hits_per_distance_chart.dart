import 'package:dgputt/components/progress/putts_hits_graph_table.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/models/hit_putt_data.dart';
import 'package:dgputt/providers/league/active_league/stats_comparison.dart';
import 'package:dgputt/providers/league/active_league/your_rounds_provider.dart';
import 'package:dgputt/providers/setting_provider.dart';
import 'package:dgputt/screens/league/views/league/views/your_rounds/components/chart_thresholds.dart';
import 'package:dgputt/services/league/league_stats_totals_service.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

class HitsPerDistanceChart extends StatelessWidget {
  final List<String> dst;
  final List<int>? hitsOverride;
  final List<int>? puttsOverride;
  final StatsComparison? comparison;
  final bool showTitle;
  const HitsPerDistanceChart({
    super.key,
    required this.dst,
    this.hitsOverride,
    this.puttsOverride,
    this.comparison,
    this.showTitle = true,
  });

  @override
  Widget build(BuildContext context) {
    final route = ModalRoute.of(context);
    if (route != null && !route.isCurrent) {
      // Avoid rebuilding charts while route is disposing.
      return const SizedBox.shrink();
    }

    final settings = context.watch<SettingsProvider>();
    // Only read YourRoundsProvider if overrides are not supplied to avoid ProviderNotFound in other scopes
    final YourRoundsProvider? provider =
        (hitsOverride == null || puttsOverride == null)
        ? context.read<YourRoundsProvider?>()
        : null;
    final hits = hitsOverride ?? provider?.totalHitsPerDst ?? const <int>[];
    final putts = puttsOverride ?? provider?.totalPuttsPerDst ?? const <int>[];
    final StatsComparison? comparison = this.comparison;
    final List<int> cmpHits = comparison?.putts.hitsPerDst ?? const <int>[];
    // Only where the player has putts too, and the other one enough of them
    // for the percentage to mean something.
    final List<int> cmpPutts = [
      for (final (int i, int p)
          in (comparison?.putts.puttsPerDst ?? const <int>[]).indexed)
        i < putts.length && putts[i] > 0 && p >= ChartThresholds.pointPutts
            ? p
            : 0,
    ];

    final List<String> labels = List<String>.from(dst);

    final int maxUsableLabels = labels.length;
    final int itemCount = [
      maxUsableLabels,
      hits.length,
      putts.length,
    ].reduce((a, b) => a < b ? a : b);
    if (itemCount <= 0) {
      return const SizedBox.shrink();
    }

    // Only render when at least two distinct distances
    final distinct = dst.toSet().toList();
    if (distinct.length < 2) {
      return const SizedBox.shrink();
    }

    // Determine min/max category based on non-zero putts (index-based)
    int minIdx = 0;
    int maxIdx = itemCount - 1;
    for (int i = 0; i < itemCount; i++) {
      final int srcIdx = i;
      final int basePutts = srcIdx < putts.length ? putts[srcIdx] : 0;
      final int comparePuttsCount = srcIdx < cmpPutts.length
          ? cmpPutts[srcIdx]
          : 0;
      if ((basePutts + comparePuttsCount) > 0) {
        minIdx = i;
        break;
      }
    }
    for (int i = itemCount - 1; i >= 0; i--) {
      final int srcIdx = i;
      final int basePutts = srcIdx < putts.length ? putts[srcIdx] : 0;
      final int comparePuttsCount = srcIdx < cmpPutts.length
          ? cmpPutts[srcIdx]
          : 0;
      if ((basePutts + comparePuttsCount) > 0) {
        maxIdx = i;
        break;
      }
    }

    // Slice data to the non-zero range to keep axis tight but include all recorded distances
    final int sliceCount = (maxIdx - minIdx + 1).clamp(0, maxUsableLabels);
    final List<HitPuttData> data = List.generate(sliceCount, (i) {
      final int labelIdx = minIdx + i;
      final int srcIdx = labelIdx;
      final int totalPutts = srcIdx < putts.length ? putts[srcIdx] : 0;
      final int totalHits = srcIdx < hits.length ? hits[srcIdx] : 0;
      final double? pct = totalPutts > 0
          ? (totalHits / totalPutts) * 100.0
          : null;
      final String dstLabel = (labelIdx >= 0 && labelIdx < labels.length)
          ? labels[labelIdx]
          : '$labelIdx';
      return HitPuttData(dst: dstLabel, hitPercentage: pct, putts: totalPutts);
    });

    final List<HitPuttData> compareData = List.generate(sliceCount, (i) {
      final int labelIdx = minIdx + i;
      final int srcIdx = labelIdx;
      final int totalPutts = srcIdx < cmpPutts.length ? cmpPutts[srcIdx] : 0;
      final int totalHits = srcIdx < cmpHits.length ? cmpHits[srcIdx] : 0;
      final double? pct = totalPutts > 0
          ? (totalHits / totalPutts) * 100.0
          : null;
      final String dstLabel = (labelIdx >= 0 && labelIdx < labels.length)
          ? labels[labelIdx]
          : '$labelIdx';
      return HitPuttData(dst: dstLabel, hitPercentage: pct, putts: totalPutts);
    });
    final bool hasCompareData = compareData.any((d) => d.putts > 0);

    final PuttTotals you = PuttTotals()
      ..add(0, 0, [
        for (int i = 0; i < itemCount; i++)
          (index: i, hits: hits[i], putts: putts[i]),
      ]);
    final String? sentence = comparison == null
        ? null
        : comparisonSentence(you, comparison, labels);

    return Container(
      width: double.infinity,
      padding: context.appDimensions.paddingCard,
      decoration: BoxDecoration(
        color: context.appColors.surface,
        borderRadius: BorderRadius.circular(context.appDimensions.radiusCard),
        boxShadow: const [
          BoxShadow(
            blurRadius: 12,
            spreadRadius: 0,
            offset: Offset(0, 4),
            color: Color(0x1A000000), // subtle shadow
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (showTitle) ...[
            AppText.heading2('Hits per distance'),
            const VerticalGap.small(),
          ],
          PuttsHitsComparisonGraph(
            data: data,
            compareData: hasCompareData ? compareData : const [],
            primaryColor: context.appColors.primary,
            lineSeriesName: 'hit%',
            compareLineSeriesName: hasCompareData ? comparison?.label : null,
            compareColumnName: comparison?.shortLabel,
            minCategoryIndex: null,
            maxCategoryIndex: null,
            firstDistance: minIdx,
            tableForFewDistances: true,
          ),
          const VerticalGap.small(),
          if (sentence != null) AppText.bodySmall(sentence),
          if (showTitle)
            AppText.bodySmall(
              settings.units == 'Meter' ? 'Meters' : 'Feet',
              color: context.appColors.textMuted,
            ),
        ],
      ),
    );
  }
}
