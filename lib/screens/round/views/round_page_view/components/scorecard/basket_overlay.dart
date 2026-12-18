import 'package:dgputt/models/round/basket_point.dart';
import 'package:material_ui/material_ui.dart';

import '../basket_grid.dart';

import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';

class BasketOverlay extends StatelessWidget {
  final List<BasketPoint> hits;
  final List<BasketPoint> misses;
  final List<Offset> hitOffsets;
  final List<Offset> missOffsets;
  final bool showGrid;
  final bool grouped;
  final bool showAverage;
  final Offset? aimPoint;
  final bool showAimPoint;
  final int gridCols;
  final int gridRows;

  const BasketOverlay({
    super.key,
    this.hits = const [],
    this.misses = const [],
    this.hitOffsets = const [],
    this.missOffsets = const [],
    this.showGrid = false,
    this.grouped = true,
    this.showAverage = false,
    this.aimPoint,
    this.showAimPoint = false,
    int? gridCols,
    int? gridRows,
  }) : gridCols = gridCols ?? BasketX.values.length,
       gridRows = gridRows ?? BasketY.values.length;

  Offset _cellCenter(String key) {
    final parts = key.split(':');
    final col = int.parse(parts[0]);
    final row = int.parse(parts[1]);
    final dx = (col + 0.5) / gridCols;
    final dy = (row + 0.5) / gridRows;
    return Offset(dx, dy);
  }

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: 1,
      child: LayoutBuilder(
        builder: (ctx, constraints) {
          final w = constraints.maxWidth;
          final h = constraints.maxHeight;

          final Map<String, int> hitCounts = {};
          final Map<String, int> missCounts = {};
          final List<Offset> groupedHits = hitOffsets.isNotEmpty
              ? hitOffsets
              : hits.map(_offsetFor).toList();
          final List<Offset> groupedMisses = missOffsets.isNotEmpty
              ? missOffsets
              : misses.map(_offsetFor).toList();

          final totalDots = groupedHits.length + groupedMisses.length;
          final dotR = totalDots <= 18
              ? 8.0
              : totalDots <= 50
              ? 6.0
              : 4.0;

          final List<Offset> allOffsets = [...groupedHits, ...groupedMisses];
          Offset? avgOffset;
          if (allOffsets.isNotEmpty) {
            final dx =
                allOffsets.map((o) => o.dx).reduce((a, b) => a + b) /
                allOffsets.length;
            final dy =
                allOffsets.map((o) => o.dy).reduce((a, b) => a + b) /
                allOffsets.length;
            avgOffset = Offset(dx, dy);
          }
          if (grouped) {
            for (final off in groupedHits) {
              final col = (off.dx * gridCols).clamp(0, gridCols - 1).floor();
              final row = (off.dy * gridRows).clamp(0, gridRows - 1).floor();
              final key = '$col:$row';
              hitCounts[key] = (hitCounts[key] ?? 0) + 1;
            }
            for (final off in groupedMisses) {
              final col = (off.dx * gridCols).clamp(0, gridCols - 1).floor();
              final row = (off.dy * gridRows).clamp(0, gridRows - 1).floor();
              final key = '$col:$row';
              missCounts[key] = (missCounts[key] ?? 0) + 1;
            }
          }

          return Stack(
            children: [
              // 1) base image
              Image.asset(
                'assets/images/basket.png',
                width: w,
                height: h,
                fit: BoxFit.cover,
              ),
              if (showGrid) BasketGrid(cols: gridCols, rows: gridRows),

              if (grouped) ...[
                // 2) hits
                for (final entry in hitCounts.entries)
                  Positioned(
                    left: _cellCenter(entry.key).dx * w - 12,
                    top: _cellCenter(entry.key).dy * h - 12,
                    child: CircleAvatar(
                      radius: 12,
                      backgroundColor: context.appColors.success,
                      child: AppText.bodySmall(
                        '${entry.value}',
                        fontWeight: FontWeight.bold,
                        color: context.appColors.onSecondary,
                      ),
                    ),
                  ),

                // 3) misses
                for (final entry in missCounts.entries)
                  Positioned(
                    left: _cellCenter(entry.key).dx * w - 12,
                    top: _cellCenter(entry.key).dy * h - 12,
                    child: CircleAvatar(
                      radius: 12,
                      backgroundColor: context.appColors.errorMuted,
                      child: AppText.bodySmall(
                        '${entry.value}',
                        fontWeight: FontWeight.bold,
                        color: context.appColors.onSecondary,
                      ),
                    ),
                  ),
              ] else ...[
                // Individual hit dots
                for (final off
                    in (hitOffsets.isNotEmpty
                        ? hitOffsets
                        : hits.map(_offsetFor)))
                  Positioned(
                    left: off.dx * w - dotR,
                    top: off.dy * h - dotR,
                    child: Container(
                      width: dotR * 2,
                      height: dotR * 2,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: context.appColors.success.withValues(alpha: 0.7),
                      ),
                    ),
                  ),

                // Individual miss dots
                for (final off
                    in (missOffsets.isNotEmpty
                        ? missOffsets
                        : misses.map(_offsetFor)))
                  Positioned(
                    left: off.dx * w - dotR,
                    top: off.dy * h - dotR,
                    child: Container(
                      width: dotR * 2,
                      height: dotR * 2,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: context.appColors.error.withValues(alpha: 0.7),
                      ),
                    ),
                  ),
              ],
              if (showAverage && avgOffset != null)
                Positioned(
                  left: avgOffset.dx * w - 18,
                  top: avgOffset.dy * h - 18,
                  child: Icon(
                    Icons.adjust,
                    color: context.appColors.textPrimary,
                    size: 36,
                  ),
                ),
              if (showAimPoint && aimPoint != null)
                Positioned(
                  left: aimPoint!.dx * w - 18,
                  top: aimPoint!.dy * h - 18,
                  child: Icon(
                    Icons.center_focus_strong,
                    color: context.appColors.textPrimary,
                    size: 36,
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

Offset _offsetFor(BasketPoint p) {
  final dx = (p.x.index + 0.5) / BasketX.values.length;
  final dy = (p.y.index + 0.5) / BasketY.values.length;
  return Offset(dx, dy);
}
