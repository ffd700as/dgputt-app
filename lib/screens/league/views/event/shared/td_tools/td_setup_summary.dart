import 'package:dgputt/design_system/app_button.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/horizontal_gap.dart';
import 'package:dgputt/models/format_config.dart';
import 'package:dgputt/models/league_event_enums.dart';
import 'package:dgputt/providers/league_event_provider.dart';
import 'package:dgputt/providers/setting_provider.dart';
import 'package:dgputt/screens/league/views/event/components/td_tools/round_format_editor.dart';
import 'package:dgputt/screens/league/views/event/components/td_tools/round_value_picker.dart';
import 'package:dgputt/screens/league/views/event/components/td_tools/group_setup/group_setup.dart';
import 'package:dgputt/screens/league/views/event/components/td_tools/teams_setup/teams_setup.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// One thing that was set up before play, such as the groups or the teams.
class TdSetupItem {
  const TdSetupItem({
    required this.icon,
    required this.summary,
    required this.issue,
    required this.fixLabel,
    required this.onOpen,
    this.editLabel = 'Edit',
    this.detail,
  });

  final IconData icon;

  /// What is set, for when nothing needs doing: "4 groups".
  final String summary;

  /// What needs the TD, such as "2 players not in a group"; null when the
  /// setup is complete.
  final String? issue;

  /// The button text while there is an [issue], such as "Fix".
  final String fixLabel;

  /// Null when there is nothing to open, which hides the link.
  final VoidCallback? onOpen;

  /// The quiet link while nothing needs doing, such as Edit or Redo.
  final String editLabel;

  /// A second, quieter line under [summary].
  final String? detail;

  /// The format of [roundIndex], edited for that round only until it has
  /// scores: its stations, or the putts (StormPutt) or distance (Cornhole).
  factory TdSetupItem.format(
    BuildContext context,
    LeagueEventProvider value,
    int roundIndex,
  ) {
    final bool locked = value.roundHasScores(roundIndex);
    final String? detail = locked
        ? 'Locked, the round has scores'
        : roundIndex > 0 && value.roundsShareFormat(roundIndex, roundIndex - 1)
        ? 'Same as round $roundIndex'
        : null;
    if (value.eventFormat == EventFormat.stations) {
      final FormatConfig? format = value.formatConfigForRound(roundIndex);
      return TdSetupItem(
        icon: Icons.flag_outlined,
        summary: format == null
            ? 'No format'
            : 'Format: ${formatSummary(format)}',
        detail: detail,
        issue: null,
        fixLabel: 'Edit',
        editLabel: locked ? 'View' : 'Edit',
        onOpen: () => locked
            ? viewRoundFormat(context, value, roundIndex)
            : editRoundFormat(context, value, rounds: [roundIndex]),
      );
    }

    final int? amount = value.activeEvent?.roundValueFor(roundIndex);
    final String? label;
    if (value.eventFormat == EventFormat.cornhole) {
      final List<String> distances = context.read<SettingsProvider>().dst;
      label = amount != null && amount >= 0 && amount < distances.length
          ? 'Distance: ${distances[amount]}'
          : null;
    } else {
      label = 'Format: ${amount ?? 36} putts';
    }
    return TdSetupItem(
      icon: Icons.flag_outlined,
      summary: label ?? 'No distance',
      detail: detail,
      issue: label == null && !locked ? 'No distance chosen' : null,
      fixLabel: 'Choose',
      onOpen: locked ? null : () => pickRoundValue(context, value, roundIndex),
    );
  }

  /// "Long, 5 stations, 25 putts".
  static String formatSummary(FormatConfig format) {
    final int stations = format.stations.length;
    final int putts = format.totalPutts;
    final String name = format.name.trim();
    return '${name.isEmpty ? 'Stations' : name}, '
        '$stations ${stations == 1 ? 'station' : 'stations'}, '
        '$putts ${putts == 1 ? 'putt' : 'putts'}';
  }

  /// The groups of [roundIndex]. Flags checked-in players with no group,
  /// which is how a late arrival shows up.
  factory TdSetupItem.groups(
    BuildContext context,
    LeagueEventProvider value,
    int roundIndex,
  ) {
    final int groups = value.groupCountForRound(roundIndex);
    final int ungrouped = value.checkedInPlayers
        .where(
          (p) =>
              p.uid != null &&
              !value.isPlayerInGroup(p.uid!, roundIndex: roundIndex),
        )
        .length;
    final bool ready = value.groupsReady(roundIndex);
    return TdSetupItem(
      icon: Icons.group,
      summary: '$groups ${groups == 1 ? 'group' : 'groups'}',
      issue: ready
          ? null
          : groups == 0
          ? 'Round ${roundIndex + 1} has no groups yet'
          : ungrouped > 0
          ? '$ungrouped checked-in '
                '${ungrouped == 1 ? 'player is' : 'players are'} not in a '
                'group'
          : 'Groups need finishing',
      fixLabel: groups == 0 ? 'Set up' : 'Fix',
      onOpen: () => GroupSetup.open(context, value, roundIndex),
    );
  }

  /// Fixed doubles teams. Flags checked-in players without a partner.
  factory TdSetupItem.teams(BuildContext context, LeagueEventProvider value) {
    final int teams = value.checkedInTeams.length;
    final int unpaired = value.checkedInPlayers
        .where((p) => value.pairIdForUid(p.uid) == null)
        .length;
    return TdSetupItem(
      icon: Icons.groups,
      summary: '$teams ${teams == 1 ? 'team' : 'teams'}',
      issue: value.allDoublesPaired
          ? null
          : unpaired > 0
          ? '$unpaired checked-in '
                '${unpaired == 1 ? 'player has' : 'players have'} no partner'
          : 'Teams need finishing',
      fixLabel: 'Fix',
      onOpen: () => TeamsSetup.open(context, value),
    );
  }
}

/// What was set up before play, once it is set: a quiet line per item with
/// a small Edit link, for the odd late arrival or a mistake. An item only
/// asks for attention, in warning colours with a filled button, when it
/// needs the TD, such as a player with no group.
class TdSetupSummary extends StatelessWidget {
  const TdSetupSummary({super.key, required this.items});

  final List<TdSetupItem> items;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) return const SizedBox.shrink();
    final colors = context.appColors;
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: colors.surfaceMuted,
        borderRadius: BorderRadius.circular(context.appDimensions.radiusCard),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (int i = 0; i < items.length; i++)
            _ItemRow(item: items[i], divider: i > 0),
        ],
      ),
    );
  }
}

class _ItemRow extends StatelessWidget {
  const _ItemRow({required this.item, required this.divider});

  final TdSetupItem item;
  final bool divider;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final bool needsFix = item.issue != null;
    return Container(
      decoration: BoxDecoration(
        color: needsFix ? colors.warning.withValues(alpha: 0.15) : null,
        border: divider
            ? Border(
                top: BorderSide(
                  color: colors.textMuted.withValues(alpha: 0.15),
                ),
              )
            : null,
      ),
      padding: EdgeInsets.only(
        left: context.appDimensions.paddingCard.left,
        right: 4,
        top: needsFix ? 8 : 2,
        bottom: needsFix ? 8 : 2,
      ),
      child: Row(
        children: [
          Icon(
            needsFix ? Icons.error_outline : item.icon,
            size: 18,
            color: needsFix ? colors.warning : colors.textMuted,
          ),
          const HorizontalGap.small(),
          Expanded(
            child: needsFix
                ? AppText.bodySmall(item.issue!, fontWeight: FontWeight.bold)
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      AppText.bodySmall(item.summary, color: colors.textMuted),
                      if (item.detail != null)
                        AppText.label(item.detail!, color: colors.textMuted),
                    ],
                  ),
          ),
          if (needsFix)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: AppButton.primary(
                label: item.fixLabel,
                size: AppButtonSize.compact,
                onPressed: item.onOpen,
              ),
            )
          else if (item.onOpen != null)
            AppButton.text(
              label: item.editLabel,
              size: AppButtonSize.compact,
              onPressed: item.onOpen,
            ),
        ],
      ),
    );
  }
}
