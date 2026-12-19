import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/horizontal_gap.dart';
import 'package:dgputt/screens/measure/widgets/measure_overlay_card.dart';
import 'package:dgputt/services/measure_geometry.dart';
import 'package:material_ui/material_ui.dart';

/// Live readout of the line-of-sight distance from the base of the basket
/// to the marked ground point straight below the phone - tells the user
/// how far out they currently are. Cuttable: no tap, no logging, purely a
/// live number.
class MeasureDistanceReadout extends StatelessWidget {
  const MeasureDistanceReadout({
    super.key,
    required this.meters,
    required this.useMeters,
  });

  final double meters;
  final bool useMeters;

  @override
  Widget build(BuildContext context) {
    final parts = MeasureGeometry.formatLiveDistance(
      meters,
      useMeters: useMeters,
    ).split(' ');
    return MeasureOverlayCard(
      fullWidth: false,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.baseline,
        textBaseline: TextBaseline.alphabetic,
        children: [
          AppText.heading2(parts.first, context: context),
          const HorizontalGap.tiny(),
          AppText.label(parts.last, context: context),
        ],
      ),
    );
  }
}
