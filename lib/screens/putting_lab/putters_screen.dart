import 'package:dgputt/design_system/app_button.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/horizontal_gap.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/models/battle_record.dart';
import 'package:dgputt/models/putter.dart';
import 'package:dgputt/providers/putting_lab/putting_lab_provider.dart';
import 'package:dgputt/providers/setting_provider.dart';
import 'package:dgputt/screens/putting_lab/add_putter_screen.dart';
import 'package:dgputt/screens/putting_lab/putter_stats_screen.dart';
import 'package:dgputt/screens/putting_lab/widgets/lab_widgets.dart';
import 'package:dgputt/screens/putting_lab/widgets/putting_lab_app_bar.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// Everything the player putts with, best in battles first.
class PuttersScreen extends StatefulWidget {
  const PuttersScreen({super.key});

  @override
  State<PuttersScreen> createState() => _PuttersScreenState();
}

class _PuttersScreenState extends State<PuttersScreen> {
  int? _distance;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<PuttingLabProvider>().load();
    });
  }

  @override
  Widget build(BuildContext context) {
    final PuttingLabProvider lab = context.watch<PuttingLabProvider>();
    return Scaffold(
      appBar: const PuttingLabAppBar(title: 'your putters'),
      body: SafeArea(
        child: lab.loaded
            ? _content(lab)
            : lab.failed
            ? LabLoadFailed(what: 'your putters', onRetry: lab.load)
            : const Center(child: CircularProgressIndicator.adaptive()),
      ),
    );
  }

  /// Rates only compare from the same distance, so there is always one. The
  /// one with the most battles, until the player picks another.
  int? _shown(Map<int, int> battles) {
    if (battles.containsKey(_distance)) return _distance;
    int? most;
    battles.forEach((int distance, int count) {
      if (most == null || count > battles[most]!) most = distance;
    });
    return most;
  }

  Widget _content(PuttingLabProvider lab) {
    final List<String> ladder = context.watch<SettingsProvider>().dst;
    final Map<int, int> battles = {};
    for (final BattleRecord b in lab.battles) {
      if (b.names.isNotEmpty) continue; // Not between putters.
      battles.update(b.distanceIndex, (int n) => n + 1, ifAbsent: () => 1);
    }
    final int? distance = _shown(battles);
    final List<(Putter, PutterStats)> rows = [
      for (final Putter p in lab.putters)
        (p, PutterStats(p.id, lab.battles, distanceIndex: distance)),
    ]..sort((a, b) => (b.$2.rate ?? -1).compareTo(a.$2.rate ?? -1));
    final List<Putter> retired = [
      for (final Putter p in lab.allPutters)
        if (p.retired) p,
    ];

    return LabPage(
      buttons: [
        AppButton.primary(
          label: 'Add a putter',
          icon: Icons.add,
          onPressed: () => Navigator.push(
            context,
            MaterialPageRoute<String>(
              builder: (_) =>
                  AddPutterScreen(catalog: lab.catalog, onAdd: lab.addPutter),
            ),
          ),
        ),
      ],
      children: [
        if (distance != null) ...[
          LabPulldown<int>(
            label: 'Hit rate in battles from',
            values: battles.keys.toList()..sort(),
            selected: distance,
            labelOf: (int d) => ladder[d],
            onSelected: (int d) => setState(() => _distance = d),
          ),
          const VerticalGap.medium(),
        ],
        if (rows.isEmpty)
          AppText.body(
            'Add the putters you own to see how they do in battles.',
          ),
        for (final (Putter putter, PutterStats stats) in rows)
          Padding(
            padding: EdgeInsets.only(bottom: context.appSpacing.verticalSm),
            child: _PutterRow(putter: putter, stats: stats),
          ),
        if (retired.isNotEmpty) ...[
          const VerticalGap.medium(),
          AppText.heading2('Retired'),
          const VerticalGap.small(),
          for (final Putter p in retired)
            Padding(
              padding: EdgeInsets.only(bottom: context.appSpacing.verticalSm),
              child: _PutterRow(
                putter: p,
                stats: PutterStats(p.id, lab.battles, distanceIndex: distance),
              ),
            ),
        ],
      ],
    );
  }
}

class _PutterRow extends StatelessWidget {
  const _PutterRow({required this.putter, required this.stats});

  final Putter putter;
  final PutterStats stats;

  @override
  Widget build(BuildContext context) {
    final Color lab = context.gameColors.puttingLab;
    final double? rate = stats.rate;
    return Material(
      color: context.appColors.surface,
      borderRadius: BorderRadius.circular(context.appDimensions.radiusCard),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute<void>(
            builder: (_) => PutterStatsScreen(putterId: putter.id),
          ),
        ),
        child: Stack(
          children: [
            Positioned.fill(
              child: Align(
                alignment: Alignment.centerLeft,
                child: FractionallySizedBox(
                  widthFactor: rate ?? 0,
                  heightFactor: 1,
                  child: ColoredBox(color: lab.withValues(alpha: 0.14)),
                ),
              ),
            ),
            Padding(
              padding: context.appDimensions.paddingCard,
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        AppText.body(
                          putter.shortName,
                          fontWeight: FontWeight.bold,
                        ),
                        AppText.bodySmall(putter.details),
                      ],
                    ),
                  ),
                  if (stats.titles > 0) ...[
                    Icon(
                      Icons.emoji_events,
                      size: 18,
                      color: lab,
                      semanticLabel: 'Titles',
                    ),
                    const HorizontalGap.tiny(),
                    AppText.body(
                      '${stats.titles}',
                      fontWeight: FontWeight.w600,
                    ),
                  ],
                  const HorizontalGap.medium(),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      AppText.heading2(rate == null ? '-' : labPercent(rate)),
                      AppText.label(
                        rate == null
                            ? 'no battles'
                            : labCount(stats.putts, 'putt'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
