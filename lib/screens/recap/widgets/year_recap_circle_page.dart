import 'package:dgputt/components/games/share/recap_parts.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/horizontal_gap.dart';
import 'package:dgputt/models/year_recap.dart';
import 'package:dgputt/screens/recap/widgets/year_recap_parts.dart';
import 'package:dgputt/screens/recap/widgets/year_recap_target.dart';
import 'package:dgputt/utils/recap_format.dart';
import 'package:material_ui/material_ui.dart';

/// The C1 scores and the 90% distance, as far as there are putts for them.
class YearRecapCirclePage extends StatelessWidget {
  const YearRecapCirclePage({super.key, required this.year});

  final YearRecap year;

  /// Whether there is anything to put on the page.
  static bool hasContent(YearRecap year) =>
      year.c1Core != null || year.c1Edge != null;

  @override
  Widget build(BuildContext context) {
    final ninetyPct = year.ninetyPctDistance;
    final change = ninetyPct?.deltaLabel;
    return YearRecapPage(
      title: 'Your circle 1',
      children: [
        YearRecapPanel(child: YearRecapTarget(year: year)),
        YearRecapStatRow(
          stats: [
            if (year.c1x case final c1x?) _score('C1X', c1x),
            if (year.c1Core case final core?) _score('C1 core', core),
            if (year.c1Edge case final edge?) _score('C1 edge', edge),
          ],
        ),
        if (ninetyPct != null)
          YearRecapPanel(
            child: Row(
              children: [
                const _Dots(),
                const HorizontalGap.small(),
                Expanded(child: AppText.body('90% distance')),
                AppText.heading2(ninetyPct.label, fontWeight: FontWeight.bold),
                if (change != null) ...[
                  const HorizontalGap.small(),
                  RecapChange(change, isDrop: ninetyPct.delta! < 0),
                ],
              ],
            ),
          ),
      ],
    );
  }

  Widget _score(String label, YearRecapScore score) => YearRecapStat(
    value: '${score.pct.round()}%',
    label: label,
    change: RecapChange.forHitPct(score.delta?.toDouble()),
  );
}

/// The target's dotted ring, for its legend.
class _Dots extends StatelessWidget {
  const _Dots();

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      for (var i = 0; i < 4; i++)
        Container(
          width: YearRecapTarget.dotSize,
          height: YearRecapTarget.dotSize,
          margin: const EdgeInsets.only(right: 4.5),
          decoration: BoxDecoration(
            color: context.appColors.textPrimary,
            shape: BoxShape.circle,
          ),
        ),
    ],
  );
}
