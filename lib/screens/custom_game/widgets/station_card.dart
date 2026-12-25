import 'package:dgputt/design_system/app_button.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/horizontal_gap.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/models/custom_game.dart';
import 'package:dgputt/models/format_config.dart';
import 'package:material_ui/material_ui.dart';

/// One station in the game editor. Closed it sums the station up; open it
/// has the putts, distance and points.
class StationCard extends StatelessWidget {
  const StationCard({
    super.key,
    required this.index,
    required this.station,
    required this.distances,
    required this.onChanged,
    required this.onRemove,
  });

  final int index;
  final StationDef station;

  /// Standard distance labels in the player's own unit.
  final List<String> distances;

  final ValueChanged<StationDef> onChanged;

  /// Null when this is the only station.
  final VoidCallback? onRemove;

  String get _summary {
    final putts = '${station.putts} ${station.putts == 1 ? 'putt' : 'putts'}';
    final points = station.weight == 1 ? '' : ' · ${station.weight} pts a hit';
    return '${distances[station.distanceIndex!]} · $putts$points';
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final dimensions = context.appDimensions;
    return Card(
      // Keeps the rounded corners when the station is open.
      clipBehavior: Clip.antiAlias,
      child: ExpansionTile(
        key: PageStorageKey('custom_game_station_$index'),
        shape: const Border(),
        leading: CircleAvatar(
          backgroundColor: colors.secondary.withValues(alpha: 0.15),
          child: AppText.body(
            '${index + 1}',
            color: colors.secondary,
            fontWeight: FontWeight.bold,
          ),
        ),
        title: AppText.body(
          'Station ${index + 1}',
          fontWeight: FontWeight.bold,
        ),
        subtitle: AppText.bodySmall(_summary, color: colors.textMuted),
        childrenPadding: dimensions.paddingCard,
        expandedCrossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _Stepper(
            label: 'Putts',
            value: station.putts,
            min: 1,
            max: StationDef.maxPutts,
            onChanged: (v) => onChanged(station.copyWith(putts: v)),
          ),
          _Stepper(
            label: 'Points per hit',
            value: station.weight,
            min: 1,
            max: CustomGame.maxPointsPerHit,
            onChanged: (v) => onChanged(station.copyWith(weight: v)),
          ),
          const VerticalGap.small(),
          DropdownButtonFormField<int>(
            key: ValueKey('distance_${index}_${station.distanceIndex}'),
            initialValue: station.distanceIndex,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Distance'),
            items: [
              for (int i = 0; i < distances.length; i++)
                DropdownMenuItem(value: i, child: AppText.body(distances[i])),
            ],
            onChanged: (v) {
              if (v != null) onChanged(station.copyWith(distanceIndex: v));
            },
          ),
          if (onRemove != null) ...[
            const VerticalGap.small(),
            AppButton.text(
              label: 'Remove station',
              icon: Icons.delete_outline,
              onPressed: onRemove,
            ),
          ],
        ],
      ),
    );
  }
}

class _Stepper extends StatelessWidget {
  const _Stepper({
    required this.label,
    required this.value,
    required this.min,
    required this.max,
    required this.onChanged,
  });

  final String label;
  final int value;
  final int min;
  final int max;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(child: AppText.body(label)),
        IconButton(
          tooltip: 'Fewer: $label',
          icon: const Icon(Icons.remove_circle_outline),
          onPressed: value > min ? () => onChanged(value - 1) : null,
        ),
        const HorizontalGap.tiny(),
        AppText.body('$value', fontWeight: FontWeight.bold),
        const HorizontalGap.tiny(),
        IconButton(
          tooltip: 'More: $label',
          icon: const Icon(Icons.add_circle_outline),
          onPressed: value < max ? () => onChanged(value + 1) : null,
        ),
      ],
    );
  }
}
