import 'package:dgputt/components/games/share/recap_parts.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/models/year_recap.dart';
import 'package:dgputt/screens/recap/widgets/year_recap_parts.dart';
import 'package:dgputt/utils/recap_format.dart';
import 'package:material_ui/material_ui.dart';

/// The C1 scores and the 90% distance, as far as there are putts for them.
class YearRecapCirclePage extends StatelessWidget {
  const YearRecapCirclePage({super.key, required this.year, required this.dst});

  final YearRecap year;

  /// Distance labels in the player's unit.
  final List<String> dst;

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
        if (year.c1x case final c1x?)
          _score('C1X, ${dst[0]} to ${dst[6]}', c1x, isLarge: true),
        YearRecapStatRow(
          stats: [
            if (year.c1Core case final core?)
              _score('C1 core, ${dst[1]} to ${dst[3]}', core),
            if (year.c1Edge case final edge?)
              _score('C1 edge, ${dst[4]} to ${dst[6]}', edge),
          ],
        ),
        if (ninetyPct != null) ...[
          YearRecapStat(
            value: ninetyPct.label,
            label: '90% distance',
            isLarge: true,
            change: change == null
                ? null
                : RecapChange(change, isDrop: ninetyPct.delta! < 0),
          ),
          AppText.body(
            'You hit 9 out of 10 putts from ${ninetyPct.label}',
            textAlign: TextAlign.center,
          ),
        ],
      ],
    );
  }

  Widget _score(String label, YearRecapScore score, {bool isLarge = false}) =>
      YearRecapStat(
        value: '${score.pct.round()}%',
        label: label,
        isLarge: isLarge,
        change: RecapChange.forHitPct(score.delta?.toDouble()),
      );
}
