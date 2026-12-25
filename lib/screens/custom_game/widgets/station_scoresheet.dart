import 'package:dgputt/components/games/scoresheet.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:material_ui/material_ui.dart';

/// Hits per station while playing: the stations done, the one being putted
/// at, and the ones left. Scrolls when a game has many stations.
class StationScoresheet extends StatelessWidget {
  const StationScoresheet({
    super.key,
    required this.distances,
    required this.hits,
  });

  /// Distance label of every station.
  final List<String> distances;

  /// Hits at the stations played so far.
  final List<int> hits;

  static const double _cell = 48;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final gap = context.appSpacing.verticalSm;
    return SingleChildScrollView(
      padding: context.appDimensions.paddingPage,
      child: Center(
        child: Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (int i = 0; i < distances.length; i++)
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  AppText.bodySmall(distances[i], fontWeight: FontWeight.w600),
                  const VerticalGap.tiny(),
                  ScoresheetCell(
                    width: _cell,
                    height: _cell,
                    score: i < hits.length ? '${hits[i]}' : '-',
                    color: i < hits.length
                        ? colors.success.withValues(alpha: 0.15)
                        : i == hits.length
                        ? colors.primary
                        : colors.surfaceMuted,
                    textColor: i < hits.length
                        ? colors.success
                        : i == hits.length
                        ? colors.onPrimary
                        : colors.textMuted,
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}
