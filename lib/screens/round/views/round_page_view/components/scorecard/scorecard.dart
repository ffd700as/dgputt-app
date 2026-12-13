import 'package:dgputt/components/hits_misses_card.dart';
import 'package:dgputt/components/games/statscard.dart';
import 'package:dgputt/screens/more/components/list_header.dart';
import 'package:dgputt/screens/round/views/rounds/components/share_round_sheet.dart';
import 'package:dgputt/utils/putt_points.dart';
import 'package:flutter/material.dart';
import 'package:dgputt/models/round/round.dart';
import 'package:dgputt/models/round/course_layout.dart';
import 'package:syncfusion_flutter_charts/charts.dart';
import 'package:dgputt/providers/aim_point_provider.dart';
import 'package:dgputt/utils/round_feedback.dart';
import 'package:provider/provider.dart';
import 'package:dgputt/providers/round/round_type_provider.dart';
import 'package:dgputt/models/settings/round_type_def.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/horizontal_gap.dart';

Color _stormputtAccent(BuildContext context) => context.gameColors.stormputt;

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

class ScorecardUI extends StatelessWidget {
  final CourseLayout layout;
  final Round round;
  final List<String> dst;

  const ScorecardUI({
    super.key,
    required this.layout,
    required this.round,
    required this.dst,
  });

  /// Compute last putt’s score on each hole as strokes (holePar + diff)
  List<int?> get _holeScores {
    final holes = List<int>.generate(layout.holeCount, (i) => i + 1);
    return holes.map((h) {
      final putts = round.putts?[h];
      PuttFor? pf;
      if (putts != null && putts.isNotEmpty) {
        pf = putts.last.puttFor;
      } else {
        pf = round.scores?[h];
        if (pf == null) return null;
      }
      // Use per-hole par, fallback to 3 if not specified
      final holePar = layout.holes[h]?.par ?? 3;
      return pf.strokesForPar(holePar);
    }).toList();
  }

  /// Count of circle-1 putts excluding tap-ins and 1-3m (indices 2,3,4)
  int get _c1x {
    return round.putts?.values
            .expand((list) => list)
            .where((p) => p.dstIndex >= 2 && p.dstIndex <= 4)
            .length ??
        0;
  }

  /// Count of circle-1 putts that were hits (indices 2–4)
  int get _c1xHits {
    return round.putts?.values
            .expand((list) => list)
            .where((p) => p.dstIndex >= 2 && p.dstIndex <= 4 && p.hit)
            .length ??
        0;
  }

  /// Hit percentage for C1x (0–100)
  double get _c1xPct {
    final total = _c1x;
    if (total == 0) return 0.0;
    return _c1xHits / total * 100;
  }

  /// Count of circle‑2 putts (indices 5–6)
  int get _c2 {
    return round.putts?.values
            .expand((list) => list)
            .where((p) => p.dstIndex == 5 || p.dstIndex == 6)
            .length ??
        0;
  }

  /// Count of circle‑2 putt hits (indices 5–6)
  int get _c2Hits {
    return round.putts?.values
            .expand((list) => list)
            .where((p) => (p.dstIndex == 5 || p.dstIndex == 6) && p.hit)
            .length ??
        0;
  }

  /// Hit percentage for C2 (0–100)
  double get _c2Pct {
    final total = _c2;
    if (total == 0) return 0.0;
    return _c2Hits / total * 100;
  }

  /// Formatted C1x percentage string for display
  String get _c1xPctLabel => _c1x == 0 ? '-' : '${_c1xPct.toStringAsFixed(0)}%';

  /// Formatted C2 percentage string for display
  String get _c2PctLabel => _c2 == 0 ? '-' : '${_c2Pct.toStringAsFixed(0)}%';

  /// Total putting score including penalties for missed putts.
  int get _puttingScore {
    final putts = round.putts?.values.expand((l) => l) ?? <RoundPutt>[];
    var score = 0;
    for (final p in putts) {
      score += p.hit ? hitPoints(p.dstIndex) : missPenalty(p.dstIndex);
    }
    return score;
  }

  /// Formatted putting score for display
  /// If no putts, returns '-'.
  String get _puttingScoreLabel {
    if (round.putts == null || round.putts!.isEmpty) return '-';
    return _puttingScore.toString();
  }

  /// Detailed stats grouped by category.
  Map<String, List<_DetailStat>> get _groupedDetailStats {
    final putts = round.putts?.values.expand((l) => l) ?? <RoundPutt>[];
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

    // Convert to Map<String, List<_DetailStat>> keeping insertion order.
    return grouped.map((key, value) => MapEntry(key, value.values.toList()));
  }

  /// Build a half (up to 9 holes) table
  Widget _buildHalf(BuildContext context, List<int> holes, List<int?> scores) {
    const int maxCols = 9; // 1–9 hull per halvdel
    final int missing = maxCols - holes.length;

    // Kolonne 0 får 1.4 × bredden til de andre
    final columnWidths = <int, TableColumnWidth>{
      0: const FlexColumnWidth(1.4),
      for (var i = 1; i <= maxCols; i++) i: const FlexColumnWidth(1),
    };

    // Hjelpefunksjon for å fylle ut tomme celler
    List<Widget> pad(List<Widget> children) => [
      ...children,
      for (var i = 0; i < missing; i++) const SizedBox(),
    ];

    return Table(
      columnWidths: columnWidths,
      defaultVerticalAlignment: TableCellVerticalAlignment.middle,
      border: TableBorder.symmetric(
        inside: BorderSide(color: Colors.grey.shade300),
      ),
      children: [
        // ---------------- Header ----------------
        TableRow(
          decoration: BoxDecoration(
            color: _stormputtAccent(context).withValues(alpha: 0.1),
          ),
          children: pad([
            Padding(
              padding: const EdgeInsets.all(4),
              child: AppText.bodySmall('Hole', fontWeight: FontWeight.bold),
            ),
            ...holes.map((h) => Center(child: AppText.bodySmall('$h'))),
          ]),
        ),

        // ---------------- Par ----------------
        TableRow(
          decoration: BoxDecoration(
            color: _stormputtAccent(context).withValues(alpha: 0.01),
          ),
          children: pad([
            Padding(
              padding: const EdgeInsets.all(4),
              child: AppText.bodySmall('Par', fontWeight: FontWeight.bold),
            ),
            ...holes.map((h) {
              final par = layout.holes[h]?.par ?? 3;
              return Center(
                child: Text(
                  '$par',
                  style: context.appText.bodySmall.copyWith(
                    color: context.appColors.textPrimary.withValues(alpha: 0.8),
                    fontStyle: FontStyle.italic,
                  ),
                ),
              );
            }),
          ]),
        ),

        // ---------------- Score ----------------
        TableRow(
          decoration: BoxDecoration(color: context.appColors.surface),
          children: pad([
            Padding(
              padding: const EdgeInsets.all(4),
              child: AppText.bodySmall('Score', fontWeight: FontWeight.bold),
            ),
            ...holes.map((h) {
              final idx = h - 1;
              final sc = scores[idx];
              if (sc == null) return const SizedBox();

              final par = layout.holes[h]?.par ?? 3;
              final diff = sc - par;

              Color? bg;
              if (sc == 1) {
                bg = context.appColors.primary;
              } else if (diff <= -2) {
                bg = context.appColors.ctaPrimary;
              } else if (diff == -1) {
                bg = context.appColors.success;
              }

              Widget cell = AppText.bodySmall('$sc');
              if (bg != null) {
                cell = CircleAvatar(
                  radius: 12,
                  backgroundColor: bg,
                  child: AppText.bodySmall(
                    '$sc',
                    fontWeight: FontWeight.bold,
                    color: context.appColors.onSecondary,
                  ),
                );
              } else if (diff > 0) {
                cell = Container(
                  padding: const EdgeInsets.symmetric(
                    vertical: 4,
                    horizontal: 6,
                  ),
                  decoration: BoxDecoration(
                    color: _stormputtAccent(context).withValues(alpha: 0.3),
                    borderRadius: BorderRadius.circular(2),
                  ),
                  child: AppText.bodySmall('$sc', fontWeight: FontWeight.bold),
                );
              }

              return Padding(
                padding: const EdgeInsets.all(4),
                child: GestureDetector(
                  onTap: () => _showBasketDialog(context, h),
                  child: Center(child: cell),
                ),
              );
            }),
          ]),
        ),

        // ---------------- Putts ----------------
        TableRow(
          decoration: BoxDecoration(color: context.appColors.surface),
          children: pad([
            const SizedBox.shrink(),
            ...holes.map((h) {
              final putts = round.putts?[h] ?? const [];
              if (putts.isEmpty) return const VerticalGap.medium();

              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Wrap(
                  spacing: 2,
                  runSpacing: 2,
                  alignment: WrapAlignment.center,
                  children: putts
                      .map(
                        (p) => Container(
                          width: 4,
                          height: 4,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: p.hit
                                ? context.appColors.successMutedStrong
                                : _stormputtAccent(
                                    context,
                                  ).withValues(alpha: 0.4),
                          ),
                        ),
                      )
                      .toList(),
                ),
              );
            }),
          ]),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final List<int> holes = List<int>.generate(layout.holeCount, (i) => i + 1);
    final List<int?> scores = _holeScores;
    final aimProvider = context.watch<AimPointProvider>();
    final Offset? currentAim = aimProvider.aimPoint;
    final Offset? roundAim = round.aimPointSnapshot;
    final Offset? aim = round.isFinished
        ? (roundAim ?? currentAim)
        : currentAim;
    final bool aimDiffers =
        round.isFinished &&
        roundAim != null &&
        currentAim != null &&
        roundAim != currentAim;

    // Only count holes that have a score (played)
    final playedIndices = scores
        .asMap()
        .entries
        .where((e) => e.value != null)
        .map((e) => e.key)
        .toList();
    final playedHoles = playedIndices.map((i) => holes[i]).toList();
    final int totalStrokes = playedIndices.fold<int>(
      0,
      (sum, i) => sum + (scores[i] ?? 0),
    );
    final int coursePar = layout.parTotal;
    final int totalPar = playedHoles.fold<int>(
      0,
      (sum, h) => sum + (layout.holes[h]?.par ?? 3),
    );
    final int diff = totalStrokes - totalPar;
    final String diffLabel = diff > 0
        ? '+$diff'
        : diff == 0
        ? 'E'
        : '$diff';

    // Split into segments of max 9 holes
    final segments = <List<int>>[];
    for (var i = 0; i < holes.length; i += 9) {
      segments.add(holes.skip(i).take(9).toList());
    }

    final typeProvider = context.read<RoundTypeProvider>();
    RoundTypeDef? def;
    if (round.type == RoundType.custom && round.customTypeId != null) {
      try {
        def = typeProvider.types.firstWhere((t) => t.id == round.customTypeId);
      } catch (_) {}
    } else if (round.type != null) {
      try {
        def = typeProvider.types.firstWhere((t) => t.id == round.type!.name);
      } catch (_) {}
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (round.isFinished)
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              icon: Icon(Icons.share, color: context.appColors.secondary),
              label: Text(
                'Share Round',
                style: context.appText.bodySmall
                    .copyWith(fontWeight: FontWeight.bold)
                    .copyWith(color: context.appColors.secondary),
              ),
              onPressed: () {
                ShareRoundSheet.open(
                  context,
                  round,
                  layout: layout,
                  typeDef: def,
                );
              },
            ),
          ),
        ExpansionTile(
          leading: CircleAvatar(
            backgroundColor: diff.isNegative
                ? context.appColors.successMutedStrong
                : diff == 0
                ? context.appColors.background
                : _stormputtAccent(context).withValues(alpha: 0.5),
            radius: 25,
            child: AppText.heading2(diffLabel),
          ),
          title: Row(
            children: [
              AppText.bodySmall('Throws: $totalStrokes • '),
              AppText.bodySmall('Putts: ${round.totalPutts}'),
            ],
          ),
          subtitle: Row(
            children: [
              Flexible(
                child: AppText.bodySmall(
                  '${layout.name} • ',
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              AppText.bodySmall('Par: $coursePar'),
            ],
          ),
          children: [
            for (var i = 0; i < segments.length; i++) ...[
              _buildHalf(context, segments[i], scores),
              if (i < segments.length - 1) const VerticalGap.medium(),
            ],
          ],
        ),
        const VerticalGap.small(),
        Row(
          children: [
            _statBox('C1x', _c1xPctLabel, () => _showC1xDialog(context), 1),
            const HorizontalGap.tiny(),
            _statBox('C2', _c2PctLabel, () => _showC2Dialog(context), 1),
            const HorizontalGap.tiny(),
            _statBox(
              'PUTT SCORE',
              _puttingScoreLabel,
              () => _showScoreDialog(context),
              1,
            ),
          ],
        ),
        const VerticalGap.small(),
        _hitPointsCard(context, aim),
        const VerticalGap.small(),
        if (aimDiffers) ...[_aimPointWarning(), const VerticalGap.small()],
        if (round.isFinished) ...[
          _feedbackCard(context, aim),
          const VerticalGap.small(),
        ],
        if (_groupedDetailStats.isNotEmpty) ...[
          const VerticalGap.small(),
          for (final entry in _groupedDetailStats.entries) ...[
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
                        content: _buildDetailStatCard(context, entry.value[i]),
                      ),
                    ),
                    child: StatsCard(
                      label: entry.value[i].label,
                      value: '${entry.value[i].pct.toStringAsFixed(0)}%',
                      color: context.appColors.secondary,
                      icon: entry.value[i].icon,
                      width: MediaQuery.of(context).size.width * 0.28,
                      iconInLabel: true,
                    ),
                  ),
              ],
            ),
            const VerticalGap.small(),
          ],
        ],
      ],
    );
  }

  Widget _buildDetailStatCard(BuildContext context, _DetailStat stat) {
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

    return Card(
      elevation: 0,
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
                      ? context.appColors.successMutedStrong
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

  void _showBasketDialog(BuildContext context, int hole) {
    showDialog(
      context: context,
      builder: (ctx) {
        final putts = round.putts?[hole] ?? const [];
        return AlertDialog(
          content: SizedBox(
            width: double.maxFinite,
            child: putts.isEmpty
                ? AppText.bodySmall('No putts for basket $hole')
                : SingleChildScrollView(
                    child: Column(
                      children: [
                        Row(
                          children: [
                            AppText.body(
                              'Basket $hole',
                              fontWeight: FontWeight.bold,
                            ),
                            const Spacer(),
                            AppText.bodySmall(
                              '${putts.length} putt${putts.length == 1 ? '' : 's'}',
                            ),
                          ],
                        ),
                        const VerticalGap.small(),
                        for (var i = 0; i < putts.length; i++) ...[
                          Row(
                            children: [
                              AppText.bodySmall(
                                putts[i].dstIndex == 0
                                    ? '${dst[putts[i].dstIndex]} for ${putts[i].puttFor.label.toLowerCase()}'
                                    : 'For ${putts[i].puttFor.label.toLowerCase()} from ${dst[putts[i].dstIndex]}',
                                fontWeight: FontWeight.bold,
                              ),
                              const HorizontalGap.tiny(),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 4,
                                  vertical: 1,
                                ),
                                decoration: BoxDecoration(
                                  color: putts[i].hit
                                      ? context.appColors.successMutedStrong
                                      : context.appColors.errorMuted,
                                  borderRadius: BorderRadius.circular(4),
                                ),
                                child: Text(
                                  putts[i].hit ? 'Hit' : 'Miss',
                                  style: putts[i].hit
                                      ? Theme.of(
                                          ctx,
                                        ).appText.bodySmall.copyWith(
                                          fontWeight: FontWeight.bold,
                                          color: Theme.of(
                                            ctx,
                                          ).appColors.onSecondary,
                                        )
                                      : Theme.of(
                                          ctx,
                                        ).appText.bodySmall.copyWith(
                                          fontWeight: FontWeight.bold,
                                        ),
                                ),
                              ),
                            ],
                          ),
                          const VerticalGap.small(),
                          _buildPuttDetailsRow(putts[i], ctx),
                          if (i < putts.length - 1) const VerticalGap.small(),
                        ],
                      ],
                    ),
                  ),
          ),
        );
      },
    );
  }

  Widget _buildPuttDetailsRow(RoundPutt putt, BuildContext context) {
    final details = <Widget>[];
    if (putt.hitPoint != null || putt.missPoint != null) {
      details.add(
        _detailChip(
          putt.hitPoint != null ? Icons.radio_button_checked : Icons.close,
          putt.hitPoint != null ? 'Hitpoint' : 'Misspoint',
          context,
        ),
      );
    }
    if (putt.stance != null) {
      details.add(_detailChip(putt.stance!.icon, putt.stance!.label, context));
    }
    if (putt.style != null) {
      details.add(_detailChip(putt.style!.icon, putt.style!.label, context));
    }
    if (putt.wind != null) {
      details.add(_detailChip(putt.wind!.icon, putt.wind!.label, context));
    }
    if (putt.elevation != null) {
      details.add(
        _detailChip(putt.elevation!.icon, putt.elevation!.label, context),
      );
    }
    if (putt.tension != null) {
      details.add(
        _detailChip(putt.tension!.icon, putt.tension!.label, context),
      );
    }
    if (putt.obstacle != null) {
      details.add(
        _detailChip(putt.obstacle!.icon, putt.obstacle!.label, context),
      );
    }
    if (putt.footing != null) {
      details.add(
        _detailChip(putt.footing!.icon, putt.footing!.label, context),
      );
    }
    return Align(
      alignment: Alignment.centerLeft,
      child: Wrap(spacing: 4.0, runSpacing: 4.0, children: details),
    );
  }

  Widget _detailChip(IconData icon, String label, BuildContext context) {
    return IntrinsicWidth(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 2.0),
        decoration: BoxDecoration(
          color: _stormputtAccent(context).withValues(alpha: 0.3),
          borderRadius: BorderRadius.circular(4.0),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 16),
            const HorizontalGap.tiny(),
            AppText.bodySmall(label, fontWeight: FontWeight.bold),
          ],
        ),
      ),
    );
  }

  Widget _statBox(
    String label,
    String value,
    VoidCallback onTap,
    double elevation,
  ) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: Card(
          elevation: elevation,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Column(
              children: [
                AppText.body(value, fontWeight: FontWeight.bold),
                AppText.label(label),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _showC1xDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        contentPadding: EdgeInsets.zero,
        content: _c1xCard(context),
      ),
    );
  }

  void _showC2Dialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        contentPadding: EdgeInsets.zero,
        content: _c2Card(context),
      ),
    );
  }

  void _showScoreDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        contentPadding: EdgeInsets.zero,
        content: _puttScoreCard(context),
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

  Widget _c1xCard(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 16.0),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const VerticalGap.small(),
          AppText.body('C1x', fontWeight: FontWeight.bold),
          AppText.bodySmall('$_c1xHits/$_c1x'),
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
                    _c1xPctLabel,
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
                    if (_c1xHits > 0) _ChartData('Hits', _c1xHits.toDouble()),
                    if ((_c1x - _c1xHits) > 0)
                      _ChartData('Misses', (_c1x - _c1xHits).toDouble()),
                  ],
                  xValueMapper: (data, _) => data.category,
                  yValueMapper: (data, _) => data.value,
                  pointColorMapper: (data, index) {
                    final category = (index == 0 && _c1xHits > 0)
                        ? 'Hits'
                        : 'Misses';
                    return category == 'Hits'
                        ? context.appColors.successMutedStrong
                        : _stormputtAccent(context).withValues(alpha: 0.4);
                  },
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
                        dst[2],
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.all(4),
                    child: Center(
                      child: AppText.bodySmall(
                        dst[3],
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.all(4),
                    child: Center(
                      child: AppText.bodySmall(
                        dst[4],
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
                        '${round.putts?.values.expand((l) => l).where((p) => p.dstIndex == 2 && p.hit).length ?? 0}'
                        '/${round.putts?.values.expand((l) => l).where((p) => p.dstIndex == 2).length ?? 0}',
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.all(4),
                    child: Center(
                      child: AppText.bodySmall(
                        '${round.putts?.values.expand((l) => l).where((p) => p.dstIndex == 3 && p.hit).length ?? 0}'
                        '/${round.putts?.values.expand((l) => l).where((p) => p.dstIndex == 3).length ?? 0}',
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.all(4),
                    child: Center(
                      child: AppText.bodySmall(
                        '${round.putts?.values.expand((l) => l).where((p) => p.dstIndex == 4 && p.hit).length ?? 0}'
                        '/${round.putts?.values.expand((l) => l).where((p) => p.dstIndex == 4).length ?? 0}',
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.all(4),
                    child: Center(child: AppText.bodySmall('$_c1xHits/$_c1x')),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _c2Card(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 16.0),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const VerticalGap.small(),
          AppText.body('C2', fontWeight: FontWeight.bold),
          AppText.bodySmall('$_c2Hits/$_c2'),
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
                    _c2PctLabel,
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
                    if (_c2Hits > 0) _ChartData('Hits', _c2Hits.toDouble()),
                    if ((_c2 - _c2Hits) > 0)
                      _ChartData('Misses', (_c2 - _c2Hits).toDouble()),
                  ],
                  xValueMapper: (data, _) => data.category,
                  yValueMapper: (data, _) => data.value,
                  pointColorMapper: (data, index) => _c2Hits == 0
                      ? _stormputtAccent(context).withValues(alpha: 0.4)
                      : index == 0
                      ? context.appColors.successMutedStrong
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
                        '${round.putts?.values.expand((l) => l).where((p) => p.dstIndex == 5 && p.hit).length ?? 0}'
                        '/${round.putts?.values.expand((l) => l).where((p) => p.dstIndex == 5).length ?? 0}',
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.all(4),
                    child: Center(
                      child: AppText.bodySmall(
                        '${round.putts?.values.expand((l) => l).where((p) => p.dstIndex == 6 && p.hit).length ?? 0}'
                        '/${round.putts?.values.expand((l) => l).where((p) => p.dstIndex == 6).length ?? 0}',
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.all(4),
                    child: Center(child: AppText.bodySmall('$_c2Hits/$_c2')),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _puttScoreCard(BuildContext context) {
    // Points maps
    final plusPts = <int, int>{};
    final minusPts = <int, int>{};
    final madePerDst = <int, int>{};
    final totalPerDst = <int, int>{};
    final putts = round.putts?.values.expand((l) => l) ?? <RoundPutt>[];
    for (final p in putts) {
      if (p.dstIndex > 1) {
        totalPerDst[p.dstIndex] = (totalPerDst[p.dstIndex] ?? 0) + 1;
        if (p.hit) {
          madePerDst[p.dstIndex] = (madePerDst[p.dstIndex] ?? 0) + 1;
          final pts = hitPoints(p.dstIndex);
          plusPts[p.dstIndex] = (plusPts[p.dstIndex] ?? 0) + pts;
        } else if (p.dstIndex <= 4) {
          final pen = missPenalty(p.dstIndex);
          minusPts[p.dstIndex] = (minusPts[p.dstIndex] ?? 0) + pen;
        }
      }
    }
    final pts = <int, int>{};
    for (final i in {...plusPts.keys, ...minusPts.keys}) {
      pts[i] = (plusPts[i] ?? 0) + (minusPts[i] ?? 0);
    }
    final plusTotal = plusPts.values.fold<int>(0, (a, b) => a + b);
    final minusTotal = minusPts.values.fold<int>(0, (a, b) => a + b);
    final totalPoints = plusTotal + minusTotal;

    // C1 totals (indices 2-4)
    final c1Indices = [2, 3, 4];
    final c1PlusTotal = c1Indices.fold<int>(0, (a, i) => a + (plusPts[i] ?? 0));
    final c1MinusTotal = c1Indices.fold<int>(
      0,
      (a, i) => a + (minusPts[i] ?? 0),
    );
    final c1MadeTotal = c1Indices.fold<int>(
      0,
      (a, i) => a + (madePerDst[i] ?? 0),
    );
    final c1PuttsTotal = c1Indices.fold<int>(
      0,
      (a, i) => a + (totalPerDst[i] ?? 0),
    );

    // C2 totals (indices 5-6)
    final c2Indices = [5, 6];
    final c2PlusTotal = c2Indices.fold<int>(0, (a, i) => a + (plusPts[i] ?? 0));
    final c2MinusTotal = c2Indices.fold<int>(
      0,
      (a, i) => a + (minusPts[i] ?? 0),
    );
    final c2MadeTotal = c2Indices.fold<int>(
      0,
      (a, i) => a + (madePerDst[i] ?? 0),
    );
    final c2PuttsTotal = c2Indices.fold<int>(
      0,
      (a, i) => a + (totalPerDst[i] ?? 0),
    );

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 16.0),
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
          // C1 Table (indices 2-4)
          Column(
            children: [
              const ListHeader(text: 'C1'),
              SizedBox(
                width: 320,
                child: Table(
                  defaultColumnWidth: const IntrinsicColumnWidth(),
                  defaultVerticalAlignment: TableCellVerticalAlignment.middle,
                  border: TableBorder.all(
                    color: _stormputtAccent(context).withValues(alpha: 0.4),
                  ),
                  children: [
                    TableRow(
                      children: [
                        const HorizontalGap.xLarge(),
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
                        for (var i = 2; i <= 4; i++)
                          Padding(
                            padding: const EdgeInsets.all(4),
                            child: Center(
                              child: _pointsCell(
                                context,
                                plusPts[i] ?? 0,
                                minusPts[i] ?? 0,
                              ),
                            ),
                          ),
                        Padding(
                          padding: const EdgeInsets.all(4),
                          child: Center(
                            child: _pointsCell(
                              context,
                              c1PlusTotal,
                              c1MinusTotal,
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
                            'Putts',
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        for (var i = 2; i <= 4; i++)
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
                            child: AppText.bodySmall(
                              '$c1MadeTotal/$c1PuttsTotal',
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          const VerticalGap.small(),
          // C2 Table (indices 5-6)
          Column(
            children: [
              const ListHeader(text: 'C2'),
              SizedBox(
                width: 320,
                child: Table(
                  defaultColumnWidth: const IntrinsicColumnWidth(),
                  defaultVerticalAlignment: TableCellVerticalAlignment.middle,
                  border: TableBorder.all(
                    color: _stormputtAccent(context).withValues(alpha: 0.4),
                  ),
                  children: [
                    TableRow(
                      children: [
                        const HorizontalGap.xLarge(),
                        for (var i = 5; i <= 6; i++)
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
                        for (var i = 5; i <= 6; i++)
                          Padding(
                            padding: const EdgeInsets.all(4),
                            child: Center(
                              child: _pointsCell(
                                context,
                                plusPts[i] ?? 0,
                                minusPts[i] ?? 0,
                              ),
                            ),
                          ),
                        Padding(
                          padding: const EdgeInsets.all(4),
                          child: Center(
                            child: _pointsCell(
                              context,
                              c2PlusTotal,
                              c2MinusTotal,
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
                            'Putts',
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        for (var i = 5; i <= 6; i++)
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
                            child: AppText.bodySmall(
                              '$c2MadeTotal/$c2PuttsTotal',
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          const VerticalGap.small(),
          // Total points row
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              AppText.body('Total Points: ', fontWeight: FontWeight.bold),
              Text(
                '$plusTotal',
                style: context.appText.body
                    .copyWith(fontWeight: FontWeight.bold)
                    .copyWith(color: context.appColors.success),
              ),
              AppText.body(' - ', fontWeight: FontWeight.bold),
              Text(
                '${minusTotal.abs()}',
                style: context.appText.body
                    .copyWith(fontWeight: FontWeight.bold)
                    .copyWith(color: context.appColors.error),
              ),
              AppText.body(' = $totalPoints', fontWeight: FontWeight.bold),
            ],
          ),
        ],
      ),
    );
  }

  Widget _pointsCell(BuildContext context, int plus, int minus) {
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

  Widget _hitPointsCard(BuildContext context, Offset? aim) {
    final putts =
        round.putts?.values.expand((l) => l).toList() ?? <RoundPutt>[];
    return HitsMissesCard(putts: putts, aimPoint: aim);
  }

  Widget _feedbackCard(BuildContext context, Offset? aim) {
    final putts =
        round.putts?.values.expand((l) => l).toList() ?? <RoundPutt>[];
    final text = RoundFeedback.generate(putts, aim);
    return ExpansionTile(
      tilePadding: const EdgeInsets.symmetric(horizontal: 8.0),
      title: AppText.body(
        'Feedback on your putting',
        fontWeight: FontWeight.bold,
      ),
      children: [
        Padding(
          padding: const EdgeInsets.all(8.0),
          child: AppText.bodySmall(text),
        ),
      ],
    );
  }

  Widget _aimPointWarning() {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Icon(Icons.info_outline, size: 16),
        const HorizontalGap.tiny(),
        Expanded(
          child: AppText.bodySmall(
            'Your aim point at the time of this round differs from the aim point you have now. This scorecard uses the aim point from when the round was played.',
          ),
        ),
      ],
    );
  }
}
