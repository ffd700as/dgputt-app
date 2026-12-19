import 'package:dgputt/models/league_models.dart';
import 'package:dgputt/providers/league_event_provider.dart';
import 'package:material_ui/material_ui.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';

class DistanceIndicator extends StatelessWidget {
  final int pageIndex;
  final List<LeaguePlayer> playerInMyGroup;
  final LeagueEventProvider value;

  const DistanceIndicator({
    super.key,
    required this.pageIndex,
    required this.playerInMyGroup,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    final int roundIndex = (value.currentRound <= 0)
        ? 0
        : value.currentRound - 1;
    return SizedBox(
      height: 15,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        itemCount: 6,
        shrinkWrap: true,
        itemBuilder: (context, iIndex) {
          List<int> puttsForActiveDst = playerInMyGroup.map((player) {
            final rounds = player.rounds;
            if (rounds == null || rounds.length <= roundIndex) {
              return 0;
            }
            final puttsPerDst = rounds[roundIndex].puttsPerDst;
            if (puttsPerDst == null || puttsPerDst.length <= iIndex + 1) {
              return 0;
            }
            final val = puttsPerDst[iIndex + 1];
            return val is int ? val : 0;
          }).toList();
          return Container(
            margin: const EdgeInsets.symmetric(horizontal: 4),
            width: 15,
            height: 15,
            decoration: BoxDecoration(
              color:
                  puttsForActiveDst.contains(0) &&
                      !puttsForActiveDst.contains(6)
                  ? context.gameColors.stormputt.withValues(alpha: 0.5)
                  : puttsForActiveDst.contains(0) &&
                        puttsForActiveDst.contains(6)
                  ? context.appColors.primary
                  : context.appColors.success,
              border: Border.all(
                width: 3,
                color: iIndex == pageIndex
                    ? context.appColors.textPrimary
                    : Colors.transparent,
              ),
              borderRadius: BorderRadius.circular(50),
            ),
          );
        },
      ),
    );
  }
}
