import 'package:dgputt/models/league_models.dart';
import 'package:dgputt/models/round.dart';
import 'package:dgputt/providers/league_event_provider.dart';
import 'package:dgputt/screens/league/views/event/views/results/components/results_division_badge.dart';
import 'package:dgputt/utils/color_tools.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';

/// The middle of a player's row: name, division, whether they played, and the
/// group they played in. The row itself owns the position, percentage and
/// score columns.
class ResultsCardTitle extends StatelessWidget {
  final LeaguePlayer player;

  final int tabIndex;
  final bool showGroupBadge;
  final bool compact;

  const ResultsCardTitle({
    super.key,
    required this.player,
    required this.tabIndex,
    this.showGroupBadge = true,
    this.compact = false,
  });

  /// Flag and PDGA number moved into the expanded card; the division stays
  /// here because it groups the standings.
  Widget _division(LeagueEventProvider value) {
    final String? division = value.effectiveDivisionForPlayer(player);
    final bool showDivision =
        value.divisionsEnabled &&
        !value.isDoubles &&
        (division?.isNotEmpty ?? false);
    if (!showDivision) return const SizedBox.shrink();
    return ResultsDivisionBadge(division: division);
  }

  /// DNS or DNF on a single round, or a red dot on the totals tab when any
  /// round went unplayed.
  Widget _playedMarker(BuildContext context, Round? r) {
    final LeagueEventProvider value = Provider.of<LeagueEventProvider>(
      context,
      listen: false,
    );
    if (tabIndex > 0) {
      final bool missed =
          (r?.dns ?? false) ||
          value.isRoundDnf(r, owner: player, roundIndex: tabIndex - 1);
      if (!missed) return const SizedBox.shrink();
      return Container(
        margin: const EdgeInsets.only(left: 8),
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
        decoration: BoxDecoration(
          color: context.appColors.error,
          borderRadius: BorderRadius.circular(50),
        ),
        child: AppText.bodySmall(
          (r?.dns ?? false) ? 'DNS' : 'DNF',
          fontWeight: FontWeight.bold,
          color: context.appColors.onSecondary,
        ),
      );
    }
    final bool missedAny =
        player.rounds?.indexed.any(
          (e) =>
              (e.$2.dns ?? false) ||
              value.isRoundDnf(e.$2, owner: player, roundIndex: e.$1),
        ) ??
        false;
    if (!missedAny) return const SizedBox.shrink();
    return Container(
      width: 10,
      height: 10,
      margin: const EdgeInsets.only(left: 4),
      decoration: BoxDecoration(
        color: context.appColors.errorMuted,
        borderRadius: BorderRadius.circular(50),
      ),
    );
  }

  Widget _groupBadge(
    BuildContext context,
    LeagueEventProvider value,
    Round? r,
  ) {
    final int group = r?.group ?? 0;
    final bool coloured = value.displayGroups && group > 0;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      alignment: Alignment.center,
      height: 25,
      width: 25,
      margin: const EdgeInsets.only(left: 8),
      decoration: BoxDecoration(
        color: coloured ? getColorForGroup(group) : context.appColors.surface,
        borderRadius: BorderRadius.circular(50),
      ),
      child: FittedBox(
        child: AppText.body(
          group == 0 ? '-' : '$group',
          fontWeight: FontWeight.bold,
          color: coloured
              ? context.appColors.textOnSecondary
              : context.appColors.surface,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<LeagueEventProvider>(
      builder: (context, value, _) {
        final int roundIndex = value.rounds == 1 ? 0 : tabIndex - 1;
        final List<Round> roundsList = player.rounds ?? const <Round>[];
        final bool hasRound = roundIndex >= 0 && roundIndex < roundsList.length;
        final Round? r = hasRound ? roundsList[roundIndex] : null;
        return Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: compact
                            ? AppText.bodySmall(
                                player.displayName ?? '',
                                fontWeight: FontWeight.bold,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              )
                            : AppText.body(
                                player.displayName ?? '',
                                fontWeight: FontWeight.bold,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                      ),
                      _playedMarker(context, r),
                    ],
                  ),
                  _division(value),
                ],
              ),
            ),
            if (showGroupBadge && (tabIndex != 0 || value.rounds == 1))
              _groupBadge(context, value, r),
          ],
        );
      },
    );
  }
}
