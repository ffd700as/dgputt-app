import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/round/round.dart';
import '../providers/aim_point_provider.dart';
import '../screens/round/views/round_page_view/components/scorecard/basket_overlay.dart';
import '../utils/shot_stats.dart';

import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';

class HitsMissesCard extends StatefulWidget {
  final List<RoundPutt> putts;
  final Offset? aimPoint;
  const HitsMissesCard({super.key, required this.putts, this.aimPoint});

  @override
  State<HitsMissesCard> createState() => _HitsMissesCardState();
}

class _HitsMissesCardState extends State<HitsMissesCard> {
  bool showGrid = false;
  bool showAverage = false;
  bool showAim = true;
  bool grouped = true;
  int circleOption = 0; // 0 = All, 1 = C1, 2 = C2
  int coreEdgeOption = 0; // 0 = All, 1 = Core, 2 = Edge

  Iterable<RoundPutt> _filteredPutts() {
    Iterable<RoundPutt> putts = widget.putts;
    if (circleOption == 1) {
      putts = putts.where((p) => p.dstIndex >= 0 && p.dstIndex <= 4);
      if (coreEdgeOption == 1) {
        putts = putts.where((p) => p.dstIndex == 2 || p.dstIndex == 3);
      } else if (coreEdgeOption == 2) {
        putts = putts.where((p) => p.dstIndex == 4);
      }
    } else if (circleOption == 2) {
      putts = putts.where((p) => p.dstIndex == 5 || p.dstIndex == 6);
      if (coreEdgeOption == 1) {
        putts = putts.where((p) => p.dstIndex == 5);
      } else if (coreEdgeOption == 2) {
        putts = putts.where((p) => p.dstIndex == 6);
      }
    }
    return putts;
  }

  @override
  Widget build(BuildContext context) {
    final aimProvider = Provider.of<AimPointProvider>(context);
    final aim = widget.aimPoint ?? aimProvider.aimPoint;
    final shots = _filteredPutts()
        .where(
          (p) =>
              (p.hitX != null && p.hitY != null) ||
              (p.missX != null && p.missY != null),
        )
        .map((p) => Shot(p.hitX ?? p.missX!, p.hitY ?? p.missY!))
        .toList();
    double accuracy = 0.0;
    double precision = 0.0;
    if (aim != null && shots.isNotEmpty) {
      accuracy = ShotStats.accuracyScore(shots, aim, 0.33);
      precision = ShotStats.precisionScore(shots, 0.33);
    }

    return Card(
      elevation: 0,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 8.0),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                AppText.body('Hits and Misses', fontWeight: FontWeight.bold),
                IconButton(
                  icon: Icon(
                    Icons.grid_on,
                    color: showGrid
                        ? context.appColors.secondary
                        : context.appColors.textPrimary,
                  ),
                  onPressed: () => setState(() => showGrid = !showGrid),
                ),
              ],
            ),
          ),
          SizedBox(
            height: 30,
            child: ToggleButtons(
              isSelected: [
                circleOption == 0,
                circleOption == 1,
                circleOption == 2,
              ],
              onPressed: (int idx) => setState(() => circleOption = idx),
              children: const [Text('All'), Text('C1'), Text('C2')],
            ),
          ),
          SizedBox(
            height: 30,
            child: IgnorePointer(
              ignoring: circleOption == 0,
              child: Opacity(
                opacity: circleOption == 0 ? 0.5 : 1.0,
                child: ToggleButtons(
                  isSelected: [
                    coreEdgeOption == 0,
                    coreEdgeOption == 1,
                    coreEdgeOption == 2,
                  ],
                  onPressed: (int idx) {
                    if (circleOption != 0) {
                      setState(() => coreEdgeOption = idx);
                    }
                  },
                  children: const [Text('All'), Text('Core'), Text('Edge')],
                ),
              ),
            ),
          ),
          SizedBox(
            height: 30,
            child: ToggleButtons(
              isSelected: [grouped, !grouped],
              onPressed: (int idx) => setState(() => grouped = idx == 0),
              children: const [Text('Grouped'), Text('Actual')],
            ),
          ),
          SizedBox(
            height: 280,
            child: BasketOverlay(
              hits: _filteredPutts()
                  .where((p) => p.hitPoint != null)
                  .map((p) => p.hitPoint!)
                  .toList(),
              misses: _filteredPutts()
                  .where((p) => p.missPoint != null)
                  .map((p) => p.missPoint!)
                  .toList(),
              hitOffsets: _filteredPutts()
                  .where((p) => p.hitX != null && p.hitY != null)
                  .map((p) => Offset(p.hitX!, p.hitY!))
                  .toList(),
              missOffsets: _filteredPutts()
                  .where((p) => p.missX != null && p.missY != null)
                  .map((p) => Offset(p.missX!, p.missY!))
                  .toList(),
              showGrid: showGrid,
              showAverage: showAverage,
              grouped: grouped,
              aimPoint: aim,
              showAimPoint: showAim,
            ),
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              TextButton.icon(
                onPressed: () => setState(() => showAverage = !showAverage),
                icon: Icon(
                  showAverage ? Icons.adjust : Icons.adjust_outlined,
                  color: showAverage
                      ? context.appColors.secondary
                      : context.appColors.textPrimary,
                ),
                label: Text(
                  showAverage ? 'Hide Average' : 'Show Average',
                  style: context.appText.bodySmall
                      .copyWith(fontWeight: FontWeight.bold)
                      .copyWith(
                        color: showAverage
                            ? context.appColors.secondary
                            : context.appColors.textPrimary,
                        fontSize: 12,
                      ),
                ),
              ),
              TextButton.icon(
                onPressed: () => setState(() => showAim = !showAim),
                icon: Icon(
                  Icons.center_focus_strong,
                  color: showAim
                      ? context.appColors.secondary
                      : context.appColors.textPrimary,
                ),
                label: Text(
                  showAim ? 'Hide Aim Point' : 'Show Aim Point',
                  style: context.appText.bodySmall
                      .copyWith(fontWeight: FontWeight.bold)
                      .copyWith(
                        color: showAim
                            ? context.appColors.secondary
                            : context.appColors.textPrimary,
                        fontSize: 12,
                      ),
                ),
              ),
            ],
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              _statBox(
                'ACCURACY',
                '${accuracy.toStringAsFixed(0)}%',
                () => _showAccuracyInfo(context),
                0.1,
              ),
              _statBox(
                'PRECISION',
                '${precision.toStringAsFixed(0)}%',
                () => _showPrecisionInfo(context),
                0.1,
              ),
            ],
          ),
          const VerticalGap.small(),
        ],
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

  void _showAccuracyInfo(BuildContext context) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: AppText.body('Accuracy', context: context),
        content: AppText.body(
          'Accuracy measures the distance from your average hit to the aim point.\n'
          'Accuracy = (1 - distance/0.33) * 100',
          context: context,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: AppText.body('Close', fontWeight: FontWeight.bold),
          ),
        ],
      ),
    );
  }

  void _showPrecisionInfo(BuildContext context) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: AppText.body('Precision', context: context),
        content: AppText.body(
          'Precision shows how tightly your putts cluster around the group mean.\n'
          'Precision = (1 - mean distance/0.33) * 100',
          context: context,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: AppText.body('Close', fontWeight: FontWeight.bold),
          ),
        ],
      ),
    );
  }
}
