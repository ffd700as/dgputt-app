import 'package:dgputt/models/round/round.dart';
import 'package:dgputt/providers/round/round_provider.dart';
import 'package:dgputt/providers/setting_provider.dart';
import 'package:dgputt/providers/round/round_type_provider.dart';
import 'package:dgputt/models/settings/round_type_def.dart';
import 'package:dgputt/components/progress/period_selector.dart';
import 'package:dgputt/components/hits_misses_card.dart';
import 'package:dgputt/components/games/statscard.dart';
import 'package:dgputt/providers/aim_point_provider.dart';
import 'package:material_ui/material_ui.dart';
import 'package:dgputt/utils/putt_points.dart';

import 'package:provider/provider.dart';
import 'package:syncfusion_flutter_charts/charts.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/horizontal_gap.dart';

Color _stormputtAccent(BuildContext context) => context.gameColors.stormputt;

class _PeriodSelectorHeaderDelegate extends SliverPersistentHeaderDelegate {
  final Widget child;
  const _PeriodSelectorHeaderDelegate({required this.child});

  @override
  double get minExtent => 65.0;

  @override
  double get maxExtent => 65.0;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    return child;
  }

  @override
  bool shouldRebuild(covariant SliverPersistentHeaderDelegate oldDelegate) {
    return true;
  }
}

class RoundStatsView extends StatefulWidget {
  const RoundStatsView({super.key});

  @override
  State<RoundStatsView> createState() => _RoundStatsViewState();
}

class _RoundStatsViewState extends State<RoundStatsView> {
  String _period = 'all';
  Set<String> _selectedTypes = {};
  bool _typesInitialized = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final rp = context.read<RoundProvider>();
      if (rp.allRounds.isEmpty && !rp.isLoading) {
        final user = FirebaseAuth.instance.currentUser;
        if (user != null) {
          rp.fetchUserRounds(user.uid);
        }
      }
    });
  }

  final List<Map<String, String>> _periods = const [
    {'label': 'All time', 'value': 'all'},
    {'label': 'Last 12 months', 'value': 'last12Months'},
    {'label': 'Last 3 months', 'value': 'last3Months'},
    {'label': 'Last month', 'value': 'lastMonth'},
  ];

  List<Round> _filterRounds(List<Round> rounds) {
    final now = DateTime.now();
    switch (_period) {
      case 'last12Months':
        final from = now.subtract(const Duration(days: 365));
        return rounds.where((r) => r.startTime.isAfter(from)).toList();
      case 'last3Months':
        final from = now.subtract(const Duration(days: 90));
        return rounds
            .where(
              (r) => r.startTime.isAfter(from) && !r.startTime.isAfter(now),
            )
            .toList();
      case 'lastMonth':
        final from = now.subtract(const Duration(days: 30));
        return rounds
            .where(
              (r) => r.startTime.isAfter(from) && !r.startTime.isAfter(now),
            )
            .toList();
      case 'all':
      default:
        break;
    }
    return rounds;
  }

  List<Round> _applyTypeFilter(List<Round> rounds) {
    if (_selectedTypes.isEmpty) return [];
    return rounds.where((r) {
      final id = r.type == RoundType.custom ? r.customTypeId : r.type?.name;
      return id != null && _selectedTypes.contains(id);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final roundProvider = Provider.of<RoundProvider>(context);
    final settings = Provider.of<SettingsProvider>(context);
    final typeProvider = Provider.of<RoundTypeProvider>(context);
    final dst = settings.roundDst;

    if (!_typesInitialized && typeProvider.visibleTypes.isNotEmpty) {
      _selectedTypes = typeProvider.visibleTypes.map((t) => t.id).toSet();
      _typesInitialized = true;
    }

    var rounds = _filterRounds(roundProvider.finishedRounds);
    rounds = _applyTypeFilter(rounds);
    return CustomScrollView(
      slivers: [
        SliverPersistentHeader(
          pinned: true,
          delegate: _PeriodSelectorHeaderDelegate(
            child: Container(
              color: context.appColors.background,
              child: Center(
                child: PeriodSelector(
                  selectedPeriod: _period,
                  periods: _periods,
                  onChanged: (val) => setState(() => _period = val),
                ),
              ),
            ),
          ),
        ),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8.0),
            child: _buildTypeDropdown(typeProvider.visibleTypes),
          ),
        ),
        const SliverToBoxAdapter(child: VerticalGap.small()),
        if (rounds.isEmpty)
          const SliverFillRemaining(
            hasScrollBody: false,
            child: Center(child: Text('No stats to display')),
          )
        else ...[
          SliverToBoxAdapter(child: _statsSection(rounds, dst)),
          const SliverToBoxAdapter(child: VerticalGap.small()),
          ..._detailStatsSections(
            rounds,
            dst,
          ).map((widget) => SliverToBoxAdapter(child: widget)),
        ],
      ],
    );
  }

  Widget _buildTypeDropdown(List<RoundTypeDef> types) {
    final allSelected = _selectedTypes.length == types.length;
    final label = allSelected
        ? 'All Round Types'
        : _selectedTypes.isEmpty
        ? 'None'
        : '${_selectedTypes.length} selected';
    return Align(
      alignment: Alignment.centerRight,
      child: PopupMenuButton<int>(
        elevation: 1,
        tooltip: 'Filter Round Types',
        itemBuilder: (context) => [
          PopupMenuItem<int>(
            enabled: false,
            child: StatefulBuilder(
              builder: (context, setStateSB) => Wrap(
                spacing: 4,
                runSpacing: 4,
                children: types.map((t) {
                  final selected = _selectedTypes.contains(t.id);
                  return FilterChip(
                    label: Text(t.title),
                    selected: selected,
                    selectedColor: context.appColors.secondary,
                    backgroundColor: context.appColors.textPrimary.withValues(
                      alpha: 0.1,
                    ),
                    labelStyle: selected
                        ? context.appText.bodySmall.copyWith(
                            fontWeight: FontWeight.bold,
                            color: context.appColors.onSecondary,
                          )
                        : context.appText.bodySmall,
                    onSelected: (val) {
                      setState(() {
                        if (val) {
                          _selectedTypes.add(t.id);
                        } else {
                          _selectedTypes.remove(t.id);
                        }
                      });
                      setStateSB(() {});
                    },
                  );
                }).toList(),
              ),
            ),
          ),
        ],
        child: ClipRRect(
          borderRadius: BorderRadius.circular(8.0),
          child: Container(
            padding: const EdgeInsets.symmetric(
              horizontal: 12.0,
              vertical: 8.0,
            ),
            decoration: const BoxDecoration(),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.end,
              mainAxisSize: MainAxisSize.min,
              children: [
                AppText.bodySmall(label, fontWeight: FontWeight.bold),
                Icon(Icons.filter_list, color: context.appColors.onBackground),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _statsSection(List<Round> rounds, List<String> dst) {
    if (rounds.isEmpty) return const SizedBox.shrink();

    int totalPutts = 0;
    int totalHits = 0;
    int c1x = 0;
    int c1xHits = 0;
    int c2 = 0;
    int c2Hits = 0;
    int totalScore = 0;

    final List<RoundPutt> allPutts = [];

    for (final r in rounds) {
      totalPutts += r.totalPutts;
      totalHits += r.totalHits;
      final putts = r.putts?.values.expand((l) => l) ?? <RoundPutt>[];
      for (final p in putts) {
        allPutts.add(p);
        if (p.dstIndex >= 2 && p.dstIndex <= 4) {
          c1x++;
          if (p.hit) c1xHits++;
        }
        if (p.dstIndex == 5 || p.dstIndex == 6) {
          c2++;
          if (p.hit) c2Hits++;
        }
        if (p.hit && p.dstIndex > 1) {
          totalScore += p.dstIndex - 1;
        }
      }
    }

    // ignore: unused_local_variable
    final hitPct = totalPutts == 0 ? 0.0 : totalHits / totalPutts * 100;
    final c1xPct = c1x == 0 ? 0.0 : c1xHits / c1x * 100;
    final c2Pct = c2 == 0 ? 0.0 : c2Hits / c2 * 100;
    final avgScore = rounds.isEmpty ? 0.0 : totalScore / rounds.length;

    return Column(
      children: [
        Wrap(
          spacing: 2,
          runSpacing: 2,
          alignment: WrapAlignment.center,
          children: [
            GestureDetector(
              onTap: () => _showC1xDialog(allPutts, dst),
              child: StatsCard(
                label: 'C1x',
                value: '${c1xPct.toStringAsFixed(0)}%',
                color: context.appColors.secondary,
                width: context.appView.logicalWidth * 0.25,
              ),
            ),
            GestureDetector(
              onTap: () => _showC2Dialog(allPutts, dst),
              child: StatsCard(
                label: 'C2',
                value: '${c2Pct.toStringAsFixed(0)}%',
                color: context.appColors.secondary,
                width: context.appView.logicalWidth * 0.25,
              ),
            ),
            GestureDetector(
              onTap: () => _showScoreDialog(allPutts, dst),
              child: StatsCard(
                label: 'PUTT SCORE',
                value: avgScore.toStringAsFixed(1),
                color: context.appColors.secondary,
                width: context.appView.logicalWidth * 0.25,
              ),
            ),
          ],
        ),
        const VerticalGap.small(),
        HitsMissesCard(
          putts: allPutts,
          aimPoint: context.watch<AimPointProvider>().aimPoint,
        ),
      ],
    );
  }

  Iterable<Widget> _detailStatsSections(List<Round> rounds, List<String> dst) {
    final putts = rounds
        .expand((r) => r.putts?.values.expand((l) => l) ?? <RoundPutt>[])
        .toList();
    final grouped = _computeGroupedDetailStats(putts, dst);
    return grouped.entries.map((entry) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AppText.body(entry.key, fontWeight: FontWeight.bold),
          Wrap(
            spacing: 4,
            runSpacing: 4,
            children: [
              for (var i = 0; i < entry.value.length; i++)
                GestureDetector(
                  onTap: () => showDialog(
                    context: context,
                    builder: (_) => AlertDialog(
                      contentPadding: EdgeInsets.zero,
                      content: _buildDetailStatCard(entry.value[i], dst),
                    ),
                  ),
                  child: StatsCard(
                    label: entry.value[i].label,
                    value: '${entry.value[i].pct.toStringAsFixed(0)}%',
                    color: context.appColors.secondary,
                    icon: entry.value[i].icon,
                    width: context.appView.logicalWidth * 0.28,
                    iconInLabel: true,
                  ),
                ),
            ],
          ),
          const VerticalGap.small(),
        ],
      );
    });
  }

  Map<String, List<_DetailStat>> _computeGroupedDetailStats(
    List<RoundPutt> putts,
    List<String> dst,
  ) {
    final Map<String, Map<String, _DetailStat>> grouped = {};

    void addStat(
      String cat,
      String key,
      String label,
      IconData icon,
      int dstIdx,
      bool hit,
    ) {
      final statsForCat = grouped.putIfAbsent(cat, () => {});
      final stat = statsForCat.putIfAbsent(
        key,
        () => _DetailStat(label: label, icon: icon, dstLength: dst.length),
      );
      stat.add(dstIdx, hit);
    }

    for (final p in putts) {
      if (p.stance != null) {
        addStat(
          'Stance',
          p.stance!.name,
          p.stance!.label,
          p.stance!.icon,
          p.dstIndex,
          p.hit,
        );
      }
      if (p.style != null) {
        addStat(
          'Style',
          p.style!.name,
          p.style!.label,
          p.style!.icon,
          p.dstIndex,
          p.hit,
        );
      }
      if (p.wind != null) {
        addStat(
          'Wind',
          p.wind!.name,
          p.wind!.label,
          p.wind!.icon,
          p.dstIndex,
          p.hit,
        );
      }
      if (p.elevation != null) {
        addStat(
          'Elevation',
          p.elevation!.name,
          p.elevation!.label,
          p.elevation!.icon,
          p.dstIndex,
          p.hit,
        );
      }
      if (p.tension != null) {
        addStat(
          'Tension',
          p.tension!.name,
          p.tension!.label,
          p.tension!.icon,
          p.dstIndex,
          p.hit,
        );
      }
      if (p.obstacle != null) {
        addStat(
          'Obstacle',
          p.obstacle!.name,
          p.obstacle!.label,
          p.obstacle!.icon,
          p.dstIndex,
          p.hit,
        );
      }
      if (p.footing != null) {
        addStat(
          'Footing',
          p.footing!.name,
          p.footing!.label,
          p.footing!.icon,
          p.dstIndex,
          p.hit,
        );
      }
    }

    return grouped.map((key, value) => MapEntry(key, value.values.toList()));
  }

  void _showC1xDialog(List<RoundPutt> putts, List<String> dst) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        contentPadding: EdgeInsets.zero,
        content: _c1xCard(putts, dst),
      ),
    );
  }

  void _showC2Dialog(List<RoundPutt> putts, List<String> dst) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        contentPadding: EdgeInsets.zero,
        content: _c2Card(putts, dst),
      ),
    );
  }

  void _showScoreDialog(List<RoundPutt> putts, List<String> dst) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        contentPadding: EdgeInsets.zero,
        content: _puttScoreCard(putts, dst),
      ),
    );
  }

  void _showScoreInfo(BuildContext context) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: AppText.body('Putt Score', context: context),
        content: AppText.body(
          'Points are awarded for made putts beyond 3m:\n'
          '3-5m = 1pt, 5-7m = 2pt, 7-10m = 3pt, 10-15m = 4pt, 15-20m = 5pt.\n'
          'Missed putts subtract points: 1-3m = -4pt, 3-5m = -3pt, 5-7m = -2pt, 7-10m = -1pt.',
          context: context,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(
              'Close',
              style: TextStyle(color: context.appColors.secondary),
            ),
          ),
        ],
      ),
    );
  }

  Widget _c1xCard(List<RoundPutt> putts, List<String> dst) {
    final Map<int, int> hitsPerDst = {2: 0, 3: 0, 4: 0};
    final Map<int, int> totalPerDst = {2: 0, 3: 0, 4: 0};
    for (final p in putts) {
      if (p.dstIndex >= 2 && p.dstIndex <= 4) {
        totalPerDst[p.dstIndex] = totalPerDst[p.dstIndex]! + 1;
        if (p.hit) hitsPerDst[p.dstIndex] = hitsPerDst[p.dstIndex]! + 1;
      }
    }
    final totalHits = hitsPerDst.values.fold<int>(0, (a, b) => a + b);
    final total = totalPerDst.values.fold<int>(0, (a, b) => a + b);
    final pct = total == 0 ? 0.0 : totalHits / total * 100;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 16.0),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const VerticalGap.small(),
          AppText.body('C1x', fontWeight: FontWeight.bold),
          AppText.bodySmall('$totalHits/$total'),
          SizedBox(
            width: 250,
            height: 250,
            child: SfCircularChart(
              legend: const Legend(
                isVisible: true,
                overflowMode: LegendItemOverflowMode.wrap,
              ),
              annotations: <CircularChartAnnotation>[
                CircularChartAnnotation(
                  widget: AppText.body(
                    '${pct.toStringAsFixed(0)}%',
                    fontWeight: FontWeight.bold,
                  ),
                  radius: '0%',
                  angle: 90,
                ),
              ],
              series: <CircularSeries>[
                DoughnutSeries<_ChartData, String>(
                  animationDuration: 100,
                  innerRadius: '60%',
                  dataSource: [
                    if (totalHits > 0) _ChartData('Hits', totalHits.toDouble()),
                    if ((total - totalHits) > 0)
                      _ChartData('Misses', (total - totalHits).toDouble()),
                  ],
                  xValueMapper: (data, _) => data.category,
                  yValueMapper: (data, _) => data.value,
                  pointColorMapper: (data, index) => totalHits == 0
                      ? _stormputtAccent(context).withValues(alpha: 0.4)
                      : data.category == 'Hits'
                      ? context.appColors.success.withValues(alpha: 0.69)
                      : _stormputtAccent(context).withValues(alpha: 0.4),
                  dataLabelSettings: DataLabelSettings(
                    isVisible: true,
                    textStyle: context.appText.body.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const VerticalGap.small(),
          Table(
            defaultColumnWidth: const IntrinsicColumnWidth(),
            defaultVerticalAlignment: TableCellVerticalAlignment.middle,
            border: TableBorder.all(
              color: _stormputtAccent(context).withValues(alpha: 0.4),
            ),
            children: [
              TableRow(
                children: [
                  Padding(
                    padding: const EdgeInsets.all(4),
                    child: Center(
                      child: AppText.bodySmall(
                        'Dst',
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  for (var i = 2; i <= 4; i++)
                    Padding(
                      padding: const EdgeInsets.all(4),
                      child: Center(
                        child: AppText.bodySmall(
                          dst[i],
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                ],
              ),
              TableRow(
                children: [
                  Padding(
                    padding: const EdgeInsets.all(4),
                    child: Center(
                      child: AppText.bodySmall(
                        'Hits/Putts',
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  for (var i = 2; i <= 4; i++)
                    Padding(
                      padding: const EdgeInsets.all(4),
                      child: Center(
                        child: AppText.bodySmall(
                          '${hitsPerDst[i]}/${totalPerDst[i]}',
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _c2Card(List<RoundPutt> putts, List<String> dst) {
    final Map<int, int> hitsPerDst = {5: 0, 6: 0};
    final Map<int, int> totalPerDst = {5: 0, 6: 0};
    for (final p in putts) {
      if (p.dstIndex == 5 || p.dstIndex == 6) {
        totalPerDst[p.dstIndex] = totalPerDst[p.dstIndex]! + 1;
        if (p.hit) hitsPerDst[p.dstIndex] = hitsPerDst[p.dstIndex]! + 1;
      }
    }
    final totalHits = hitsPerDst.values.fold<int>(0, (a, b) => a + b);
    final total = totalPerDst.values.fold<int>(0, (a, b) => a + b);
    final pct = total == 0 ? 0.0 : totalHits / total * 100;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 16.0),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const VerticalGap.small(),
          AppText.body('C2', fontWeight: FontWeight.bold),
          AppText.bodySmall('$totalHits/$total'),
          SizedBox(
            width: 250,
            height: 250,
            child: SfCircularChart(
              legend: const Legend(
                isVisible: true,
                overflowMode: LegendItemOverflowMode.wrap,
              ),
              annotations: <CircularChartAnnotation>[
                CircularChartAnnotation(
                  widget: AppText.body(
                    '${pct.toStringAsFixed(0)}%',
                    fontWeight: FontWeight.bold,
                  ),
                  radius: '0%',
                  angle: 90,
                ),
              ],
              series: <CircularSeries>[
                DoughnutSeries<_ChartData, String>(
                  animationDuration: 100,
                  innerRadius: '50%',
                  dataSource: [
                    if (totalHits > 0) _ChartData('Hits', totalHits.toDouble()),
                    if ((total - totalHits) > 0)
                      _ChartData('Misses', (total - totalHits).toDouble()),
                  ],
                  xValueMapper: (data, _) => data.category,
                  yValueMapper: (data, _) => data.value,
                  pointColorMapper: (data, index) => totalHits == 0
                      ? _stormputtAccent(context).withValues(alpha: 0.4)
                      : index == 0
                      ? context.appColors.success.withValues(alpha: 0.69)
                      : _stormputtAccent(context).withValues(alpha: 0.4),
                  dataLabelSettings: DataLabelSettings(
                    isVisible: true,
                    textStyle: context.appText.body.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const VerticalGap.small(),
          Table(
            defaultColumnWidth: const IntrinsicColumnWidth(),
            defaultVerticalAlignment: TableCellVerticalAlignment.middle,
            border: TableBorder.all(
              color: _stormputtAccent(context).withValues(alpha: 0.4),
            ),
            children: [
              TableRow(
                children: [
                  Padding(
                    padding: const EdgeInsets.all(4),
                    child: Center(
                      child: AppText.bodySmall(
                        'Dst',
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.all(4),
                    child: Center(
                      child: AppText.bodySmall(
                        dst[5],
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.all(4),
                    child: Center(
                      child: AppText.bodySmall(
                        dst[6],
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
              TableRow(
                children: [
                  Padding(
                    padding: const EdgeInsets.all(4),
                    child: Center(
                      child: AppText.bodySmall(
                        'Hits/Putts',
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.all(4),
                    child: Center(
                      child: AppText.bodySmall(
                        '${hitsPerDst[5]}/${totalPerDst[5]}',
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.all(4),
                    child: Center(
                      child: AppText.bodySmall(
                        '${hitsPerDst[6]}/${totalPerDst[6]}',
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _puttScoreCard(List<RoundPutt> putts, List<String> dst) {
    final Map<int, int> plusPts = {};
    final Map<int, int> minusPts = {};
    final Map<int, int> madePerDst = {};
    final Map<int, int> totalPerDst = {};
    for (final p in putts) {
      if (p.dstIndex > 1) {
        totalPerDst[p.dstIndex] = (totalPerDst[p.dstIndex] ?? 0) + 1;
        if (p.hit) {
          madePerDst[p.dstIndex] = (madePerDst[p.dstIndex] ?? 0) + 1;
          plusPts[p.dstIndex] =
              (plusPts[p.dstIndex] ?? 0) + hitPoints(p.dstIndex);
        } else if (p.dstIndex <= 4) {
          minusPts[p.dstIndex] =
              (minusPts[p.dstIndex] ?? 0) + missPenalty(p.dstIndex);
        }
      }
    }
    final Map<int, int> pts = {};
    for (final i in {...plusPts.keys, ...minusPts.keys}) {
      pts[i] = (plusPts[i] ?? 0) + (minusPts[i] ?? 0);
    }
    final plusTotal = plusPts.values.fold<int>(0, (a, b) => a + b);
    final minusTotal = minusPts.values.fold<int>(0, (a, b) => a + b);
    final totalMade = madePerDst.values.fold<int>(0, (a, b) => a + b);
    final totalPutts = totalPerDst.values.fold<int>(0, (a, b) => a + b);

    // Calculate C1 and C2 subtotals
    int c1PlusTotal = 0, c1MinusTotal = 0, c1MadeTotal = 0, c1PuttsTotal = 0;
    int c2PlusTotal = 0, c2MinusTotal = 0, c2MadeTotal = 0, c2PuttsTotal = 0;
    for (var i = 2; i <= 4 && i < dst.length; i++) {
      c1PlusTotal += plusPts[i] ?? 0;
      c1MinusTotal += minusPts[i] ?? 0;
      c1MadeTotal += madePerDst[i] ?? 0;
      c1PuttsTotal += totalPerDst[i] ?? 0;
    }
    for (var i = 5; i <= 6 && i < dst.length; i++) {
      c2PlusTotal += plusPts[i] ?? 0;
      c2MinusTotal += minusPts[i] ?? 0;
      c2MadeTotal += madePerDst[i] ?? 0;
      c2PuttsTotal += totalPerDst[i] ?? 0;
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 8.0),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              AppText.body('Putt Score', fontWeight: FontWeight.bold),
              const Spacer(),
              IconButton(
                icon: const Icon(Icons.info_outline, size: 16),
                onPressed: () => _showScoreInfo(context),
              ),
            ],
          ),
          const VerticalGap.small(),
          // C1 Table (dstIndex 2-4)
          AppText.bodySmall('C1', fontWeight: FontWeight.bold),
          Table(
            defaultColumnWidth: const IntrinsicColumnWidth(),
            defaultVerticalAlignment: TableCellVerticalAlignment.middle,
            border: TableBorder.all(
              color: _stormputtAccent(context).withValues(alpha: 0.4),
            ),
            children: [
              TableRow(
                children: [
                  const HorizontalGap.xLarge(),
                  for (var i = 2; i <= 4 && i < dst.length; i++)
                    Padding(
                      padding: const EdgeInsets.all(4),
                      child: Center(
                        child: AppText.bodySmall(
                          dst[i],
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  Padding(
                    padding: const EdgeInsets.all(4),
                    child: Center(
                      child: AppText.bodySmall(
                        'Total',
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
              TableRow(
                children: [
                  Padding(
                    padding: const EdgeInsets.all(4),
                    child: AppText.bodySmall(
                      'Pts',
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  for (var i = 2; i <= 4 && i < dst.length; i++)
                    Padding(
                      padding: const EdgeInsets.all(4),
                      child: Center(
                        child: _pointsCell(plusPts[i] ?? 0, minusPts[i] ?? 0),
                      ),
                    ),
                  Padding(
                    padding: const EdgeInsets.all(4),
                    child: Center(
                      child: _pointsCell(c1PlusTotal, c1MinusTotal),
                    ),
                  ),
                ],
              ),
              TableRow(
                children: [
                  Padding(
                    padding: const EdgeInsets.all(4),
                    child: AppText.bodySmall(
                      'Putts',
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  for (var i = 2; i <= 4 && i < dst.length; i++)
                    Padding(
                      padding: const EdgeInsets.all(4),
                      child: Center(
                        child: AppText.bodySmall(
                          '${madePerDst[i] ?? 0}/${totalPerDst[i] ?? 0}',
                        ),
                      ),
                    ),
                  Padding(
                    padding: const EdgeInsets.all(4),
                    child: Center(
                      child: AppText.bodySmall('$c1MadeTotal/$c1PuttsTotal'),
                    ),
                  ),
                ],
              ),
            ],
          ),
          const VerticalGap.small(),
          // C2 Table (dstIndex 5-6)
          AppText.bodySmall('C2', fontWeight: FontWeight.bold),
          Table(
            defaultColumnWidth: const IntrinsicColumnWidth(),
            defaultVerticalAlignment: TableCellVerticalAlignment.middle,
            border: TableBorder.all(
              color: _stormputtAccent(context).withValues(alpha: 0.4),
            ),
            children: [
              TableRow(
                children: [
                  const HorizontalGap.xLarge(),
                  for (var i = 5; i <= 6 && i < dst.length; i++)
                    Padding(
                      padding: const EdgeInsets.all(4),
                      child: Center(
                        child: AppText.bodySmall(
                          dst[i],
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  Padding(
                    padding: const EdgeInsets.all(4),
                    child: Center(
                      child: AppText.bodySmall(
                        'Total',
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
              TableRow(
                children: [
                  Padding(
                    padding: const EdgeInsets.all(4),
                    child: AppText.bodySmall(
                      'Pts',
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  for (var i = 5; i <= 6 && i < dst.length; i++)
                    Padding(
                      padding: const EdgeInsets.all(4),
                      child: Center(
                        child: _pointsCell(plusPts[i] ?? 0, minusPts[i] ?? 0),
                      ),
                    ),
                  Padding(
                    padding: const EdgeInsets.all(4),
                    child: Center(
                      child: _pointsCell(c2PlusTotal, c2MinusTotal),
                    ),
                  ),
                ],
              ),
              TableRow(
                children: [
                  Padding(
                    padding: const EdgeInsets.all(4),
                    child: AppText.bodySmall(
                      'Putts',
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  for (var i = 5; i <= 6 && i < dst.length; i++)
                    Padding(
                      padding: const EdgeInsets.all(4),
                      child: Center(
                        child: AppText.bodySmall(
                          '${madePerDst[i] ?? 0}/${totalPerDst[i] ?? 0}',
                        ),
                      ),
                    ),
                  Padding(
                    padding: const EdgeInsets.all(4),
                    child: Center(
                      child: AppText.bodySmall('$c2MadeTotal/$c2PuttsTotal'),
                    ),
                  ),
                ],
              ),
            ],
          ),
          const VerticalGap.small(),
          // Totals row
          AppText.bodySmall('Totals', fontWeight: FontWeight.bold),
          Table(
            defaultColumnWidth: const IntrinsicColumnWidth(),
            defaultVerticalAlignment: TableCellVerticalAlignment.middle,
            border: TableBorder.all(
              color: _stormputtAccent(context).withValues(alpha: 0.4),
            ),
            children: [
              TableRow(
                children: [
                  Padding(
                    padding: const EdgeInsets.all(4),
                    child: AppText.bodySmall(
                      'Pts',
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.all(4),
                    child: Center(child: _pointsCell(plusTotal, minusTotal)),
                  ),
                ],
              ),
              TableRow(
                children: [
                  Padding(
                    padding: const EdgeInsets.all(4),
                    child: AppText.bodySmall(
                      'Putts',
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.all(4),
                    child: Center(
                      child: AppText.bodySmall('$totalMade/$totalPutts'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _pointsCell(int plus, int minus) {
    if (plus == 0 && minus == 0) {
      return AppText.bodySmall('0');
    }
    final List<InlineSpan> spans = [];
    if (plus != 0) {
      spans.add(
        TextSpan(
          text: '+$plus',
          style: context.appText.bodySmall.copyWith(
            color: context.appColors.success,
          ),
        ),
      );
    }
    if (minus != 0) {
      if (spans.isNotEmpty) spans.add(const TextSpan(text: '\n'));
      spans.add(
        TextSpan(
          text: '-${minus.abs()}',
          style: context.appText.bodySmall.copyWith(
            color: context.appColors.error,
          ),
        ),
      );
    }
    return RichText(
      textAlign: TextAlign.center,
      text: TextSpan(children: spans),
    );
  }

  Widget _buildDetailStatCard(_DetailStat stat, List<String> dst) {
    Widget distanceTable(String title, List<int> indices) {
      if (indices.isEmpty) return const SizedBox.shrink();
      return Column(
        children: [
          AppText.bodySmall(title, fontWeight: FontWeight.bold),
          Table(
            defaultColumnWidth: const IntrinsicColumnWidth(),
            border: TableBorder.all(
              color: _stormputtAccent(context).withValues(alpha: 0.4),
            ),
            children: [
              TableRow(
                children: [
                  for (var i in indices)
                    Padding(
                      padding: const EdgeInsets.all(4),
                      child: Center(
                        child: AppText.bodySmall(
                          dst[i],
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                ],
              ),
              TableRow(
                children: [
                  for (var i in indices)
                    Padding(
                      padding: const EdgeInsets.all(4),
                      child: Center(
                        child: AppText.bodySmall(
                          '${stat.hitsPerDst[i]}/${stat.puttsPerDst[i]}',
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
          const VerticalGap.tiny(),
        ],
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 16.0),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const VerticalGap.small(),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(stat.icon),
              const HorizontalGap.tiny(),
              AppText.body(stat.label, fontWeight: FontWeight.bold),
            ],
          ),
          AppText.bodySmall('${stat.hits}/${stat.total}'),
          SizedBox(
            width: 250,
            height: 250,
            child: SfCircularChart(
              legend: const Legend(
                isVisible: true,
                overflowMode: LegendItemOverflowMode.wrap,
              ),
              annotations: <CircularChartAnnotation>[
                CircularChartAnnotation(
                  widget: AppText.body(
                    '${stat.pct.toStringAsFixed(0)}%',
                    fontWeight: FontWeight.bold,
                  ),
                  radius: '0%',
                  angle: 90,
                ),
              ],
              series: <CircularSeries>[
                DoughnutSeries<_ChartData, String>(
                  animationDuration: 100,
                  innerRadius: '60%',
                  dataSource: [
                    if (stat.hits > 0) _ChartData('Hits', stat.hits.toDouble()),
                    if (stat.total - stat.hits > 0)
                      _ChartData('Misses', (stat.total - stat.hits).toDouble()),
                  ],
                  xValueMapper: (data, _) => data.category,
                  yValueMapper: (data, _) => data.value,
                  pointColorMapper: (data, index) => stat.hits == 0
                      ? _stormputtAccent(context).withValues(alpha: 0.4)
                      : data.category == 'Hits'
                      ? context.appColors.success.withValues(alpha: 0.69)
                      : _stormputtAccent(context).withValues(alpha: 0.4),
                  dataLabelSettings: DataLabelSettings(
                    isVisible: true,
                    textStyle: context.appText.body.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
          ),
          distanceTable('C1', [
            for (var i = 2; i <= 4 && i < dst.length; i++) i,
          ]),
          if (dst.length > 5)
            distanceTable('C2', [
              for (var i = 5; i <= 6 && i < dst.length; i++) i,
            ]),
          if (dst.length > 7)
            distanceTable('C2+', [for (var i = 7; i < dst.length; i++) i]),
        ],
      ),
    );
  }
}

class _ChartData {
  final String category;
  final double value;
  _ChartData(this.category, this.value);
}

class _DetailStat {
  final String label;
  final IconData icon;
  final List<int> hitsPerDst;
  final List<int> puttsPerDst;

  _DetailStat({required this.label, required this.icon, required int dstLength})
    : hitsPerDst = List.filled(dstLength, 0),
      puttsPerDst = List.filled(dstLength, 0);

  void add(int dstIndex, bool hit) {
    if (dstIndex < 0 || dstIndex >= puttsPerDst.length) return;
    puttsPerDst[dstIndex]++;
    if (hit) hitsPerDst[dstIndex]++;
  }

  int get total =>
      puttsPerDst.fold<int>(0, (previous, element) => previous + element);
  int get hits =>
      hitsPerDst.fold<int>(0, (previous, element) => previous + element);
  double get pct => total == 0 ? 0.0 : hits / total * 100;
}

class RoundStatsPage extends StatelessWidget {
  const RoundStatsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: AppText.body('Stats', context: context)),
      body: const Padding(
        padding: EdgeInsets.all(8.0),
        child: RoundStatsView(),
      ),
    );
  }
}
