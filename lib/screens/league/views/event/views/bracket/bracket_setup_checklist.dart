import 'package:dgputt/components/error_snackbar.dart';
import 'package:dgputt/models/league_event_enums.dart';
import 'package:dgputt/providers/league_event_provider.dart';
import 'package:dgputt/screens/league/views/event/shared/td_tools/td_setup_checklist.dart';
import 'package:dgputt/screens/league/views/event/shared/td_tools/td_setup_steps.dart';
import 'package:material_ui/material_ui.dart';

/// A bracket before it starts, as the shared setup checklist: check in, make
/// teams (doubles), draw the bracket, start. How to seed is picked inside the
/// draw step, where the old flow asked in a dialog after tapping Generate.
class BracketSetupChecklist extends StatefulWidget {
  const BracketSetupChecklist({
    super.key,
    required this.value,
    required this.rounds,
    required this.sideName,
  });

  final LeagueEventProvider value;

  /// The bracket's rounds as parsed from the database; empty until drawn.
  final List<Map<String, dynamic>> rounds;

  /// A match side's display name, side being 'A' or 'B'.
  final String Function(Map<String, dynamic> match, String side) sideName;

  @override
  State<BracketSetupChecklist> createState() => _BracketSetupChecklistState();
}

class _BracketSetupChecklistState extends State<BracketSetupChecklist> {
  BracketDrawMode _mode = BracketDrawMode.rating;
  bool _drawing = false;

  Future<void> _draw() async {
    if (_drawing) return;
    setState(() => _drawing = true);
    try {
      await widget.value.generateBracket(drawMode: _mode);
    } catch (e) {
      if (mounted) showErrorSnackbar('Draw failed', e.toString(), context);
    } finally {
      if (mounted) setState(() => _drawing = false);
    }
  }

  static String _modeLabel(BracketDrawMode mode) => switch (mode) {
    BracketDrawMode.rating => 'by rating',
    BracketDrawMode.random => 'at random',
    BracketDrawMode.placement => 'by placement',
  };

  @override
  Widget build(BuildContext context) {
    final LeagueEventProvider value = widget.value;
    final bool doubles = value.isDoubles;
    final bool drawn = widget.rounds.isNotEmpty;
    final bool canPlacement = value.canSeedBracketByPlacement;
    if (_mode == BracketDrawMode.placement && !canPlacement) {
      _mode = BracketDrawMode.rating;
    }

    final int entrants = doubles
        ? value.checkedInTeams.length
        : value.checkedInPlayers.length;
    int size = 1;
    while (size < entrants) {
      size *= 2;
    }
    final int byes = entrants < 2 ? 0 : size - entrants;
    final String unit = doubles ? 'teams' : 'players';
    final String byeText = byes == 0
        ? '$entrants $unit: no byes.'
        : _mode == BracketDrawMode.random
        ? '$entrants $unit: $byes ${byes == 1 ? 'bye' : 'byes'}, spread '
              'across the draw.'
        : '$entrants $unit: $byes ${byes == 1 ? 'bye goes' : 'byes go'} to '
              'the top seeds.';

    final List<Map<String, dynamic>> firstMatches = drawn
        ? [
            for (final dynamic m
                in (widget.rounds.first['matches'] as List<dynamic>? ??
                    const []))
              if (m is Map) Map<String, dynamic>.from(m),
          ]
        : const [];

    void pick(BracketDrawMode mode) => setState(() => _mode = mode);

    return TdSetupChecklist(
      readySubtitle:
          'The bracket is drawn. Redraw it any time before the first score.',
      steps: [
        TdSetupSteps.checkIn(context, value, minimum: doubles ? 4 : 2),
        if (doubles) TdSetupSteps.teams(context, value),
        TdSetupStep(
          title: 'Draw the bracket',
          done: drawn,
          doneText:
              '${firstMatches.length} first-round '
              '${firstMatches.length == 1 ? 'match' : 'matches'}',
          currentText: '$byeText Players who check in later are not in it.',
          waitText: doubles
              ? 'Needs teams first'
              : 'Needs players checked in first',
          editLabel: 'Redraw',
          onEdit: _draw,
          inline: Column(
            children: [
              TdSetupOption(
                title: 'By putting rating',
                subtitle: doubles
                    ? 'Teams rank on their players\' average. The strongest '
                          'meet as late as possible.'
                    : 'The strongest players meet as late as possible.',
                badge: 'Recommended',
                selected: _mode == BracketDrawMode.rating,
                onTap: () => pick(BracketDrawMode.rating),
              ),
              TdSetupOption(
                title: 'Random',
                subtitle: 'A plain shuffle. No seeds.',
                selected: _mode == BracketDrawMode.random,
                onTap: () => pick(BracketDrawMode.random),
              ),
              TdSetupOption(
                title: 'By placement',
                subtitle: canPlacement
                    ? 'Ranked by where players finished in the event they '
                          'were copied from.'
                    : 'Not available: nobody was copied from an earlier '
                          'event.',
                selected: _mode == BracketDrawMode.placement,
                onTap: canPlacement
                    ? () => pick(BracketDrawMode.placement)
                    : null,
              ),
            ],
          ),
          action: TdSetupAction(
            label: 'Draw bracket ${_modeLabel(_mode)}',
            icon: Icons.account_tree,
            isLoading: _drawing,
            onPressed: _draw,
          ),
        ),
        TdSetupSteps.start(value, waitText: 'Needs the bracket first'),
      ],
      below: drawn
          ? TdSetupMatchList(
              title: 'First round',
              matches: [
                for (final m in firstMatches)
                  (widget.sideName(m, 'A'), widget.sideName(m, 'B')),
              ],
            )
          : null,
    );
  }
}
