import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:material_ui/material_ui.dart';

/// Screen-relative fine-tune direction for the ring origin: [away] is
/// screen-up (farther from the user), [toward] is screen-down.
enum MeasureNudgeDirection { away, toward, left, right }

/// Cross-shaped nudge pad that moves the ring origin in small fixed steps.
///
/// Buttons instead of drag on purpose: a finger dragging covers the exact
/// spot the user is trying to line up with the pole; buttons keep the pole
/// and the marker visible while nudging.
class MeasureNudgeControls extends StatelessWidget {
  const MeasureNudgeControls({super.key, required this.onNudge});

  final ValueChanged<MeasureNudgeDirection> onNudge;

  /// Comfortable thumb target for repeated taps outdoors.
  static const double _buttonSize = 52;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _NudgeButton(
          icon: Icons.keyboard_arrow_up,
          semanticLabel: 'Nudge away from you',
          onTap: () => onNudge(MeasureNudgeDirection.away),
        ),
        const VerticalGap.tiny(),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _NudgeButton(
              icon: Icons.keyboard_arrow_left,
              semanticLabel: 'Nudge left',
              onTap: () => onNudge(MeasureNudgeDirection.left),
            ),
            const SizedBox(width: _buttonSize),
            _NudgeButton(
              icon: Icons.keyboard_arrow_right,
              semanticLabel: 'Nudge right',
              onTap: () => onNudge(MeasureNudgeDirection.right),
            ),
          ],
        ),
        const VerticalGap.tiny(),
        _NudgeButton(
          icon: Icons.keyboard_arrow_down,
          semanticLabel: 'Nudge toward you',
          onTap: () => onNudge(MeasureNudgeDirection.toward),
        ),
      ],
    );
  }
}

class _NudgeButton extends StatelessWidget {
  const _NudgeButton({
    required this.icon,
    required this.semanticLabel,
    required this.onTap,
  });

  final IconData icon;
  final String semanticLabel;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final radius = BorderRadius.circular(context.appDimensions.radiusCard);
    return Semantics(
      button: true,
      label: semanticLabel,
      child: Material(
        color: colors.surfaceMutedStrong,
        borderRadius: radius,
        child: InkWell(
          onTap: onTap,
          borderRadius: radius,
          child: SizedBox(
            width: MeasureNudgeControls._buttonSize,
            height: MeasureNudgeControls._buttonSize,
            child: Icon(icon, color: colors.textPrimary),
          ),
        ),
      ),
    );
  }
}
