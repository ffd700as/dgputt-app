import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/horizontal_gap.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/models/experiment.dart';
import 'package:dgputt/screens/putting_lab/widgets/lab_option.dart';
import 'package:dgputt/screens/putting_lab/widgets/lab_widgets.dart';
import 'package:dgputt/screens/putting_lab/widgets/putting_lab_app_bar.dart';
import 'package:material_ui/material_ui.dart';

/// Picks how the two options take turns. Pops with the choice.
class OrderScreen extends StatelessWidget {
  const OrderScreen({super.key, required this.selected});

  final LabOrder selected;

  static const List<(String, List<LabOrder>)> _groups = [
    (
      'By set',
      [LabOrder.balancedSets, LabOrder.alternatingSets, LabOrder.randomSets],
    ),
    ('By putt', [LabOrder.alternatingPutts, LabOrder.randomPutts]),
    ('One at a time', [LabOrder.oneAtATime]),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const PuttingLabAppBar(title: 'order'),
      body: SafeArea(
        child: LabPage(
          children: [
            for (final (String heading, List<LabOrder> orders) in _groups) ...[
              AppText.heading2(heading),
              const VerticalGap.small(),
              for (final LabOrder order in orders)
                Padding(
                  padding: EdgeInsets.only(
                    bottom: context.appSpacing.verticalSm,
                  ),
                  child: _row(context, order),
                ),
              const VerticalGap.small(),
            ],
          ],
        ),
      ),
    );
  }

  Widget _row(BuildContext context, LabOrder order) => Semantics(
    button: true,
    selected: order == selected,
    child: DecoratedBox(
      position: DecorationPosition.foreground,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(context.appDimensions.radiusCard),
        border: order == selected
            ? Border.all(color: context.appColors.ctaPrimary, width: 2)
            : null,
      ),
      child: LabCard(
        onTap: () => Navigator.pop(context, order),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  AppText.body(order.label, fontWeight: FontWeight.bold),
                  AppText.bodySmall(order.description),
                ],
              ),
            ),
            const HorizontalGap.small(),
            LabPattern(order.example),
          ],
        ),
      ),
    ),
  );
}
