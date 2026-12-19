import 'package:dgputt/components/bottomsheet_scrollcontrolled.dart';
import 'package:dgputt/components/default_dialog.dart';
import 'package:dgputt/models/league_models.dart';
import 'package:dgputt/providers/league_event_provider.dart';
import 'package:dgputt/screens/league/views/event/components/td_tools/manage_player.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';

class ManagePlayers extends StatefulWidget {
  const ManagePlayers({super.key});

  @override
  State<ManagePlayers> createState() => _ManagePlayersState();
}

class _ManagePlayersState extends State<ManagePlayers> {
  final TextEditingController _searchController = TextEditingController();
  bool _searching = false;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _toggleSearch() {
    setState(() {
      _searching = !_searching;
      if (!_searching) _searchController.clear();
    });
  }

  /// Players whose name contains the search, ignoring case. The first
  /// letters of a name match, and so does any part of it: "an" finds both
  /// "Anna" and "Jan".
  List<LeaguePlayer> _matching(List<LeaguePlayer> players) {
    final String query = _searchController.text.trim().toLowerCase();
    if (query.isEmpty) return players;
    return players
        .where((p) => (p.displayName ?? '').toLowerCase().contains(query))
        .toList();
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<LeagueEventProvider>(
      builder: (context, v, _) {
        final bool showDivisionColumn = v.divisionsEnabled && !v.isDoubles;
        final List<LeaguePlayer> visiblePlayers = _matching(v.players);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Row(
              children: [
                Expanded(
                  child: _searching
                      ? TextField(
                          controller: _searchController,
                          autofocus: true,
                          textInputAction: TextInputAction.search,
                          onChanged: (_) => setState(() {}),
                          decoration: const InputDecoration(
                            hintText: 'Search player name',
                            isDense: true,
                          ),
                        )
                      : const SizedBox.shrink(),
                ),
                IconButton(
                  tooltip: _searching ? 'Close search' : 'Search players',
                  onPressed: _toggleSearch,
                  icon: Icon(_searching ? Icons.search_off : Icons.search),
                ),
              ],
            ),
            TextButton.icon(
              label: Text(
                'Check In All Players',
                style: context.appText.bodySmall
                    .copyWith(fontWeight: FontWeight.bold)
                    .copyWith(
                      color: v.allPlayersCheckedIn()
                          ? Colors.grey[500]
                          : context.appColors.textPrimary,
                    ),
              ),
              icon: Icon(
                Icons.check,
                color: v.allPlayersCheckedIn()
                    ? Colors.grey[500]
                    : context.appColors.success,
              ),
              onPressed: () async {
                await v.checkInAllPlayers();
              },
            ),
            SizedBox(
              width: double.infinity,
              child: DataTable(
                columnSpacing: showDivisionColumn ? 8 : 12,
                horizontalMargin: 4,
                headingRowHeight: 34,
                columns: [
                  DataColumn(label: AppText.label('')),
                  DataColumn(
                    label: AppText.label('Player', fontWeight: FontWeight.bold),
                  ),
                  if (showDivisionColumn)
                    DataColumn(
                      label: AppText.label('Div', fontWeight: FontWeight.bold),
                    ),
                  DataColumn(
                    label: AppText.label(
                      'Chekd.In',
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  DataColumn(
                    label: AppText.label(
                      'Chekd.Out',
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
                rows: List<DataRow>.generate(visiblePlayers.length, (i) {
                  LeaguePlayer player = visiblePlayers[i];
                  final bool isDummy = player.isDummy ?? false;
                  final String displayName = player.displayName ?? 'Unknown';
                  final String? uid = player.uid;
                  final String? playerDivision = player.division;
                  final int putts = (player.rounds ?? const []).fold<int>(
                    0,
                    (sum, r) => sum + (r.putts ?? 0),
                  );

                  return DataRow(
                    cells: [
                      DataCell(
                        IconButton(
                          color: context.appColors.error,
                          onPressed: () => showDefaultDialog(
                            context: context,
                            title: 'Delete Player',
                            content: putts > 0
                                ? Text(
                                    '$displayName has $putts putts registered in this event.\n'
                                    'Are you sure you want to delete $displayName?\n'
                                    'This action cannot be undone.\n',
                                  )
                                : Text(
                                    '$displayName has $putts putts registered in this event, and is safe to delete.\n'
                                    'Do you want to proceed?',
                                  ),
                            actions: [
                              TextButton(
                                onPressed: () => Navigator.pop(context),
                                child: Text(
                                  'Cancel',
                                  style: context.appText.body
                                      .copyWith(fontWeight: FontWeight.bold)
                                      .copyWith(
                                        color: context.appColors.secondary,
                                      ),
                                ),
                              ),
                              TextButton(
                                style: TextButton.styleFrom(
                                  backgroundColor: context.appColors.error,
                                ),
                                onPressed: () {
                                  if (uid != null) {
                                    v.unregisterFromEvent(uid);
                                  }
                                  Navigator.pop(context);
                                },
                                child: AppText.body(
                                  'Delete',
                                  fontWeight: FontWeight.bold,
                                  color: context.appColors.onSecondary,
                                ),
                              ),
                            ],
                          ),
                          icon: const Icon(Icons.remove_circle),
                        ),
                      ),
                      DataCell(
                        Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            v.divisionsEnabled
                                ? AppText.bodySmall(
                                    displayName,
                                    fontWeight: FontWeight.bold,
                                  )
                                : AppText.body(
                                    displayName,
                                    fontWeight: FontWeight.bold,
                                  ),
                            isDummy
                                ? Text(
                                    'dummyPlayer',
                                    style: context.appText.label.copyWith(
                                      fontWeight: FontWeight.bold,
                                      fontStyle: FontStyle.italic,
                                      color: context.appColors.ctaPrimary,
                                    ),
                                  )
                                : Container(),
                          ],
                        ),
                      ),
                      if (showDivisionColumn)
                        DataCell(
                          DropdownButton<String>(
                            value:
                                (playerDivision != null &&
                                    v.divisions.contains(playerDivision))
                                ? playerDivision
                                : '',
                            underline: const SizedBox.shrink(),
                            iconEnabledColor: context.appColors.textPrimary,
                            onChanged: uid == null
                                ? null
                                : (value) => v.setPlayerDivision(
                                    uid,
                                    (value == null || value.isEmpty)
                                        ? null
                                        : value,
                                  ),
                            items: [
                              DropdownMenuItem(
                                value: '',
                                child: AppText.bodySmall(
                                  'None',
                                  color: context.appColors.textMuted,
                                ),
                              ),
                              ...v.divisions.map(
                                (code) => DropdownMenuItem(
                                  value: code,
                                  child: AppText.bodySmall(
                                    code,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      DataCell(
                        Checkbox(
                          value: player.checkedIn ?? false,
                          activeColor: context.appColors.success,
                          checkColor: context.appColors.surface,
                          onChanged: (value) async {
                            if (uid != null) {
                              await v.tdTogglePlayerCheckInOut(
                                uid,
                                value ?? false,
                                'checkedIn',
                              );
                            }
                          },
                        ),
                      ),
                      DataCell(
                        Checkbox(
                          value: player.checkedOut ?? false,
                          activeColor: context.appColors.error,
                          checkColor: context.appColors.surface,
                          onChanged: (value) async {
                            if (uid != null) {
                              await v.tdTogglePlayerCheckInOut(
                                uid,
                                value ?? false,
                                'checkedOut',
                              );
                            }
                          },
                        ),
                      ),
                    ],
                  );
                }),
              ),
            ),
          ],
        );
      },
    );
  }

  dynamic showManagePlayerSheet(BuildContext context, LeaguePlayer player) => {
    bottomSheetScrollcontrolled(
      context: context,
      height: 0.85,
      header: player.displayName ?? 'Player',
      content: [ManagePlayer(player: player)],
    ),
  };
}
