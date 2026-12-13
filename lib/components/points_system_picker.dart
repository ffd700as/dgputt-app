import 'package:dgputt/components/full_width_toggle_buttons.dart';
import 'package:dgputt/components/info_header.dart';
import 'package:dgputt/components/number_dropdown_field.dart';
import 'package:dgputt/design_system/app_button.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/models/points_system.dart';
import 'package:dgputt/screens/league/views/league/components/edit_league/custom_points/custom_points_screen.dart';
import 'package:flutter/material.dart';

/// Lets a league admin pick how events turn into standings points: the
/// standard Formula 1 table or their own. Used by create and edit league.
class PointsSystemPicker extends StatelessWidget {
  const PointsSystemPicker({
    super.key,
    required this.value,
    required this.onChanged,
    this.showHeader = true,
  });

  final PointsSystem value;
  final ValueChanged<PointsSystem> onChanged;
  final bool showHeader;

  Future<void> _edit(BuildContext context) async {
    final PointsSystem? edited = await Navigator.of(context).push(
      MaterialPageRoute<PointsSystem>(
        builder: (_) => CustomPointsScreen(initial: value),
      ),
    );
    if (edited != null) onChanged(edited);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (showHeader) ...[
          const InfoHeader(
            text: 'Points system',
            dialogContent:
                'How events turn into standings points.\nStandard gives 25, 18, 15, 12, 10, 8, 6, 4, 2 and 1 points to the top ten, like Formula 1.\nThe minimum is the least anyone gets for finishing an event. Custom lets you set the points yourself.',
          ),
          const VerticalGap.tiny(),
        ],
        FullWidthToggleButtons<PointsSystemKind>(
          values: const [PointsSystemKind.standard, PointsSystemKind.custom],
          selected: value.kind,
          labelOf: (PointsSystemKind kind) =>
              kind == PointsSystemKind.standard ? 'Standard' : 'Custom',
          onChanged: (PointsSystemKind picked) {
            final PointsSystem next = value.copyWith(kind: picked);
            onChanged(next);
            // A custom system with no table yet has nothing to show, so go
            // straight to building one.
            if (next.isCustom && next.customPoints.isEmpty) _edit(context);
          },
        ),
        const VerticalGap.small(),
        if (value.isCustom) ...[
          Row(
            children: [
              Expanded(child: AppText.bodySmall(value.summary)),
              AppButton.outlined(
                label: 'Edit',
                size: AppButtonSize.compact,
                onPressed: () => _edit(context),
              ),
            ],
          ),
        ] else ...[
          NumberDropdownField(
            label: 'Minimum points',
            value: value.floor,
            min: 0,
            max: PointsSystem.maxFloor,
            onChanged: (int floor) => onChanged(value.copyWith(floor: floor)),
          ),
        ],
        const VerticalGap.small(),
      ],
    );
  }
}
