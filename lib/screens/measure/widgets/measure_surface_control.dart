import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/horizontal_gap.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/screens/measure/widgets/measure_overlay_card.dart';
import 'package:material_ui/material_ui.dart';

/// Field-test readout for ground sampling: a compact chip showing how much
/// of what the phone tried to read it could actually use, expanding into the
/// raw counts and a short explanation of the bright/dim ring styles.
///
/// The rejection rate is the diagnostic that matters here - a high one means
/// the runtime is looking at ground it cannot resolve, which is exactly what
/// the field tests are meant to characterise.
class MeasureSurfaceControl extends StatelessWidget {
  const MeasureSurfaceControl({
    super.key,
    required this.measuredCells,
    required this.sampleAttempts,
    required this.sampleHits,
    required this.rejectionRate,
    required this.planeHitsSeen,
    required this.depthHitsSeen,
    required this.pointHitsSeen,
    required this.groundDrift,
    required this.expanded,
    required this.onToggle,
  });

  final int measuredCells;
  final int sampleAttempts;
  final int sampleHits;
  final double rejectionRate;
  final int planeHitsSeen;
  final int depthHitsSeen;
  final int pointHitsSeen;
  final double groundDrift;
  final bool expanded;
  final VoidCallback onToggle;

  /// Warn once the runtime is failing to read more of the ground than it
  /// manages to read.
  static const double _highRejectionRate = 0.5;

  /// Drift past which the marks have visibly parted from the ground.
  static const double _highGroundDriftMeters = 0.15;

  @override
  Widget build(BuildContext context) {
    // Field-test build: the card sits over a bright daylight camera feed, so
    // every line is black for legibility rather than themed. Warning states
    // carry their emphasis in weight instead of colour.
    const text = Colors.black;
    final rejectedPercent = (rejectionRate * 100).round();
    final headline = sampleAttempts == 0
        ? 'No samples yet'
        : '$rejectedPercent% of reads rejected';
    return MeasureOverlayCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          InkWell(
            onTap: onToggle,
            child: Row(
              children: [
                const Icon(Icons.terrain, color: text),
                const HorizontalGap.small(),
                AppText.bodySmall(
                  headline,
                  context: context,
                  fontWeight:
                      sampleAttempts > 0 && rejectionRate >= _highRejectionRate
                      ? FontWeight.w900
                      : FontWeight.w600,
                  color: text,
                ),
                const Spacer(),
                Icon(
                  expanded ? Icons.expand_less : Icons.expand_more,
                  color: text,
                ),
              ],
            ),
          ),
          if (expanded) ...[
            const VerticalGap.small(),
            AppText.bodySmall(
              '$sampleHits of $sampleAttempts reads used · '
              '$measuredCells ${measuredCells == 1 ? 'cell' : 'cells'} '
              'measured',
              context: context,
              color: text,
            ),
            const VerticalGap.small(),
            AppText.bodySmall(
              'seen - plane $planeHitsSeen · depth $depthHitsSeen · '
              'point $pointHitsSeen',
              context: context,
              color: text,
              fontWeight: depthHitsSeen == 0 && pointHitsSeen == 0
                  ? FontWeight.w900
                  : null,
            ),
            const VerticalGap.small(),
            AppText.bodySmall(
              'ground drift ${(groundDrift * 100).round()} cm',
              context: context,
              color: text,
              fontWeight: groundDrift.abs() >= _highGroundDriftMeters
                  ? FontWeight.w900
                  : null,
            ),
            const VerticalGap.small(),
            AppText.bodySmall(
              'Dim ring sections are estimates - walk that way to settle '
              'them.',
              context: context,
              color: text,
            ),
          ],
        ],
      ),
    );
  }
}
