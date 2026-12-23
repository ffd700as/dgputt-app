import 'package:dgputt/components/games/share/share_sheet.dart';
import 'package:dgputt/design_system/app_button.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/horizontal_gap.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/models/battle_entry.dart';
import 'package:dgputt/models/battle_record.dart';
import 'package:dgputt/providers/profile_provider.dart';
import 'package:dgputt/providers/putting_lab/putting_lab_provider.dart';
import 'package:dgputt/providers/setting_provider.dart';
import 'package:dgputt/screens/putting_lab/battle_screen.dart';
import 'package:dgputt/screens/putting_lab/experiment_setup_screen.dart';
import 'package:dgputt/screens/putting_lab/widgets/battle_names.dart';
import 'package:dgputt/screens/putting_lab/widgets/lab_share_card.dart';
import 'package:dgputt/screens/putting_lab/widgets/putting_lab_app_bar.dart';
import 'package:dgputt/services/countries/countries.dart';
import 'package:dgputt/services/putting_lab/putter_battle.dart';
import 'package:dgputt/services/putting_lab/putting_lab_service.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// The champion and the final standings. Saves the battle when it opens, if it
/// has just been putted.
class BattleResultScreen extends StatefulWidget {
  const BattleResultScreen({
    super.key,
    required this.record,
    required this.entries,
    required this.service,
    this.battle,
  });

  final BattleRecord record;
  final Map<String, BattleEntry> entries;
  final PuttingLabService service;

  /// The battle to save. Null for one that was finished earlier.
  final PutterBattle? battle;

  @override
  State<BattleResultScreen> createState() => _BattleResultScreenState();
}

enum _Saving { busy, done, failed }

class _BattleResultScreenState extends State<BattleResultScreen> {
  late _Saving _saving = widget.battle == null ? _Saving.done : _Saving.busy;

  @override
  void initState() {
    super.initState();
    if (widget.battle case final PutterBattle battle) _save(battle);
  }

  Future<void> _save(PutterBattle battle) async {
    try {
      await context.read<PuttingLabProvider>().finishBattle(widget.service, (
        id: widget.record.id,
        battle: battle,
      ));
      _saving = _Saving.done;
    } catch (e) {
      debugPrint('Putter battle not saved: $e');
      _saving = _Saving.failed;
    }
    if (mounted) setState(() {});
  }

  void _retry() {
    setState(() => _saving = _Saving.busy);
    _save(widget.battle!);
  }

  /// The two an experiment should tell apart.
  List<String> get _topTwo => [
    for (final BattleStanding s in widget.record.standings.take(2)) s.putterId,
  ];

  void _settle() => Navigator.push(
    context,
    MaterialPageRoute<void>(
      builder: (_) => ExperimentSetupScreen(
        parameter: widget.record.parameter,
        putterIds: widget.record.names.isEmpty ? _topTwo : const [],
        names: [for (final String id in _topTwo) ?widget.record.names[id]],
        distanceIndex: widget.record.distanceIndex,
      ),
    ),
  );

  /// Nothing is shared until the player picks where to.
  void _share(String distance) => ShareSheet.forCard(
    context,
    card: LabShareCard(
      title: widget.record.parameter.battleTitle,
      subtitle: 'Hits out of ${widget.record.rounds} from $distance',
      rows: [
        for (final BattleStanding s in widget.record.standings)
          (
            entry: widget.entries[s.putterId]!,
            place: s.place,
            part: s.hits / widget.record.rounds,
            value: '${s.hits}',
          ),
      ],
      date: DateTime.fromMillisecondsSinceEpoch(widget.record.finishedAt),
      flag: getCountryFlag(context.read<ProfileProvider>().country ?? ''),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final BattleRecord battle = widget.record;
    final colors = context.appColors;
    final BorderRadius radius = BorderRadius.circular(
      context.appDimensions.radiusCard,
    );
    final String distance = context
        .watch<SettingsProvider>()
        .dst[battle.distanceIndex];
    final List<BattleStanding> standings = battle.standings;
    final bool shared = battle.champions.length > 1;

    return PopScope(
      canPop: _saving != _Saving.busy,
      child: Scaffold(
        appBar: PuttingLabAppBar(
          title: battle.parameter.battleTitle.toLowerCase(),
        ),
        body: SafeArea(
          child: Column(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  padding: context.appDimensions.paddingPage,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Container(
                        padding: context.appDimensions.paddingCard,
                        decoration: BoxDecoration(
                          color: Color.alphaBlend(
                            colors.success.withValues(alpha: 0.12),
                            colors.surface,
                          ),
                          borderRadius: radius,
                        ),
                        child: Column(
                          children: [
                            Icon(
                              Icons.emoji_events,
                              size: 52,
                              color: colors.success,
                            ),
                            const VerticalGap.small(),
                            AppText.heading1(
                              championsLine(battle, widget.entries),
                              textAlign: TextAlign.center,
                            ),
                            const VerticalGap.small(),
                            AppText.body(
                              '${standings.first.hits} of ${battle.rounds} '
                              '${shared ? 'each ' : ''}from $distance. '
                              'A fun result, not proof.',
                              textAlign: TextAlign.center,
                            ),
                          ],
                        ),
                      ),
                      const VerticalGap.medium(),
                      Container(
                        padding: context.appDimensions.paddingCard,
                        decoration: BoxDecoration(
                          color: colors.surface,
                          borderRadius: radius,
                        ),
                        child: Column(
                          children: [
                            for (final BattleStanding s in standings)
                              _ResultRow(
                                entry: widget.entries[s.putterId]!,
                                standing: s,
                                rounds: battle.rounds,
                              ),
                            const Divider(),
                            _TotalRow(
                              label: 'All putts',
                              value:
                                  '${battle.totalHits} of '
                                  '${battle.totalPutts}, '
                                  '${_percent(battle.totalHits / battle.totalPutts)}',
                              bold: true,
                            ),
                            if (widget.battle?.usualRate
                                case final double usual)
                              _TotalRow(
                                label: 'You usually hit',
                                value: '${_percent(usual)} from $distance',
                              ),
                          ],
                        ),
                      ),
                      if (_saving == _Saving.failed) ...[
                        const VerticalGap.medium(),
                        AppText.body(
                          'The battle is not saved yet. Check your '
                          'connection.',
                          color: colors.error,
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              Padding(
                padding: context.appDimensions.paddingPage.copyWith(
                  top: context.appSpacing.verticalSm,
                  bottom: context.appSpacing.verticalSm,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (_saving == _Saving.failed)
                      AppButton.primary(label: 'Save again', onPressed: _retry)
                    else ...[
                      AppButton.primary(
                        label: 'Share the battle',
                        icon: Icons.ios_share,
                        isLoading: _saving == _Saving.busy,
                        onPressed: () => _share(distance),
                      ),
                      if (_topTwo.every(
                        (String id) => !widget.entries[id]!.retired,
                      )) ...[
                        const VerticalGap.small(),
                        AppButton.outlined(
                          label:
                              'Settle it: ${entryNames([for (final String id in _topTwo) widget.entries[id]!]).join(' or ')}',
                          icon: Icons.science,
                          disabled: _saving == _Saving.busy,
                          onPressed: _settle,
                        ),
                      ],
                      if (widget.battle case final PutterBattle last) ...[
                        const VerticalGap.small(),
                        AppButton.text(
                          label: 'Defend the title',
                          icon: Icons.replay,
                          disabled: _saving == _Saving.busy,
                          onPressed: () => Navigator.pushReplacement(
                            context,
                            MaterialPageRoute<void>(
                              builder: (_) => BattleScreen(
                                battle: last.again(),
                                entries: widget.entries,
                                service: widget.service,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ],
                    const VerticalGap.small(),
                    AppButton.text(
                      label: 'Done',
                      disabled: _saving == _Saving.busy,
                      onPressed: () => Navigator.pop(context),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

String _percent(double rate) => '${(100 * rate).round()}%';

/// A line about the whole battle, under the putters.
class _TotalRow extends StatelessWidget {
  const _TotalRow({
    required this.label,
    required this.value,
    this.bold = false,
  });

  final String label;
  final String value;
  final bool bold;

  @override
  Widget build(BuildContext context) {
    final FontWeight? weight = bold ? FontWeight.bold : null;
    return Padding(
      padding: EdgeInsets.symmetric(vertical: context.appSpacing.verticalXs),
      child: Row(
        children: [
          Expanded(child: AppText.bodySmall(label, fontWeight: weight)),
          const HorizontalGap.small(),
          AppText.bodySmall(value, fontWeight: weight),
        ],
      ),
    );
  }
}

class _ResultRow extends StatelessWidget {
  const _ResultRow({
    required this.entry,
    required this.standing,
    required this.rounds,
  });

  final BattleEntry entry;
  final BattleStanding standing;
  final int rounds;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.symmetric(vertical: context.appSpacing.verticalSm),
      child: Row(
        children: [
          ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 24),
            child: AppText.body(
              '${standing.place}',
              fontWeight: FontWeight.bold,
            ),
          ),
          Expanded(
            child: AppText.body(
              entry.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          const HorizontalGap.small(),
          AppText.bodySmall(_percent(standing.hits / rounds)),
          const HorizontalGap.medium(),
          AppText.body('${standing.hits}', fontWeight: FontWeight.bold),
        ],
      ),
    );
  }
}
