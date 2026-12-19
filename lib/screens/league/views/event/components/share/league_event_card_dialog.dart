import 'package:dgputt/components/games/share/share_card_content_preview.dart';
import 'package:dgputt/components/games/share/share_sheet.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/screens/league/views/event/components/share/league_event_share.dart';
import 'package:material_ui/material_ui.dart';

/// A player's result card for a finished league event.
///
/// Pops once when the event is rated, and is reachable afterwards from the
/// event menu's Share entry.
///
/// Shows the card's own middle block rather than an app-typed retelling of it,
/// so what the player reads here is exactly what they post. Sharing adds only
/// the chrome around it: the border, the brand mark, the flag, `@dgputt` and
/// the date.
class LeagueEventCardDialog extends StatelessWidget {
  const LeagueEventCardDialog({super.key, required this.data});

  final LeagueEventCardData data;

  static Future<void> show(BuildContext context, LeagueEventCardData data) {
    return showDialog<void>(
      context: context,
      builder: (_) => LeagueEventCardDialog(data: data),
    );
  }

  Future<void> _share(BuildContext context) {
    return ShareSheet.forData(context, data: buildLeagueEventShareData(data));
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final dimensions = context.appDimensions;

    return Dialog(
      backgroundColor: colors.background,
      insetPadding: dimensions.paddingCard,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(dimensions.radiusCard),
      ),
      child: SingleChildScrollView(
        padding: dimensions.paddingCard,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                IconButton(
                  tooltip: 'Share',
                  onPressed: () => _share(context),
                  icon: Icon(Icons.ios_share, color: colors.secondary),
                ),
                IconButton(
                  tooltip: 'Close',
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
            const VerticalGap.small(),
            ShareCardContentPreview(data: buildLeagueEventShareData(data)),
          ],
        ),
      ),
    );
  }
}
