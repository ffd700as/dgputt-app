import 'package:dgputt/components/pdga_number_link.dart';
import 'package:dgputt/design_system/horizontal_gap.dart';
import 'package:dgputt/models/league_models.dart';
import 'package:dgputt/services/countries/countries.dart';
import 'package:material_ui/material_ui.dart';

/// Nationality flag and PDGA number for one player.
///
/// These belong inside the expanded card, not in the row title: every format's
/// table then reads the same way - position, name, score - and the extra
/// details stay one tap away.
class PlayerIdentityTokens extends StatelessWidget {
  const PlayerIdentityTokens({super.key, required this.player});

  final LeaguePlayer player;

  /// Whether this player has anything to show, so callers can skip the strip.
  static bool hasAny(LeaguePlayer player) =>
      (player.country?.isNotEmpty ?? false) ||
      (player.pdgaNumber?.isNotEmpty ?? false);

  @override
  Widget build(BuildContext context) {
    final List<Widget> tokens = [];
    if (player.country?.isNotEmpty ?? false) {
      tokens.add(Text(getCountryFlag(player.country ?? '')));
    }
    if (player.pdgaNumber?.isNotEmpty ?? false) {
      if (tokens.isNotEmpty) tokens.add(const HorizontalGap.small());
      tokens.add(PdgaNumberLink(pdgaNumber: player.pdgaNumber!));
    }
    if (tokens.isEmpty) return const SizedBox.shrink();
    return Row(mainAxisSize: MainAxisSize.min, children: tokens);
  }
}
