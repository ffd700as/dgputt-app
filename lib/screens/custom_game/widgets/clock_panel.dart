import 'package:dgputt/components/start_countdown.dart';
import 'package:dgputt/design_system/app_button.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/horizontal_gap.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:material_ui/material_ui.dart';

/// Takes the score buttons' place when the clock has to be started or
/// stopped first. Start counts down 3-2-1.
class ClockPanel extends StatefulWidget {
  const ClockPanel.start({
    super.key,
    required this.label,
    required VoidCallback onStart,
    this.onUndo,
  }) : onPressed = onStart,
       starts = true;

  const ClockPanel.stop({super.key, required VoidCallback onStop, this.onUndo})
    : onPressed = onStop,
      label = 'Stop',
      starts = false;

  final String label;
  final bool starts;
  final VoidCallback onPressed;

  /// Takes back the station before, or the clock that was started.
  final VoidCallback? onUndo;

  @override
  State<ClockPanel> createState() => _ClockPanelState();
}

class _ClockPanelState extends State<ClockPanel> {
  static const double _height = 200;

  bool _countingDown = false;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final dimensions = context.appDimensions;
    final foreground = widget.starts ? colors.onSuccess : colors.onError;
    return Container(
      height: _height,
      width: double.infinity,
      padding: dimensions.paddingCard,
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(dimensions.radiusSheet),
        ),
      ),
      child: _countingDown
          ? StartCountdown(
              onGo: () {
                setState(() => _countingDown = false);
                widget.onPressed();
              },
              onCancel: () => setState(() => _countingDown = false),
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: widget.starts
                          ? colors.success
                          : colors.error,
                      foregroundColor: foreground,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(
                          dimensions.radiusButton,
                        ),
                      ),
                    ),
                    onPressed: widget.starts
                        ? () => setState(() => _countingDown = true)
                        : widget.onPressed,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          widget.starts
                              ? Icons.play_arrow_rounded
                              : Icons.stop_rounded,
                          size: 48,
                          color: foreground,
                        ),
                        const HorizontalGap.small(),
                        AppText.heading1(widget.label, color: foreground),
                      ],
                    ),
                  ),
                ),
                if (widget.onUndo != null) ...[
                  const VerticalGap.small(),
                  AppButton.text(label: 'Go back', onPressed: widget.onUndo),
                ],
              ],
            ),
    );
  }
}
