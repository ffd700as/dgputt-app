import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'package:dgputt/design_system/app_button.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/models/league_event_enums.dart';
import 'package:dgputt/providers/league_event_provider.dart';
import 'package:dgputt/services/league/rating_balanced_pairing_service.dart';
import 'package:dgputt/providers/league/active_league/active_league_provider.dart';
import 'package:dgputt/screens/league/views/event/views/registration/components/division_selection_dialog.dart';

class JoinPairView extends StatelessWidget {
  final bool isAdmin;
  final String? uid;

  const JoinPairView({super.key, this.isAdmin = false, this.uid});

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final dimensions = context.appDimensions;
    final padding = dimensions.paddingPage;
    return Scaffold(
      backgroundColor: colors.background,
      appBar: AppBar(
        title: AppText.heading2(isAdmin ? 'Assign pair' : 'Choose partner'),
      ),
      body: Consumer<LeagueEventProvider>(
        builder: (context, ep, _) {
          final bool admin =
              isAdmin || context.read<ActiveLeagueProvider>().isAdmin;
          final String? targetUid = uid ?? ep.uid;
          if (!ep.isDoubles) {
            return _buildGuard(context, 'This event is not doubles.');
          }
          // Floating teams are drawn with each round, by admins and players
          // alike, so there is nothing to choose or assign here.
          if (ep.isFloatingTeams) {
            return _buildGuard(
              context,
              'This event uses floating teams. Teams are drawn fresh when each '
              'round is created, so there are no partners to pick.',
            );
          }
          if (targetUid == null) {
            return _buildGuard(context, 'Missing player.');
          }
          if (!ep.players.any((p) => p.uid == targetUid)) {
            return _buildGuard(
              context,
              'Player is not registered for this event.',
            );
          }
          if (ep.checkIn &&
              !ep.checkedInPlayers.any((p) => p.uid == targetUid)) {
            return _buildGuard(
              context,
              'Player must be checked in before being assigned to a team.',
            );
          }
          if (ep.finished) {
            return _buildGuard(context, 'This event has already finished.');
          }
          final bool isPaired = ep.pairIdForUid(targetUid) != null;
          final mate = ep.pairMateForUid(targetUid);
          if (!admin && ep.doublesPairingMode == DoublesPairingMode.random) {
            return _buildRandomMode(context, ep, admin);
          }

          if (isPaired) {
            if (admin) {
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (!context.mounted) return;
                Navigator.of(context).maybePop();
              });
              return const SizedBox.shrink();
            }
            final String mateName = mate?.displayName ?? mate?.uid ?? 'Unknown';
            return _buildGuard(
              context,
              'You are paired with $mateName.',
              action: AppButton.primary(
                label: 'Done',
                onPressed: () => Navigator.of(context).maybePop(),
              ),
            );
          }

          final candidates = ep.availablePairCandidates(forUid: targetUid);
          if (candidates.isEmpty) {
            return _buildGuard(
              context,
              'No available players to pair with yet.',
            );
          }

          return ListView.separated(
            padding: EdgeInsets.fromLTRB(
              padding.left,
              padding.top,
              padding.right,
              padding.bottom,
            ),
            itemCount: candidates.length,
            separatorBuilder: (_, __) => const VerticalGap.small(),
            itemBuilder: (context, index) {
              final player = candidates[index];
              final String name = player.displayName ?? player.uid ?? 'Unknown';
              return Container(
                decoration: BoxDecoration(
                  color: colors.surface,
                  borderRadius: BorderRadius.circular(dimensions.radiusCard),
                  border: Border.all(color: colors.surfaceMutedStrong),
                ),
                padding: dimensions.paddingCard,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    AppText.body(name, fontWeight: FontWeight.bold),
                    AppButton.primary(
                      label: 'Pair',
                      onPressed: () async {
                        String? division;
                        if (ep.divisionsEnabled) {
                          division = await pickDivisionForEvent(
                            context: context,
                            provider: ep,
                          );
                          if (division == null) return;
                        }
                        await ep.createPairWith(
                          partnerUid: player.uid!,
                          forUid: targetUid,
                        );
                        final String? pairId = ep.pairIdForUid(targetUid);
                        if (pairId != null && ep.divisionsEnabled) {
                          await ep.setPairDivision(
                            pairId: pairId,
                            division: division,
                          );
                        }
                        if (!context.mounted) return;
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text('Paired with $name')),
                        );
                        Navigator.of(context).maybePop();
                      },
                    ),
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }

  Widget _buildRandomMode(
    BuildContext context,
    LeagueEventProvider ep,
    bool isAdmin,
  ) {
    return _buildGuard(
      context,
      isAdmin
          ? 'Admin pairing is enabled for this event.'
          : 'The event admin sets up the pairs for this event.',
      action: isAdmin
          ? Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                AppButton.primary(
                  label: 'Generate random pairs',
                  onPressed: () async {
                    await ep.generateRandomPairs();
                    if (!context.mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Random pairs generated.')),
                    );
                  },
                ),
                const VerticalGap.small(),
                AppButton.secondary(
                  label: 'Balance pairs by rating',
                  icon: Icons.balance,
                  onPressed: () async {
                    final ScaffoldMessengerState messenger =
                        ScaffoldMessenger.of(context);
                    final RatingBalancedDraw? draw = await ep
                        .generateRatingBalancedPairs();
                    if (draw == null) return;
                    messenger.showSnackBar(
                      SnackBar(
                        content: Text(
                          draw.ratedCount == 0
                              ? 'Nobody left to pair has a rating yet, so the '
                                    'pairs were drawn at random.'
                              : 'Pairs balanced by rating: highest with '
                                    'lowest.',
                        ),
                      ),
                    );
                  },
                ),
              ],
            )
          : null,
    );
  }

  Widget _buildGuard(BuildContext context, String message, {Widget? action}) {
    final padding = context.appDimensions.paddingPage;
    return Center(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          padding.left,
          padding.top,
          padding.right,
          padding.bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AppText.bodySmall(message, textAlign: TextAlign.center),
            if (action != null) ...[const VerticalGap.medium(), action],
          ],
        ),
      ),
    );
  }
}
