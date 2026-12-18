import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/app_button.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/providers/aim_point_provider.dart';
import 'package:dgputt/providers/setting_provider.dart';
import 'package:dgputt/screens/round/views/round_page_view/components/scorecard/basket_overlay.dart';
import 'package:dgputt/utils/shot_stats.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:syncfusion_flutter_charts/charts.dart';

class AimStatsCard extends StatefulWidget {
  final List<Map<String, dynamic>> aimPutts;
  final String selectedPeriod;
  final Color color;

  const AimStatsCard({
    super.key,
    required this.aimPutts,
    required this.selectedPeriod,
    required this.color,
  });

  @override
  State<AimStatsCard> createState() => _AimStatsCardState();
}

class _AimStatsCardState extends State<AimStatsCard> {
  // Independent C1/C2/All toggles per card (0=C1, 1=C2, 2=All)
  int _hitMapCircle = 0;
  int _accPrecCircle = 0;
  int _driftCircle = 0;

  // Independent hit/miss filter per card (0=All, 1=Hits, 2=Misses)
  int _hitMapHitFilter = 0;
  // For AccPrec and Drift: 0=All, 1=Hit/Miss (show both as separate series)
  int _accPrecHitFilter = 0;
  int _driftHitFilter = 0;

  // Distance range selection for hit map (null = no filter)
  String? _dstRangeStart;
  String? _dstRangeEnd;

  bool _showAverage = true;
  bool _showAim = true;

  // ── Distance / index helpers ──────────────────────────────────────────────

  List<String?> _resolveDstList() {
    final settings = Provider.of<SettingsProvider>(context, listen: false);
    return (settings.dst).cast<String?>();
  }

  /// Returns the index of a stored dst value in the dstList.
  int _dstIndex(dynamic raw, List<String?> dstList) {
    if (raw is int) return raw;
    final str = raw as String? ?? '';
    return dstList.indexOf(str);
  }

  /// Resolves a stored dst value (int index or legacy String label) to a label.
  String _dstLabel(dynamic raw, List<String?> dstList) {
    if (raw is int) {
      return raw >= 0 && raw < dstList.length
          ? (dstList[raw] ?? '$raw')
          : '$raw';
    }
    return raw as String? ?? '';
  }

  // ── C1/C2 helpers ─────────────────────────────────────────────────────────

  // Index 6 intentionally belongs to both C1 and C2.
  static const int _c1Boundary = 6;

  bool get _hasC1 {
    final dstList = _resolveDstList();
    return widget.aimPutts.any(
      (p) => _dstIndex(p['dst'], dstList) <= _c1Boundary,
    );
  }

  bool get _hasC2 {
    final dstList = _resolveDstList();
    return widget.aimPutts.any(
      (p) => _dstIndex(p['dst'], dstList) >= _c1Boundary,
    );
  }

  List<Map<String, dynamic>> _circleFiltered(
    List<Map<String, dynamic>> putts,
    int circleOption,
  ) {
    if (!_hasC1 || !_hasC2) return putts;
    final dstList = _resolveDstList();
    if (circleOption == 0) {
      return putts
          .where((p) => _dstIndex(p['dst'], dstList) <= _c1Boundary)
          .toList();
    } else if (circleOption == 1) {
      return putts
          .where((p) => _dstIndex(p['dst'], dstList) >= _c1Boundary)
          .toList();
    }
    return putts;
  }

  List<Map<String, dynamic>> _hitFilter(
    List<Map<String, dynamic>> putts,
    int filter,
  ) {
    if (filter == 1) return putts.where((p) => p['hit'] == true).toList();
    if (filter == 2) return putts.where((p) => p['hit'] == false).toList();
    return putts;
  }

  // ── Period + range filtering ───────────────────────────────────────────────

  List<Map<String, dynamic>> _periodFiltered() {
    if (widget.selectedPeriod == 'all') return widget.aimPutts;
    final months = widget.selectedPeriod == '12m' ? 12 : 3;
    final cutoff = DateTime.now().subtract(Duration(days: 30 * months));
    return widget.aimPutts.where((p) {
      final d = DateTime.tryParse(p['date'] as String? ?? '');
      return d != null && d.isAfter(cutoff);
    }).toList();
  }

  /// Filtered putts for the hit map (C1/C2 + period + dst range).
  List<Map<String, dynamic>> _filtered() {
    var putts = _circleFiltered(_periodFiltered(), _hitMapCircle);
    if (_dstRangeStart != null) {
      final dstList = _resolveDstList();
      final startIdx = dstList.indexOf(_dstRangeStart!);
      final endIdx = _dstRangeEnd != null
          ? dstList.indexOf(_dstRangeEnd!)
          : startIdx;
      final minIdx = startIdx < endIdx ? startIdx : endIdx;
      final maxIdx = startIdx > endIdx ? startIdx : endIdx;
      putts = putts.where((p) {
        final idx = _dstIndex(p['dst'], dstList);
        return idx >= minIdx && idx <= maxIdx;
      }).toList();
    }
    return putts;
  }

  List<String> _availableDsts() {
    final dstList = _resolveDstList();
    final circlePeriodPutts = _circleFiltered(_periodFiltered(), _hitMapCircle);
    final dsts = circlePeriodPutts
        .map((p) => _dstLabel(p['dst'], dstList))
        .where((d) => d.isNotEmpty)
        .toSet()
        .toList();
    dsts.sort((a, b) => dstList.indexOf(a).compareTo(dstList.indexOf(b)));
    return dsts;
  }

  // ── Distance range chip logic ─────────────────────────────────────────────

  void _onDstChipTap(String label) {
    setState(() {
      if (_dstRangeStart == null) {
        _dstRangeStart = label;
      } else if (_dstRangeEnd == null) {
        if (_dstRangeStart == label) {
          _dstRangeStart = null; // deselect
        } else {
          _dstRangeEnd = label; // extend to range
        }
      } else {
        // Reset and start new
        _dstRangeStart = label;
        _dstRangeEnd = null;
      }
    });
  }

  bool _isDstInRange(String label, List<String> dstList) {
    if (_dstRangeStart == null) return false;
    final startIdx = dstList.indexOf(_dstRangeStart!);
    final endIdx = _dstRangeEnd != null
        ? dstList.indexOf(_dstRangeEnd!)
        : startIdx;
    final minIdx = startIdx < endIdx ? startIdx : endIdx;
    final maxIdx = startIdx > endIdx ? startIdx : endIdx;
    final idx = dstList.indexOf(label);
    return idx >= minIdx && idx <= maxIdx;
  }

  // ── Build ──────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final aimPoint = Provider.of<AimPointProvider>(context).aimPoint;
    final filtered = _filtered();
    final dsts = _availableDsts();

    // Apply hit/miss filter for hit map display and stats
    final hitMapData = _hitFilter(filtered, _hitMapHitFilter);
    final total = hitMapData.length;

    final hits = hitMapData.where((p) => p['hit'] == true).toList();
    final misses = hitMapData.where((p) => p['hit'] == false).toList();

    final hitPct = total == 0 ? 0.0 : hits.length / total * 100;
    final ptsSum = hitMapData.fold<int>(
      0,
      (sum, p) => sum + ((p['pts'] as num?)?.toInt() ?? 0),
    );
    final avgPts = total == 0 ? 0.0 : ptsSum / total;

    final hitShots = hits
        .where((p) => p['x'] != null && p['y'] != null)
        .map(
          (p) => Shot((p['x'] as num).toDouble(), (p['y'] as num).toDouble()),
        )
        .toList();

    final accuracy = (aimPoint != null && hitShots.isNotEmpty)
        ? ShotStats.accuracyScore(hitShots, aimPoint, 0.33)
        : 0.0;
    final precision = hitShots.length >= 2
        ? ShotStats.precisionScore(hitShots, 0.33)
        : 0.0;

    final hitOffsets = hits
        .where((p) => p['x'] != null && p['y'] != null)
        .map(
          (p) => Offset((p['x'] as num).toDouble(), (p['y'] as num).toDouble()),
        )
        .toList();
    final missOffsets = misses
        .where((p) => p['x'] != null && p['y'] != null)
        .map(
          (p) => Offset((p['x'] as num).toDouble(), (p['y'] as num).toDouble()),
        )
        .toList();

    return Column(
      children: [
        _buildHitMapCard(
          context,
          dsts: dsts,
          total: total,
          hitPct: hitPct,
          avgPts: avgPts,
          accuracy: accuracy,
          precision: precision,
          hitOffsets: hitOffsets,
          missOffsets: missOffsets,
          aimPoint: aimPoint,
        ),
        const VerticalGap.small(),
        _buildAccPrecCard(context),
        const VerticalGap.small(),
        _buildDriftCard(context),
      ],
    );
  }

  // ── Hit map expandable ────────────────────────────────────────────────────

  Widget _buildHitMapCard(
    BuildContext context, {
    required List<String> dsts,
    required int total,
    required double hitPct,
    required double avgPts,
    required double accuracy,
    required double precision,
    required List<Offset> hitOffsets,
    required List<Offset> missOffsets,
    required Offset? aimPoint,
  }) {
    final dstList = _resolveDstList().cast<String>();
    return Card(
      elevation: 0,
      child: ExpansionTile(
        title: AppText.body('Hit map', fontWeight: FontWeight.bold),
        initiallyExpanded: true,
        iconColor: context.appColors.textPrimary,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Column(
              children: [
                if (_hasC1 && _hasC2)
                  _compactToggle(
                    isSelected: [
                      _hitMapCircle == 0,
                      _hitMapCircle == 1,
                      _hitMapCircle == 2,
                    ],
                    onPressed: (i) => setState(() {
                      _hitMapCircle = i;
                      _dstRangeStart = null;
                      _dstRangeEnd = null;
                    }),
                    labels: const ['C1', 'C2', 'All'],
                  ),
                _compactToggle(
                  isSelected: [
                    _hitMapHitFilter == 0,
                    _hitMapHitFilter == 1,
                    _hitMapHitFilter == 2,
                  ],
                  onPressed: (i) => setState(() => _hitMapHitFilter = i),
                  labels: const ['All', 'Hits', 'Miss'],
                ),
              ],
            ),
          ),
          if (dsts.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 4, 8, 0),
              child: _buildChipGrid(dsts, dstList),
            ),
          const VerticalGap.small(),
          Row(
            children: [
              _statBox('HIT %', '${hitPct.toStringAsFixed(0)}%'),
              _statBox('AVG PTS', avgPts.toStringAsFixed(1)),
              _statBox('ACCURACY', '${accuracy.toStringAsFixed(0)}%'),
              _statBox('PRECISION', '${precision.toStringAsFixed(0)}%'),
            ],
          ),
          const VerticalGap.small(),
          if (total == 0)
            Padding(
              padding: EdgeInsets.symmetric(
                vertical: context.appSpacing.verticalXl,
              ),
              child: Center(
                child: AppText.bodySmall(
                  'No data for this filter',
                  color: context.appColors.textMuted,
                ),
              ),
            )
          else
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: SizedBox(
                height: 280,
                child: BasketOverlay(
                  hitOffsets: hitOffsets,
                  missOffsets: missOffsets,
                  grouped: false,
                  showAverage: _showAverage,
                  aimPoint: aimPoint,
                  showAimPoint: _showAim,
                ),
              ),
            ),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              _toggleButton(
                label: _showAverage ? 'Hide Avg' : 'Show Avg',
                icon: Icons.adjust,
                active: _showAverage,
                onPressed: () => setState(() => _showAverage = !_showAverage),
              ),
              _toggleButton(
                label: _showAim ? 'Hide Aim' : 'Show Aim',
                icon: Icons.center_focus_strong,
                active: _showAim,
                onPressed: () => setState(() => _showAim = !_showAim),
              ),
            ],
          ),
          const VerticalGap.small(),
        ],
      ),
    );
  }

  // ── Accuracy & Precision vs Distance ─────────────────────────────────────

  List<_DstStats> _buildAccPrecRows(
    List<Map<String, dynamic>> data,
    List<String?> dstList,
    Offset? aimPoint,
  ) {
    final dsts =
        data
            .map((p) => _dstLabel(p['dst'], dstList))
            .where((d) => d.isNotEmpty)
            .toSet()
            .toList()
          ..sort((a, b) => dstList.indexOf(a).compareTo(dstList.indexOf(b)));

    final rows = <_DstStats>[];
    for (final dst in dsts) {
      final putts = data
          .where((p) => _dstLabel(p['dst'], dstList) == dst)
          .toList();
      if (putts.isEmpty) continue;
      final hits = putts.where((p) => p['hit'] == true).toList();
      final hitPct = hits.length / putts.length * 100;
      final shots = putts
          .where((p) => p['x'] != null && p['y'] != null)
          .map(
            (p) => Shot((p['x'] as num).toDouble(), (p['y'] as num).toDouble()),
          )
          .toList();
      final acc = (aimPoint != null && shots.isNotEmpty)
          ? ShotStats.accuracyScore(shots, aimPoint, 0.33)
          : null;
      final prec = shots.length >= 2
          ? ShotStats.precisionScore(shots, 0.33)
          : null;
      final accX = (aimPoint != null && shots.isNotEmpty)
          ? ShotStats.accuracyScore1D(shots, aimPoint.dx, 0.33, (s) => s.x)
          : null;
      final accY = (aimPoint != null && shots.isNotEmpty)
          ? ShotStats.accuracyScore1D(shots, aimPoint.dy, 0.33, (s) => s.y)
          : null;
      final precX = shots.length >= 2
          ? ShotStats.precisionScore1D(shots, 0.33, (s) => s.x)
          : null;
      final precY = shots.length >= 2
          ? ShotStats.precisionScore1D(shots, 0.33, (s) => s.y)
          : null;
      rows.add(
        _DstStats(
          dst: dst,
          hitPct: hitPct,
          accuracy: acc,
          precision: prec,
          accuracyX: accX,
          accuracyY: accY,
          precisionX: precX,
          precisionY: precY,
        ),
      );
    }
    return rows;
  }

  Widget _buildAccPrecCard(BuildContext context) {
    final aimPoint = Provider.of<AimPointProvider>(
      context,
      listen: false,
    ).aimPoint;
    final accuracyColor = context.appColors.warning;
    final precisionColor = context.appColors.info;
    final dstList = _resolveDstList();
    final circleData = _circleFiltered(_periodFiltered(), _accPrecCircle);
    final showXY = _accPrecHitFilter == 1;

    final allRows = _buildAccPrecRows(circleData, dstList, aimPoint);
    final isEmpty = allRows.isEmpty;

    return Card(
      elevation: 0,
      child: ExpansionTile(
        title: AppText.body(
          'Accuracy & Precision',
          fontWeight: FontWeight.bold,
        ),
        initiallyExpanded: false,
        iconColor: context.appColors.textPrimary,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Column(
              children: [
                if (_hasC1 && _hasC2)
                  _compactToggle(
                    isSelected: [
                      _accPrecCircle == 0,
                      _accPrecCircle == 1,
                      _accPrecCircle == 2,
                    ],
                    onPressed: (i) => setState(() => _accPrecCircle = i),
                    labels: const ['C1', 'C2', 'All'],
                  ),
                _compactToggle(
                  isSelected: [_accPrecHitFilter == 0, _accPrecHitFilter == 1],
                  onPressed: (i) => setState(() => _accPrecHitFilter = i),
                  labels: const ['Combined', 'L/R · H/L'],
                ),
              ],
            ),
          ),
          if (isEmpty)
            Padding(
              padding: EdgeInsets.symmetric(
                vertical: context.appSpacing.verticalXl,
              ),
              child: Center(
                child: AppText.bodySmall(
                  'No data',
                  color: context.appColors.textMuted,
                ),
              ),
            )
          else
            Builder(
              builder: (context) {
                final vals = <double>[];
                for (final r in allRows) {
                  if (r.accuracy != null) vals.add(r.accuracy!);
                  if (r.precision != null) vals.add(r.precision!);
                  if (r.accuracyX != null) vals.add(r.accuracyX!);
                  if (r.accuracyY != null) vals.add(r.accuracyY!);
                  if (r.precisionX != null) vals.add(r.precisionX!);
                  if (r.precisionY != null) vals.add(r.precisionY!);
                }
                final rawMin = vals.isEmpty
                    ? 0.0
                    : vals.reduce((a, b) => a < b ? a : b);
                final rawMax = vals.isEmpty
                    ? 100.0
                    : vals.reduce((a, b) => a > b ? a : b);
                final yMin = ((rawMin - 5) / 10).floor() * 10.0;
                final yMax = ((rawMax + 5) / 10).ceil() * 10.0;

                return SizedBox(
                  height: 240,
                  child: SfCartesianChart(
                    enableAxisAnimation: false,
                    primaryXAxis: const CategoryAxis(),
                    primaryYAxis: NumericAxis(
                      minimum: yMin.clamp(0, 100),
                      maximum: yMax.clamp(0, 100),
                    ),
                    tooltipBehavior: TooltipBehavior(enable: true),
                    legend: const Legend(
                      isVisible: true,
                      position: LegendPosition.bottom,
                    ),
                    series: <CartesianSeries>[
                      if (!showXY) ...[
                        LineSeries<_DstStats, String>(
                          name: 'Accuracy',
                          dataSource: allRows
                              .where((s) => s.accuracy != null)
                              .toList(),
                          xValueMapper: (s, _) => s.dst,
                          yValueMapper: (s, _) =>
                              double.parse(s.accuracy!.toStringAsFixed(1)),
                          color: accuracyColor,
                          markerSettings: const MarkerSettings(isVisible: true),
                        ),
                        LineSeries<_DstStats, String>(
                          name: 'Precision',
                          dataSource: allRows
                              .where((s) => s.precision != null)
                              .toList(),
                          xValueMapper: (s, _) => s.dst,
                          yValueMapper: (s, _) =>
                              double.parse(s.precision!.toStringAsFixed(1)),
                          color: precisionColor,
                          markerSettings: const MarkerSettings(isVisible: true),
                        ),
                      ] else ...[
                        LineSeries<_DstStats, String>(
                          name: 'Acc L/R',
                          dataSource: allRows
                              .where((s) => s.accuracyX != null)
                              .toList(),
                          xValueMapper: (s, _) => s.dst,
                          yValueMapper: (s, _) =>
                              double.parse(s.accuracyX!.toStringAsFixed(1)),
                          color: accuracyColor,
                          markerSettings: const MarkerSettings(isVisible: true),
                        ),
                        LineSeries<_DstStats, String>(
                          name: 'Acc H/L',
                          dataSource: allRows
                              .where((s) => s.accuracyY != null)
                              .toList(),
                          xValueMapper: (s, _) => s.dst,
                          yValueMapper: (s, _) =>
                              double.parse(s.accuracyY!.toStringAsFixed(1)),
                          color: accuracyColor,
                          dashArray: const <double>[6, 4],
                          markerSettings: const MarkerSettings(isVisible: true),
                        ),
                        LineSeries<_DstStats, String>(
                          name: 'Prec L/R',
                          dataSource: allRows
                              .where((s) => s.precisionX != null)
                              .toList(),
                          xValueMapper: (s, _) => s.dst,
                          yValueMapper: (s, _) =>
                              double.parse(s.precisionX!.toStringAsFixed(1)),
                          color: precisionColor,
                          markerSettings: const MarkerSettings(isVisible: true),
                        ),
                        LineSeries<_DstStats, String>(
                          name: 'Prec H/L',
                          dataSource: allRows
                              .where((s) => s.precisionY != null)
                              .toList(),
                          xValueMapper: (s, _) => s.dst,
                          yValueMapper: (s, _) =>
                              double.parse(s.precisionY!.toStringAsFixed(1)),
                          color: precisionColor,
                          dashArray: const <double>[6, 4],
                          markerSettings: const MarkerSettings(isVisible: true),
                        ),
                      ],
                    ],
                  ),
                );
              },
            ),
          const VerticalGap.small(),
        ],
      ),
    );
  }

  // ── Hitpoint drift vs Distance ────────────────────────────────────────────

  List<_DriftStats> _buildDriftRows(
    List<Map<String, dynamic>> data,
    List<String?> dstList,
  ) {
    final dsts =
        data
            .map((p) => _dstLabel(p['dst'], dstList))
            .where((d) => d.isNotEmpty)
            .toSet()
            .toList()
          ..sort((a, b) => dstList.indexOf(a).compareTo(dstList.indexOf(b)));

    final rows = <_DriftStats>[];
    for (final dst in dsts) {
      final putts = data
          .where(
            (p) =>
                _dstLabel(p['dst'], dstList) == dst &&
                p['x'] != null &&
                p['y'] != null,
          )
          .toList();
      if (putts.isEmpty) continue;
      final meanX =
          putts.fold<double>(0.0, (s, p) => s + (p['x'] as num).toDouble()) /
          putts.length;
      final meanY =
          putts.fold<double>(0.0, (s, p) => s + (p['y'] as num).toDouble()) /
          putts.length;
      rows.add(
        _DriftStats(dst: dst, meanX: meanX, meanY: meanY, n: putts.length),
      );
    }
    return rows;
  }

  Widget _buildDriftCard(BuildContext context) {
    final dstList = _resolveDstList();
    final circleData = _circleFiltered(_periodFiltered(), _driftCircle);
    final showHitMiss = _driftHitFilter == 1;
    final leftRightColor = context.appColors.info;
    final highLowColor = context.appColors.error;
    final guideColor = context.appColors.textMuted;

    final hitRows = showHitMiss
        ? _buildDriftRows(_hitFilter(circleData, 1), dstList)
        : <_DriftStats>[];
    final missRows = showHitMiss
        ? _buildDriftRows(_hitFilter(circleData, 2), dstList)
        : <_DriftStats>[];
    final allRows = showHitMiss
        ? <_DriftStats>[]
        : _buildDriftRows(circleData, dstList);

    final isEmpty = showHitMiss
        ? (hitRows.isEmpty && missRows.isEmpty)
        : allRows.isEmpty;

    final plotBands = [
      PlotBand(
        start: _basketZoneTop,
        end: _basketZoneTop,
        borderColor: guideColor,
        borderWidth: 1,
        dashArray: const <double>[4, 4],
      ),
      PlotBand(
        start: _basketZoneBottom,
        end: _basketZoneBottom,
        borderColor: guideColor,
        borderWidth: 1,
        dashArray: const <double>[4, 4],
      ),
    ];

    return Card(
      elevation: 0,
      child: ExpansionTile(
        title: AppText.body('Hitpoint drift', fontWeight: FontWeight.bold),
        initiallyExpanded: false,
        iconColor: context.appColors.textPrimary,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Column(
              children: [
                if (_hasC1 && _hasC2)
                  _compactToggle(
                    isSelected: [
                      _driftCircle == 0,
                      _driftCircle == 1,
                      _driftCircle == 2,
                    ],
                    onPressed: (i) => setState(() => _driftCircle = i),
                    labels: const ['C1', 'C2', 'All'],
                  ),
                _compactToggle(
                  isSelected: [_driftHitFilter == 0, _driftHitFilter == 1],
                  onPressed: (i) => setState(() => _driftHitFilter = i),
                  labels: const ['All', 'Hit/Miss'],
                ),
              ],
            ),
          ),
          if (isEmpty)
            Padding(
              padding: EdgeInsets.symmetric(
                vertical: context.appSpacing.verticalXl,
              ),
              child: Center(
                child: AppText.bodySmall(
                  'No data',
                  color: context.appColors.textMuted,
                ),
              ),
            )
          else ...[
            SizedBox(
              height: 220,
              child: SfCartesianChart(
                enableAxisAnimation: false,
                primaryXAxis: const CategoryAxis(),
                primaryYAxis: NumericAxis(
                  minimum: _driftYMin,
                  maximum: _driftYMax,
                  interval: 0.1,
                  labelStyle: context.appText.label.copyWith(fontSize: 0),
                  plotBands: [
                    ...plotBands,
                    PlotBand(
                      start: _basketZoneTop,
                      end: _basketZoneTop,
                      text: 'Top / Left',
                      verticalTextAlignment: TextAnchor.end,
                      horizontalTextAlignment: TextAnchor.start,
                      textStyle: context.appText.label.copyWith(
                        fontSize: 10,
                        color: guideColor,
                      ),
                    ),
                    PlotBand(
                      start: _basketZoneBottom,
                      end: _basketZoneBottom,
                      text: 'Bottom / Right',
                      verticalTextAlignment: TextAnchor.start,
                      horizontalTextAlignment: TextAnchor.start,
                      textStyle: context.appText.label.copyWith(
                        fontSize: 10,
                        color: guideColor,
                      ),
                    ),
                  ],
                ),
                tooltipBehavior: TooltipBehavior(enable: true),
                legend: const Legend(
                  isVisible: true,
                  position: LegendPosition.bottom,
                ),
                series: <CartesianSeries>[
                  if (!showHitMiss) ...[
                    LineSeries<_DriftStats, String>(
                      name: 'Left ↔ Right',
                      dataSource: allRows,
                      xValueMapper: (s, _) => s.dst,
                      yValueMapper: (s, _) => double.parse(
                        (1 - s.meanX + _xNormShift).toStringAsFixed(3),
                      ),
                      color: leftRightColor,
                      markerSettings: const MarkerSettings(isVisible: true),
                    ),
                    LineSeries<_DriftStats, String>(
                      name: 'High ↔ Low',
                      dataSource: allRows,
                      xValueMapper: (s, _) => s.dst,
                      yValueMapper: (s, _) =>
                          double.parse((1 - s.meanY).toStringAsFixed(3)),
                      color: highLowColor,
                      markerSettings: const MarkerSettings(isVisible: true),
                    ),
                  ] else ...[
                    LineSeries<_DriftStats, String>(
                      name: 'L↔R (Hit)',
                      dataSource: hitRows,
                      xValueMapper: (s, _) => s.dst,
                      yValueMapper: (s, _) => double.parse(
                        (1 - s.meanX + _xNormShift).toStringAsFixed(3),
                      ),
                      color: leftRightColor,
                      markerSettings: const MarkerSettings(isVisible: true),
                    ),
                    LineSeries<_DriftStats, String>(
                      name: 'L↔R (Miss)',
                      dataSource: missRows,
                      xValueMapper: (s, _) => s.dst,
                      yValueMapper: (s, _) => double.parse(
                        (1 - s.meanX + _xNormShift).toStringAsFixed(3),
                      ),
                      color: leftRightColor,
                      dashArray: const <double>[6, 4],
                      markerSettings: const MarkerSettings(isVisible: true),
                    ),
                    LineSeries<_DriftStats, String>(
                      name: 'H↔L (Hit)',
                      dataSource: hitRows,
                      xValueMapper: (s, _) => s.dst,
                      yValueMapper: (s, _) =>
                          double.parse((1 - s.meanY).toStringAsFixed(3)),
                      color: highLowColor,
                      markerSettings: const MarkerSettings(isVisible: true),
                    ),
                    LineSeries<_DriftStats, String>(
                      name: 'H↔L (Miss)',
                      dataSource: missRows,
                      xValueMapper: (s, _) => s.dst,
                      yValueMapper: (s, _) =>
                          double.parse((1 - s.meanY).toStringAsFixed(3)),
                      color: highLowColor,
                      dashArray: const <double>[6, 4],
                      markerSettings: const MarkerSettings(isVisible: true),
                    ),
                  ],
                ],
              ),
            ),
          ],
          const VerticalGap.small(),
        ],
      ),
    );
  }

  // ── Shared helpers ────────────────────────────────────────────────────────

  Widget _compactToggle({
    required List<bool> isSelected,
    required void Function(int) onPressed,
    required List<String> labels,
  }) {
    return ToggleButtons(
      isSelected: isSelected,
      onPressed: onPressed,
      constraints: const BoxConstraints(minHeight: 28, minWidth: 52),
      textStyle: context.appText.label,
      children: labels.map((label) => AppText.label(label)).toList(),
    );
  }

  // Renders distance chips in rows of 6, all equal width, aligned across lines.
  Widget _buildChipGrid(List<String> dsts, List<String> dstList) {
    const perRow = 6;
    final rows = <Widget>[];
    for (int i = 0; i < dsts.length; i += perRow) {
      final rowDsts = dsts.sublist(i, (i + perRow).clamp(0, dsts.length));
      rows.add(
        Row(
          children: [
            ...rowDsts.map(
              (d) => Expanded(child: _dstChip(d, _isDstInRange(d, dstList))),
            ),
            // Spacers to keep equal column widths on short rows
            ...List.generate(
              perRow - rowDsts.length,
              (_) => const Expanded(child: SizedBox()),
            ),
          ],
        ),
      );
      if (i + perRow < dsts.length) rows.add(const VerticalGap.tiny());
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: rows);
  }

  Widget _dstChip(String label, bool inRange) {
    return FilterChip(
      label: Center(child: AppText.label(label)),
      selected: inRange,
      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
      visualDensity: VisualDensity.compact,
      labelPadding: EdgeInsets.zero,
      onSelected: (_) => _onDstChipTap(label),
    );
  }

  Widget _statBox(String label, String value) {
    return Expanded(
      child: Column(
        children: [
          AppText.body(value, fontWeight: FontWeight.bold),
          AppText.label(label),
        ],
      ),
    );
  }

  Widget _toggleButton({
    required String label,
    required IconData icon,
    required VoidCallback onPressed,
    bool active = false,
  }) {
    return AppButton.text(
      onPressed: onPressed,
      icon: icon,
      label: label,
      size: AppButtonSize.compact,
    );
  }
}

// ── Drift chart constants ─────────────────────────────────────────────────────
// Scoring zone: x cols 4–8, y rows 2–6, in a 13×13 grid.
// After reversal (1 - value) the Y zone spans [6/13, 11/13].
// X is normalized with +2/13 shift so its zone also spans [6/13, 11/13],
// making left edge == top edge and right edge == bottom edge.
const double _basketZoneTop = 11 / 13; // left edge / top edge of scoring zone
const double _basketZoneBottom =
    6 / 13; // right edge / bottom edge of scoring zone
const double _xNormShift = 2 / 13; // shift applied to reversed X
const double _driftBuffer = 0.07;
const double _driftYMin = _basketZoneBottom - _driftBuffer;
const double _driftYMax = _basketZoneTop + _driftBuffer;

// ── Data holders ──────────────────────────────────────────────────────────────

class _DstStats {
  final String dst;
  final double hitPct;
  final double? accuracy;
  final double? precision;
  final double? accuracyX;
  final double? accuracyY;
  final double? precisionX;
  final double? precisionY;
  _DstStats({
    required this.dst,
    required this.hitPct,
    this.accuracy,
    this.precision,
    this.accuracyX,
    this.accuracyY,
    this.precisionX,
    this.precisionY,
  });
}

class _DriftStats {
  final String dst;
  final double meanX;
  final double meanY;
  final int n;
  _DriftStats({
    required this.dst,
    required this.meanX,
    required this.meanY,
    required this.n,
  });
}
