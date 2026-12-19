import 'package:dgputt/components/games/share/share_card_shell.dart';
import 'package:dgputt/components/progress/badge_card.dart';
import 'package:dgputt/services/data/badge_service.dart';
import 'package:material_ui/material_ui.dart';

/// A badge as a share card: the detail popup's own card, centred on the shell
/// every other card wears.
///
/// It is not a redraw of the popup - it is the popup's [BadgeCard], laid out at
/// the width it was authored for and scaled up to the card's canvas as one
/// block. Every proportion inside it therefore survives the trip: disc against
/// type, type against bar, gap against gap. Retypesetting it for 1080px would
/// have meant two layouts to keep in step, and they would not have stayed that
/// way.
///
/// What it drops is the popup's chrome. The share and close buttons mean
/// something in a dialog and nothing in an image.
class BadgeShareCard extends StatelessWidget {
  const BadgeShareCard({
    super.key,
    required this.badge,
    required this.date,
    this.flag,
  });

  final PlayerBadge badge;

  /// Stamped in the card's footer.
  final DateTime date;

  /// Country flag emoji from the player's profile, shown by the shell.
  final String? flag;

  @override
  Widget build(BuildContext context) {
    return ShareCardShell(date: date, flag: flag, contentBuilder: _content);
  }

  Widget _content(BuildContext context) {
    // The shell hands its content a tight width, and the scale falls out of it:
    // the block is laid out at [BadgeCard.designWidth] and blown up to fill the
    // card. Nothing may sit between the two that loosens that width - a Center
    // here would leave the block at dialog size, adrift in the middle of the
    // canvas.
    return FittedBox(
      fit: BoxFit.fitWidth,
      child: SizedBox(
        width: BadgeCard.designWidth,
        child: BadgeCard(badge: badge),
      ),
    );
  }
}
