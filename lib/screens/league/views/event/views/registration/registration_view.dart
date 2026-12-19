import 'dart:io';

import 'package:dgputt/constants/constants.dart';
import 'package:dgputt/design_system/app_button.dart';
import 'package:dgputt/models/league_models.dart';
import 'package:dgputt/providers/league/active_league/active_league_provider.dart';
import 'package:dgputt/providers/league_event_provider.dart';
import 'package:dgputt/screens/league/views/event/views/registration/components/enter_pin_dialog.dart';
import 'package:dgputt/screens/league/views/event/views/registration/components/division_selection_dialog.dart';
import 'package:dgputt/utils/launch_url.dart';
import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/horizontal_gap.dart';

class RegistrationView extends StatelessWidget {
  const RegistrationView({super.key});

  Future<void> _joinWithDivision(
    BuildContext context,
    LeagueEventProvider provider,
  ) async {
    final String? uid = provider.uid;
    if (uid == null) return;
    String? division;
    if (provider.divisionsEnabled && !provider.isDoubles) {
      division = await pickDivisionForEvent(
        context: context,
        provider: provider,
      );
      if (division == null) {
        return;
      }
    }
    await provider.joinEvent(
      uid,
      false,
      false,
      provider.rounds,
      division: division,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<LeagueEventProvider>(
      builder: (context, value, _) {
        final String loc = Platform.localeName;
        final ActiveLeagueProvider activeLeagueProvider =
            Provider.of<ActiveLeagueProvider>(context, listen: false);
        int playersLength = value.players.length;
        return playersLength == 0 && value.regOpen
            ? Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  AppText.heading2(
                    'You are the first one here!',
                    textAlign: TextAlign.center,
                  ),
                  AppText.body(
                    'Be the first to register for the event.',
                    textAlign: TextAlign.center,
                  ),
                  const VerticalGap.small(),
                  AppButton.primary(
                    label: 'Register',
                    onPressed: activeLeagueProvider.activeLeague!.usePin!
                        ? () => showDialog(
                            context: context,
                            builder: (_) =>
                                EnterPinDialog(leagueEventProvider: value),
                          )
                        : () => _joinWithDivision(context, value),
                  ),
                  const VerticalGap.custom(50),
                ],
              )
            : playersLength == 0 && !value.regOpen
            ? const Center(child: Text('Registration hasn\'t opened yet.'))
            : ListView.builder(
                shrinkWrap: true,
                itemCount: playersLength,
                itemBuilder: (context, index) {
                  value.players.sort((a, b) {
                    final aJoined = a.joined;
                    final bJoined = b.joined;

                    if (aJoined == null && bJoined == null) return 0;
                    if (aJoined == null) return 1; // nulls last
                    if (bJoined == null) return -1;

                    return aJoined.compareTo(bJoined);
                  });
                  LeaguePlayer player = value.players[index];
                  bool isUser = player.uid == value.uid;
                  final joinedAt = player.joined != null
                      ? DateTime.tryParse(player.joined!)
                      : null;
                  final String joinedDate = joinedAt != null
                      ? (!loc.endsWith('US')
                            ? DateFormat('MMM d, ').add_jm().format(joinedAt)
                            : DateFormat('dd.MMM HH:mm').format(joinedAt))
                      : 'Joined time unavailable';
                  return Container(
                    padding: const EdgeInsets.all(8),
                    margin: const EdgeInsets.only(bottom: 4),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(8),
                      color: isUser
                          ? context.appColors.primary.withValues(alpha: 0.3)
                          : context.appColors.surface,
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Rank + name
                        Expanded(
                          flex: 6,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                alignment: Alignment.center,
                                margin: const EdgeInsets.only(right: 4),
                                width: 20,
                                height: 20,
                                decoration: BoxDecoration(
                                  color: isUser
                                      ? context.appColors.primary
                                      : context.appColors.secondary,
                                  borderRadius: BorderRadius.circular(50),
                                ),
                                child: AppText.bodySmall(
                                  '${index + 1}',
                                  color: isUser
                                      ? context.appColors.textOnPrimary
                                      : context.appColors.onCtaPrimary,
                                ),
                              ),
                              Expanded(
                                child: AppText.body(
                                  player.displayName ?? '',
                                  fontWeight: FontWeight.bold,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                        ),
                        // PDGA badge
                        Expanded(
                          flex: 4,
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child:
                                player.pdgaNumber != '' &&
                                    player.pdgaNumber != null
                                ? InkWell(
                                    onTap: () async => await openUrl(
                                      'https://www.pdga.com/player/${player.pdgaNumber}',
                                    ),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 4,
                                        vertical: 2,
                                      ),
                                      decoration: BoxDecoration(
                                        borderRadius: BorderRadius.circular(50),
                                        gradient: const LinearGradient(
                                          colors: [kPdgaBlueC, kPdgaGreenC],
                                        ),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          AppText.bodySmall(
                                            '#${player.pdgaNumber}',
                                            fontWeight: FontWeight.bold,
                                            color:
                                                context.appColors.onSecondary,
                                          ),
                                          const HorizontalGap.tiny(),
                                          Icon(
                                            Icons.open_in_new,
                                            size: 12,
                                            color: context.appColors.surface,
                                          ),
                                        ],
                                      ),
                                    ),
                                  )
                                : const SizedBox.shrink(),
                          ),
                        ),
                        // Join time
                        Expanded(
                          flex: 5,
                          child: AppText.bodySmall(
                            joinedDate,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.right,
                          ),
                        ),
                      ],
                    ),
                  );
                },
              );
      },
    );
  }
}
