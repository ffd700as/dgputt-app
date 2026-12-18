import 'dart:math';

import 'package:dgputt/components/error_snackbar.dart';
import 'package:dgputt/components/full_width_toggle_buttons.dart';
import 'package:dgputt/components/success_snackbar.dart';
import 'package:dgputt/design_system/app_button.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/horizontal_gap.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/models/league_models.dart';
import 'package:dgputt/providers/league_event_provider.dart';
import 'package:dgputt/screens/league/views/event/components/td_tools/group_setup/group_setup_confirm.dart';
import 'package:dgputt/screens/league/views/event/components/td_tools/group_setup/group_setup_groups.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// How groups are drawn. "Same as last round" is not a method here: it is a
/// shortcut, because it copies the previous groups and ignores group size.
enum _GroupMethod {
  random('Random', 'Random', 'Players are shuffled into groups at random.'),
  ranked(
    'Ranked',
    'Ranked',
    'Players with similar standings are grouped together.',
  ),
  mixUp(
    'Mix up',
    'Rearranged',
    'Players are grouped with people they have played with least.',
  );

  const _GroupMethod(this.label, this.generatingType, this.description);

  final String label;

  /// The value the grouping service expects.
  final String generatingType;
  final String description;
}

class GroupSetupBody extends StatefulWidget {
  final int index;
  const GroupSetupBody({super.key, required this.index});

  @override
  State<GroupSetupBody> createState() => _GroupSetupBodyState();
}

class _GroupSetupBodyState extends State<GroupSetupBody> {
  /// Null until the admin touches the stepper; until then the size follows
  /// last round's groups (or a default of 4).
  int? _playersPerGroup;
  _GroupMethod _method = _GroupMethod.random;
  bool _busy = false;

  bool get _isFirstRound => widget.index == 0;

  @override
  Widget build(BuildContext context) {
    return Consumer<LeagueEventProvider>(
      builder: (context, value, _) {
        final bool isDoubles = value.isDoubles;
        final int unitCount = _roster(value).length;
        final int step = isDoubles ? 2 : 1;
        final int maxSize = max(step, unitCount * step);
        final int? previousSize = _previousRoundPlayersPerGroup(value);
        final int size = _clampSize(
          _playersPerGroup ?? previousSize ?? 4,
          step: step,
          maxSize: maxSize,
        );
        final bool hasGroups = _hasGroups(value);
        final _GroupMethod method = _isFirstRound
            ? _GroupMethod.random
            : _method;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _SavesAutomaticallyNote(),
            const VerticalGap.small(),
            _CheckedInSummary(
              checkedIn: value.checkedInPlayers.length,
              total: value.players.length,
              teams: isDoubles ? unitCount : null,
            ),
            const VerticalGap.medium(),
            AppText.label('Shortcuts', color: context.appColors.textMuted),
            const VerticalGap.small(),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                AppButton.outlined(
                  label: 'All in one group',
                  icon: Icons.groups_outlined,
                  size: AppButtonSize.compact,
                  disabled: _busy,
                  onPressed: () => _generate(
                    value,
                    size: maxSize,
                    generatingType: _GroupMethod.random.generatingType,
                  ),
                ),
                if (!_isFirstRound && previousSize != null)
                  AppButton.outlined(
                    label: 'Same as round ${widget.index}',
                    icon: Icons.copy_all_outlined,
                    size: AppButtonSize.compact,
                    disabled: _busy,
                    onPressed: () => _generate(
                      value,
                      size: previousSize,
                      generatingType: 'Same',
                    ),
                  ),
              ],
            ),
            const VerticalGap.large(),
            AppText.label(
              isDoubles
                  ? 'Players per group (teams of 2)'
                  : 'Players per group',
              color: context.appColors.textMuted,
            ),
            const VerticalGap.small(),
            Row(
              children: [
                _SizeStepper(
                  value: size,
                  canDecrease: size - step >= step,
                  canIncrease: size + step <= maxSize,
                  onChanged: (delta) =>
                      setState(() => _playersPerGroup = size + delta * step),
                ),
                const HorizontalGap.medium(),
                Expanded(
                  child: AppText.body(
                    _previewText(unitCount, size, isDoubles),
                    textAlign: TextAlign.end,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
            const VerticalGap.large(),
            AppText.label('Method', color: context.appColors.textMuted),
            const VerticalGap.small(),
            if (_isFirstRound)
              AppText.bodySmall(
                'Round 1 groups are random. Ranked and mix up open from '
                'round 2.',
                color: context.appColors.textMuted,
              )
            else ...[
              FullWidthToggleButtons<_GroupMethod>(
                values: _GroupMethod.values,
                selected: method,
                labelOf: (m) => m.label,
                onChanged: (m) => setState(() => _method = m),
              ),
              const VerticalGap.tiny(),
              AppText.bodySmall(
                method.description,
                color: context.appColors.textMuted,
              ),
            ],
            const VerticalGap.medium(),
            AppButton.primary(
              label: hasGroups ? 'Regenerate groups' : 'Create groups',
              icon: hasGroups ? Icons.refresh : Icons.groups,
              width: double.infinity,
              isLoading: _busy,
              onPressed: () => _generate(
                value,
                size: size,
                generatingType: method.generatingType,
              ),
            ),
            const VerticalGap.large(),
            GroupSetupGroups(index: widget.index),
            const VerticalGap.medium(),
          ],
        );
      },
    );
  }

  List<LeaguePlayer> _roster(LeagueEventProvider value) =>
      value.isDoubles ? value.checkedInTeams : value.checkedInPlayers;

  int _clampSize(int size, {required int step, required int maxSize}) {
    int clamped = size.clamp(step, maxSize);
    if (step == 2 && clamped.isOdd) clamped -= 1;
    return max(step, clamped);
  }

  bool _hasGroups(LeagueEventProvider value) {
    return value.checkedInPlayers.any((player) {
      final rounds = player.rounds;
      if (rounds == null || rounds.length <= widget.index) return false;
      return (rounds[widget.index].group ?? 0) > 0;
    });
  }

  /// "4 groups of 4", or "2 groups of 4, 1 of 3" when it does not divide
  /// evenly. The grouping service deals players out round-robin, so group
  /// sizes never differ by more than one.
  String _previewText(int unitCount, int size, bool isDoubles) {
    if (unitCount == 0) return 'No one to group yet';
    final String unit = isDoubles ? ' teams' : '';
    final int unitsPerGroup = isDoubles ? max(1, size ~/ 2) : size;
    final int groups = (unitCount / min(unitsPerGroup, unitCount)).ceil();
    if (groups <= 1) return '1 group of $unitCount$unit';
    final int base = unitCount ~/ groups;
    final int larger = unitCount % groups;
    if (larger == 0) return '$groups groups of $base$unit';
    return '$larger of ${base + 1}, ${groups - larger} of $base$unit';
  }

  Future<void> _generate(
    LeagueEventProvider value, {
    required int size,
    required String generatingType,
  }) async {
    if (_busy) return;
    if (_hasGroups(value)) {
      final bool confirmed = await confirmGroupAction(
        context,
        title: 'Replace current groups?',
        message:
            'Round ${widget.index + 1} already has groups. New groups replace '
            'them, including any players you moved by hand.',
        confirmLabel: 'Replace',
      );
      if (!confirmed || !mounted) return;
    }

    final List<LeaguePlayer> roster = _roster(value);
    final int unitCount = roster.length;
    if (unitCount == 0) return;
    final int unitsPerGroup = (value.isDoubles ? size ~/ 2 : size).clamp(
      1,
      unitCount,
    );
    final int fullGroups = unitCount ~/ unitsPerGroup;
    final int remaining = unitCount % unitsPerGroup;
    final int totalGroups = fullGroups + (remaining > 0 ? 1 : 0);

    setState(() {
      _busy = true;
      _playersPerGroup = size;
    });
    try {
      await value.generateGroups(
        unitCount,
        fullGroups,
        remaining,
        totalGroups,
        unitsPerGroup,
        widget.index,
        generatingType,
        groupPlayers: roster,
      );
      if (mounted) {
        showSuccessSnackbar(
          'Groups ready',
          'Round ${widget.index + 1} groups are saved.',
          context,
        );
      }
    } catch (e) {
      if (mounted) {
        showErrorSnackbar(
          'Groups not saved',
          'Something went wrong. Try again.',
          context,
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Largest group size in the previous round, counted in players. Null in
  /// round 1 or when the previous round had no groups.
  int? _previousRoundPlayersPerGroup(LeagueEventProvider provider) {
    if (_isFirstRound) return null;
    final int previous = widget.index - 1;
    final Map<int, Set<String>> members = {};
    for (final player in provider.checkedInPlayers) {
      final rounds = player.rounds;
      if (rounds == null || rounds.length <= previous) continue;
      final int group = rounds[previous].group ?? 0;
      if (group <= 0) continue;
      final String key = provider.isDoubles && (player.pairId ?? '').isNotEmpty
          ? player.pairId!
          : (player.uid ?? '');
      if (key.isEmpty) continue;
      members.putIfAbsent(group, () => <String>{}).add(key);
    }
    if (members.isEmpty) return null;
    final int largest = members.values.map((s) => s.length).reduce(max);
    return provider.isDoubles ? largest * 2 : largest;
  }
}

class _SavesAutomaticallyNote extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final Color muted = context.appColors.textMuted;
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(Icons.cloud_done_outlined, size: 16, color: muted),
        const HorizontalGap.tiny(),
        AppText.bodySmall('Changes save automatically', color: muted),
      ],
    );
  }
}

class _CheckedInSummary extends StatelessWidget {
  const _CheckedInSummary({
    required this.checkedIn,
    required this.total,
    this.teams,
  });

  final int checkedIn;
  final int total;

  /// Number of checked-in teams, for doubles events.
  final int? teams;

  @override
  Widget build(BuildContext context) {
    final int missing = total - checkedIn;
    return Container(
      padding: context.appDimensions.paddingCard,
      decoration: BoxDecoration(
        color: context.appColors.surface,
        borderRadius: BorderRadius.circular(context.appDimensions.radiusCard),
      ),
      child: Row(
        children: [
          Icon(Icons.how_to_reg_outlined, color: context.appColors.textMuted),
          const HorizontalGap.small(),
          Expanded(
            child: AppText.body(
              teams == null
                  ? '$checkedIn of $total checked in'
                  : '$checkedIn of $total checked in · $teams teams',
            ),
          ),
          if (missing > 0)
            AppText.bodySmall(
              '$missing not here',
              color: context.appColors.warning,
            ),
        ],
      ),
    );
  }
}

class _SizeStepper extends StatelessWidget {
  const _SizeStepper({
    required this.value,
    required this.canDecrease,
    required this.canIncrease,
    required this.onChanged,
  });

  final int value;
  final bool canDecrease;
  final bool canIncrease;

  /// Called with -1 or +1.
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: context.appColors.surface,
        borderRadius: BorderRadius.circular(context.appDimensions.radiusButton),
        border: Border.all(
          color: context.appColors.textPrimary.withValues(alpha: 0.2),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            tooltip: 'Fewer players per group',
            icon: const Icon(Icons.remove),
            onPressed: canDecrease ? () => onChanged(-1) : null,
          ),
          ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 32),
            child: AppText.heading2('$value', textAlign: TextAlign.center),
          ),
          IconButton(
            tooltip: 'More players per group',
            icon: const Icon(Icons.add),
            onPressed: canIncrease ? () => onChanged(1) : null,
          ),
        ],
      ),
    );
  }
}
