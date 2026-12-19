import 'package:dgputt/components/error_snackbar.dart';
import 'package:dgputt/models/league_models.dart';
import 'package:dgputt/providers/league/active_league/active_league_provider.dart';
import 'package:dgputt/providers/league_event_provider.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_simple_treeview/flutter_simple_treeview.dart';
import 'package:provider/provider.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';

class ManagePlayer extends StatelessWidget {
  final LeaguePlayer player;
  const ManagePlayer({super.key, required this.player});

  @override
  Widget build(BuildContext context) {
    final ActiveLeagueProvider activeLeagueProvider =
        Provider.of<ActiveLeagueProvider>(context, listen: false);
    final String leagueId = activeLeagueProvider.activeLeague!.id!;
    return Consumer<LeagueEventProvider>(
      builder: (context, value, _) {
        final LeaguePlayer player = value.players.firstWhere(
          (p) => p.uid == this.player.uid,
          orElse: () => this.player,
        );
        final String eventId = value.activeEvent!.id!;
        final rLength = player.rounds!.length;
        return Column(
          children: [
            TreeView(
              iconSize: 20,
              indent: 8,
              nodes: [
                TreeNode(
                  content: SelectableText(
                    'leagueId: $leagueId',
                    style: context.appText.bodySmall.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  children: [
                    TreeNode(
                      content: SelectableText(
                        'eventId: $eventId',
                        style: context.appText.bodySmall.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      children: [
                        TreeNode(
                          content: AppText.bodySmall(
                            'displayName: ${player.displayName}',
                          ),
                        ),
                        TreeNode(
                          content: AppText.bodySmall(
                            'isDummy: ${player.isDummy}',
                          ),
                        ),
                        TreeNode(
                          content: AppText.bodySmall(
                            'checkedIn: ${player.checkedIn}',
                          ),
                        ),
                        TreeNode(
                          content: AppText.bodySmall(
                            'checkedOut: ${player.checkedOut}',
                          ),
                        ),
                        TreeNode(
                          content: AppText.bodySmall(
                            'joined: ${player.joined}',
                          ),
                        ),
                        TreeNode(
                          content: SelectableText(
                            'uid: ${player.uid}',
                            style: context.appText.bodySmall,
                          ),
                        ),
                        TreeNode(
                          content: AppText.bodySmall(
                            'rounds ($rLength)',
                            fontWeight: FontWeight.bold,
                          ),
                          children: [
                            for (int i = 0; i < rLength; i++)
                              TreeNode(
                                content: Row(
                                  children: [
                                    AppText.bodySmall(
                                      '$i',
                                      fontWeight: FontWeight.bold,
                                    ),
                                    rLength > 1 && i + 1 == rLength
                                        ? IconButton(
                                            color: context.appColors.error,
                                            onPressed: () {
                                              if (player.rounds![i].putts! >
                                                  0) {
                                                showErrorSnackbar(
                                                  'Error',
                                                  'The round has registered putts and therefore can\'t be deleted.',
                                                  context,
                                                );
                                              } else {
                                                value.deletePlayerRound(
                                                  player.uid!,
                                                  i,
                                                );
                                              }
                                            },
                                            icon: const Icon(
                                              Icons.delete_forever_rounded,
                                              size: 20,
                                            ),
                                          )
                                        : Container(),
                                    i + 1 == rLength
                                        ? IconButton(
                                            color: context.appColors.success,
                                            onPressed: () {
                                              value.addPlayerRound(player.uid!);
                                            },
                                            icon: const Icon(
                                              Icons.add_rounded,
                                              size: 20,
                                            ),
                                          )
                                        : Container(),
                                  ],
                                ),
                                children: [
                                  TreeNode(
                                    content: AppText.bodySmall(
                                      'dnf: ${player.rounds![i].dnf}',
                                    ),
                                  ),
                                  TreeNode(
                                    content: AppText.bodySmall(
                                      'dns: ${player.rounds![i].dns}',
                                    ),
                                  ),
                                  TreeNode(
                                    content: AppText.bodySmall(
                                      'finished: ${player.rounds![i].finished}',
                                    ),
                                  ),
                                  TreeNode(
                                    content: AppText.bodySmall(
                                      'game: ${player.rounds![i].game}',
                                    ),
                                  ),
                                  TreeNode(
                                    content: AppText.bodySmall(
                                      'group: ${player.rounds![i].group}',
                                    ),
                                  ),
                                  TreeNode(
                                    content: AppText.bodySmall(
                                      'score: ${player.rounds![i].hits}',
                                    ),
                                  ),
                                  TreeNode(
                                    content: AppText.bodySmall(
                                      'putts: ${player.rounds![i].putts}',
                                    ),
                                  ),
                                  TreeNode(
                                    content: SelectableText(
                                      'uid: ${player.rounds![i].uid}',
                                      style: context.appText.bodySmall,
                                    ),
                                  ),
                                  TreeNode(
                                    content: AppText.bodySmall(
                                      'hitsPerDst',
                                      fontWeight: FontWeight.bold,
                                    ),
                                    children: [
                                      TreeNode(
                                        content: AppText.bodySmall(
                                          '${player.rounds![i].hitsPerDst}',
                                        ),
                                      ),
                                    ],
                                  ),
                                  TreeNode(
                                    content: AppText.bodySmall(
                                      'puttsPerDst',
                                      fontWeight: FontWeight.bold,
                                    ),
                                    children: [
                                      TreeNode(
                                        content: AppText.bodySmall(
                                          '${player.rounds![i].puttsPerDst}',
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                          ],
                        ),
                      ],
                    ),
                  ],
                ),
              ],
            ),
          ],
        );
      },
    );
  }
}
