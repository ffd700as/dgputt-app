import 'package:dgputt/components/error_snackbar.dart';
import 'package:dgputt/design_system/app_button.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/horizontal_gap.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/models/battle_record.dart';
import 'package:dgputt/models/putter.dart';
import 'package:dgputt/providers/putting_lab/putting_lab_provider.dart';
import 'package:dgputt/providers/setting_provider.dart';
import 'package:dgputt/screens/putting_lab/widgets/lab_widgets.dart';
import 'package:dgputt/screens/putting_lab/widgets/putting_lab_app_bar.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// How one putter does in battles.
class PutterStatsScreen extends StatelessWidget {
  const PutterStatsScreen({super.key, required this.putterId});

  final String putterId;

  static const int _latest = 10;

  Future<void> _change(BuildContext context, Future<void> change) async {
    try {
      await change;
    } catch (e) {
      debugPrint('Putter not changed: $e');
      if (!context.mounted) return;
      showErrorSnackbar(
        'Nothing was changed',
        'Check your connection and try again.',
        context,
      );
    }
  }

  Future<void> _rename(
    BuildContext context,
    PuttingLabProvider lab,
    Putter putter,
  ) async {
    final String? name = await showDialog<String>(
      context: context,
      builder: (_) => _NicknameDialog(putter: putter),
    );
    if (name != null && context.mounted) {
      await _change(context, lab.setNickname(putter.id, name));
    }
  }

  static String _place(int place) => switch (place) {
    1 => '1st',
    2 => '2nd',
    3 => '3rd',
    _ => '${place}th',
  };

  @override
  Widget build(BuildContext context) {
    final PuttingLabProvider lab = context.watch<PuttingLabProvider>();
    final Putter? putter = lab.putter(putterId);
    if (putter == null) return const Scaffold();
    final List<String> ladder = context.watch<SettingsProvider>().dst;
    final PutterStats stats = PutterStats(putterId, lab.battles);

    return Scaffold(
      appBar: PuttingLabAppBar(
        title: putter.shortName,
        actions: [
          IconButton(
            icon: Icon(Icons.edit, color: context.appColors.textPrimary),
            tooltip: 'Nickname',
            onPressed: () => _rename(context, lab, putter),
          ),
        ],
      ),
      body: SafeArea(
        child: LabPage(
          buttons: [
            if (putter.retired)
              AppButton.primary(
                label: 'Bring it back',
                icon: Icons.unarchive,
                onPressed: () => _change(context, lab.bringBack(putterId)),
              )
            else
              AppButton.text(
                label: 'Retire this putter',
                icon: Icons.inventory_2,
                onPressed: () => _change(context, lab.retire(putterId)),
              ),
          ],
          children: [
            AppText.body(putter.details, textAlign: TextAlign.center),
            if (putter.retired)
              AppText.bodySmall(
                'Retired. It is not offered for battles, and keeps what it '
                'has done.',
                textAlign: TextAlign.center,
              ),
            const VerticalGap.medium(),
            LabCard(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final (int value, String label) in [
                    (stats.battles.length, 'battles'),
                    (stats.titles, 'titles'),
                    (stats.hits, 'hits'),
                  ])
                    Expanded(
                      child: Column(
                        children: [
                          FittedBox(child: AppText.heading1('$value')),
                          AppText.bodySmall(label),
                        ],
                      ),
                    ),
                ],
              ),
            ),
            const VerticalGap.large(),
            if (stats.battles.isEmpty)
              AppText.body(
                'Its results show here after its first battle.',
                textAlign: TextAlign.center,
              )
            else ...[
              AppText.heading2('Hit rate by distance'),
              const VerticalGap.small(),
              LabCard(
                child: Column(
                  spacing: context.appSpacing.verticalSm,
                  children: [
                    for (final MapEntry<int, (int, int)> e
                        in stats.byDistance.entries)
                      _DistanceRow(
                        distance: ladder[e.key],
                        hits: e.value.$1,
                        putts: e.value.$2,
                      ),
                  ],
                ),
              ),
              const VerticalGap.large(),
              AppText.heading2('Latest battles'),
              const VerticalGap.small(),
              LabCard(
                child: Column(
                  spacing: context.appSpacing.verticalSm,
                  children: [
                    for (final BattleRecord b in stats.battles.take(_latest))
                      Row(
                        children: [
                          Expanded(
                            child: AppText.bodySmall(
                              '${ladder[b.distanceIndex]}, '
                              '${b.hits.length} putters',
                            ),
                          ),
                          const HorizontalGap.small(),
                          Flexible(
                            child: AppText.bodySmall(
                              '${b.isShared(putterId) ? 'Shared ' : ''}'
                              '${_place(b.placeOf(putterId))}, '
                              '${b.hits[putterId]} of ${b.rounds}',
                              fontWeight: FontWeight.w600,
                              textAlign: TextAlign.end,
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _DistanceRow extends StatelessWidget {
  const _DistanceRow({
    required this.distance,
    required this.hits,
    required this.putts,
  });

  final String distance;
  final int hits;
  final int putts;

  @override
  Widget build(BuildContext context) {
    final Color color = context.gameColors.puttingLab;
    return Row(
      children: [
        Expanded(
          flex: 2,
          child: AppText.bodySmall(distance, fontWeight: FontWeight.w600),
        ),
        Expanded(
          flex: 5,
          child: LinearProgressIndicator(
            value: hits / putts,
            minHeight: 12,
            color: color,
            backgroundColor: color.withValues(alpha: 0.16),
            borderRadius: BorderRadius.circular(
              context.appDimensions.radiusCard,
            ),
          ),
        ),
        Expanded(
          flex: 2,
          child: AppText.bodySmall(
            labPercent(hits / putts),
            fontWeight: FontWeight.bold,
            textAlign: TextAlign.end,
          ),
        ),
        Expanded(
          flex: 3,
          child: AppText.label('$hits of $putts', textAlign: TextAlign.end),
        ),
      ],
    );
  }
}

class _NicknameDialog extends StatefulWidget {
  const _NicknameDialog({required this.putter});

  final Putter putter;

  @override
  State<_NicknameDialog> createState() => _NicknameDialogState();
}

class _NicknameDialogState extends State<_NicknameDialog> {
  late final TextEditingController _name = TextEditingController(
    text: widget.putter.nickname,
  );

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: AppText.heading2('Nickname'),
    content: TextField(
      controller: _name,
      autofocus: true,
      maxLength: 24,
      textCapitalization: TextCapitalization.sentences,
      decoration: InputDecoration(hintText: widget.putter.fullName),
    ),
    actions: [
      AppButton.text(label: 'Cancel', onPressed: () => Navigator.pop(context)),
      AppButton.primary(
        label: 'Save',
        onPressed: () => Navigator.pop(context, _name.text),
      ),
    ],
  );
}
