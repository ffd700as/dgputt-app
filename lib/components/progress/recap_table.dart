import 'package:dgputt/components/games/share/recap_parts.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/models/recap.dart';
import 'package:dgputt/utils/recap_format.dart';
import 'package:material_ui/material_ui.dart';

/// A recap's distance breakdown in the app's own typography, so it scales with
/// the reader's text-size setting - where the share card's table is fixed px.
class RecapTable extends StatelessWidget {
  const RecapTable({super.key, required this.recap});

  final Recap recap;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final comparison = recap.comparisonLabel;
    return Column(
      children: [
        RecapTableRow(
          distance: AppText.label('DISTANCE'),
          putts: AppText.label('PUTTS', textAlign: TextAlign.right),
          hitPct: AppText.label('HIT %', textAlign: TextAlign.right),
          // The narrowest column: shrink rather than wrap.
          delta: comparison == null
              ? null
              : FittedBox(
                  fit: BoxFit.scaleDown,
                  child: AppText.label(comparison),
                ),
        ),
        Divider(color: colors.surfaceMutedStrong),
        for (final row in recap.rows) ...[
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: RecapTableRow(
              distance: AppText.body(row.distance, fontWeight: FontWeight.bold),
              putts: AppText.body(
                recap.countText(row.putts),
                textAlign: TextAlign.right,
                fontWeight: FontWeight.bold,
              ),
              hitPct: AppText.body(
                '${row.hitPct.round()}%',
                textAlign: TextAlign.right,
                fontWeight: FontWeight.bold,
              ),
              delta: row.hitPctDelta == null
                  ? null
                  : FittedBox(
                      fit: BoxFit.scaleDown,
                      child: RecapChange.forHitPct(row.hitPctDelta),
                    ),
            ),
          ),
          if (row != recap.rows.last)
            Divider(height: 1, color: colors.surfaceMuted),
        ],
      ],
    );
  }
}
