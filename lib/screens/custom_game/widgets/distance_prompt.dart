import 'package:dgputt/components/games/distance_chooser.dart';
import 'package:dgputt/design_system/app_button.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/providers/league_event_provider.dart';
import 'package:dgputt/utils/custom_game_session.dart';
import 'package:material_ui/material_ui.dart';

/// Asks where the player putts from, before a station where they choose it
/// themselves. The same grid as twenty and fifty.
class DistancePrompt extends StatelessWidget {
  const DistancePrompt({
    super.key,
    required this.session,
    required this.distances,
    required this.onChoose,
    required this.onUndo,
  });

  final CustomGameSession session;

  /// Standard distance labels in the player's own unit.
  final List<String> distances;

  final ValueChanged<int> onChoose;

  /// Goes back to the station before, or null at the first one.
  final VoidCallback? onUndo;

  @override
  Widget build(BuildContext context) {
    final putts = session.puttsNow;
    final config = session.config;
    return Center(
      child: SingleChildScrollView(
        child: Column(
          children: [
            // One clock keeps running while the player chooses.
            if (config.isContinuousTime && session.clockMs > 0) ...[
              AppText.heading2(
                LeagueEventProvider.formatTime(
                  config.isTimeLimit
                      ? config.timeLimitMs - session.clockMs
                      : session.clockMs,
                ),
              ),
              const VerticalGap.small(),
            ],
            AppText.heading2('Choose distance'),
            const VerticalGap.tiny(),
            AppText.bodySmall(
              'Station ${session.stationNumber}, '
              '$putts ${putts == 1 ? 'putt' : 'putts'}',
              color: context.appColors.textMuted,
            ),
            const VerticalGap.small(),
            DistanceChooser(
              dst: distances,
              range: false,
              crossAxisCount: 3,
              itemCount: distances.length,
              press: onChoose,
            ),
            if (onUndo != null) ...[
              const VerticalGap.small(),
              AppButton.text(label: 'Go back', onPressed: onUndo),
            ],
          ],
        ),
      ),
    );
  }
}
