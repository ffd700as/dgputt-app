import 'dart:math';

import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/horizontal_gap.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/models/league_models.dart';
import 'package:dgputt/providers/league_event_provider.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// The round's groups as cards. Players move by long-press dragging onto
/// another card, or by tapping them and picking a group. Every move is
/// saved straight away.
class GroupSetupGroups extends StatefulWidget {
  final int index;

  const GroupSetupGroups({super.key, required this.index});

  @override
  State<GroupSetupGroups> createState() => _GroupSetupGroupsState();
}

class _GroupSetupGroupsState extends State<GroupSetupGroups> {
  static const double _minCardWidth = 150;
  static const double _cardSpacing = 8;

  int _groupOf(LeaguePlayer player) {
    final rounds = player.rounds;
    if (rounds == null || rounds.length <= widget.index) return 0;
    return rounds[widget.index].group ?? 0;
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<LeagueEventProvider>(
      builder: (context, value, _) {
        final Map<int, List<LeaguePlayer>> byGroup = {};
        for (final player in value.checkedInPlayers) {
          byGroup.putIfAbsent(_groupOf(player), () => []).add(player);
        }
        // Keep groups that were just emptied by a move, so they stay a place
        // to drop players back into.
        final List<int> groups = {
          ...value.groupNumbers.where((g) => g > 0),
          ...byGroup.keys.where((g) => g > 0),
        }.toList()..sort();
        final List<LeaguePlayer> unassigned = byGroup[0] ?? const [];

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(child: AppText.heading2('Groups')),
                AppText.bodySmall(
                  'Hold to drag, or tap to move',
                  color: context.appColors.textMuted,
                ),
              ],
            ),
            const VerticalGap.small(),
            _GroupCard(
              title: 'Unassigned',
              players: unassigned,
              highlight: unassigned.isNotEmpty,
              onAccept: (uid) => _move(value, uid, 0),
              onTapPlayer: (p) => _showMoveSheet(value, p, groups),
            ),
            const VerticalGap.small(),
            if (groups.isEmpty)
              Padding(
                padding: context.appDimensions.paddingCard,
                child: AppText.bodySmall(
                  'No groups yet. Create groups above.',
                  textAlign: TextAlign.center,
                  color: context.appColors.textMuted,
                ),
              )
            else
              LayoutBuilder(
                builder: (context, constraints) {
                  final int columns = max(
                    1,
                    ((constraints.maxWidth + _cardSpacing) /
                            (_minCardWidth + _cardSpacing))
                        .floor(),
                  );
                  final double cardWidth =
                      (constraints.maxWidth - _cardSpacing * (columns - 1)) /
                      columns;
                  return Wrap(
                    spacing: _cardSpacing,
                    runSpacing: _cardSpacing,
                    children: [
                      for (final int g in groups)
                        SizedBox(
                          width: cardWidth,
                          child: _GroupCard(
                            title: 'Group $g',
                            players: byGroup[g] ?? const [],
                            onAccept: (uid) => _move(value, uid, g),
                            onTapPlayer: (p) =>
                                _showMoveSheet(value, p, groups),
                          ),
                        ),
                    ],
                  );
                },
              ),
          ],
        );
      },
    );
  }

  Future<void> _move(LeagueEventProvider value, String uid, int group) {
    return value.updatePlayerGroup(uid, group, widget.index);
  }

  Future<void> _showMoveSheet(
    LeagueEventProvider value,
    LeaguePlayer player,
    List<int> groups,
  ) async {
    final String? uid = player.uid;
    if (uid == null) return;
    final int current = _groupOf(player);
    final int newGroup = groups.isEmpty ? 1 : groups.last + 1;

    final int? target = await showModalBottomSheet<int>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            Padding(
              padding: context.appDimensions.paddingPage,
              child: AppText.heading2('Move ${player.displayName ?? 'player'}'),
            ),
            for (final int g in groups)
              if (g != current)
                ListTile(
                  leading: const Icon(Icons.group_outlined),
                  title: AppText.body('Group $g'),
                  onTap: () => Navigator.of(sheetContext).pop(g),
                ),
            ListTile(
              leading: const Icon(Icons.group_add_outlined),
              title: AppText.body('New group ($newGroup)'),
              onTap: () => Navigator.of(sheetContext).pop(newGroup),
            ),
            if (current != 0)
              ListTile(
                leading: const Icon(Icons.person_remove_outlined),
                title: AppText.body('Unassigned'),
                onTap: () => Navigator.of(sheetContext).pop(0),
              ),
          ],
        ),
      ),
    );
    if (target == null) return;
    await _move(value, uid, target);
  }
}

class _GroupCard extends StatefulWidget {
  const _GroupCard({
    required this.title,
    required this.players,
    required this.onAccept,
    required this.onTapPlayer,
    this.highlight = false,
  });

  final String title;
  final List<LeaguePlayer> players;
  final ValueChanged<String> onAccept;
  final ValueChanged<LeaguePlayer> onTapPlayer;

  /// Draws the card in the warning colour, for players who still need a group.
  final bool highlight;

  @override
  State<_GroupCard> createState() => _GroupCardState();
}

class _GroupCardState extends State<_GroupCard> {
  bool _hovering = false;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final dimensions = context.appDimensions;
    final Color borderColor = _hovering
        ? colors.success
        : widget.highlight
        ? colors.warning
        : colors.textPrimary.withValues(alpha: 0.1);

    return DragTarget<String>(
      onWillAcceptWithDetails: (_) {
        setState(() => _hovering = true);
        return true;
      },
      onLeave: (_) => setState(() => _hovering = false),
      onAcceptWithDetails: (details) {
        setState(() => _hovering = false);
        widget.onAccept(details.data);
      },
      builder: (context, _, _) => AnimatedContainer(
        duration: const Duration(milliseconds: 120),
        padding: dimensions.paddingSmall,
        decoration: BoxDecoration(
          color: widget.highlight
              ? colors.warning.withValues(alpha: 0.12)
              : colors.surface,
          borderRadius: BorderRadius.circular(dimensions.radiusCard),
          border: Border.all(color: borderColor, width: _hovering ? 2 : 1),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AppText.bodySmall(
              '${widget.title} · ${widget.players.length}',
              fontWeight: FontWeight.bold,
            ),
            if (widget.players.isEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: AppText.bodySmall(
                  'Drop players here',
                  color: colors.textMuted,
                ),
              ),
            for (final LeaguePlayer player in widget.players)
              if (player.uid != null)
                LongPressDraggable<String>(
                  data: player.uid!,
                  hapticFeedbackOnStart: true,
                  feedback: Material(
                    type: MaterialType.transparency,
                    child: SizedBox(
                      width: 180,
                      child: _PlayerChip(player: player, lifted: true),
                    ),
                  ),
                  childWhenDragging: Opacity(
                    opacity: 0.4,
                    child: _PlayerChip(player: player),
                  ),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(dimensions.radiusSmall),
                    onTap: () => widget.onTapPlayer(player),
                    child: _PlayerChip(player: player),
                  ),
                ),
          ],
        ),
      ),
    );
  }
}

class _PlayerChip extends StatelessWidget {
  const _PlayerChip({required this.player, this.lifted = false});

  final LeaguePlayer player;
  final bool lifted;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return Container(
      margin: const EdgeInsets.only(top: 4),
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
      decoration: BoxDecoration(
        color: lifted ? colors.surface : colors.background,
        borderRadius: BorderRadius.circular(context.appDimensions.radiusSmall),
        border: lifted ? Border.all(color: colors.success) : null,
      ),
      child: Row(
        children: [
          Icon(Icons.drag_indicator, size: 16, color: colors.textMuted),
          const HorizontalGap.tiny(),
          Expanded(
            child: AppText.bodySmall(
              player.displayName ?? '',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}
