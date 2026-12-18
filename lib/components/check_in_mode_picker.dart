import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/models/check_in_mode.dart';
import 'package:material_ui/material_ui.dart';

/// Lets an admin pick how players are checked in.
///
/// Auto check-in measures the distance to the venue, so it is only offered
/// when the event has a venue with coordinates ([venueHasCoordinates]). An
/// online event, or one whose location was typed in by hand, has nothing to
/// measure against.
class CheckInModePicker extends StatelessWidget {
  final CheckInMode value;
  final bool venueHasCoordinates;
  final ValueChanged<CheckInMode> onChanged;

  const CheckInModePicker({
    super.key,
    required this.value,
    required this.venueHasCoordinates,
    required this.onChanged,
  });

  /// The mode to store: auto falls back to player check-in when the venue
  /// has no coordinates, so the event never waits on a location that cannot
  /// be measured.
  static CheckInMode effectiveMode(
    CheckInMode mode, {
    required bool venueHasCoordinates,
  }) => mode == CheckInMode.auto && !venueHasCoordinates
      ? CheckInMode.player
      : mode;

  @override
  Widget build(BuildContext context) {
    final CheckInMode selected = effectiveMode(
      value,
      venueHasCoordinates: venueHasCoordinates,
    );
    return Column(
      children: [
        for (final CheckInMode mode in CheckInMode.values)
          _tile(context, mode, selected),
      ],
    );
  }

  Widget _tile(BuildContext context, CheckInMode mode, CheckInMode selected) {
    final bool enabled = mode != CheckInMode.auto || venueHasCoordinates;
    final bool isSelected = mode == selected;
    final colors = context.appColors;
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 14),
      enabled: enabled,
      onTap: enabled ? () => onChanged(mode) : null,
      leading: Icon(
        isSelected ? Icons.radio_button_checked : Icons.radio_button_unchecked,
        color: !enabled
            ? colors.textMuted
            : isSelected
            ? colors.secondary
            : colors.textPrimary,
      ),
      title: AppText.body(
        mode.label,
        fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
        color: enabled ? colors.textPrimary : colors.textMuted,
      ),
      subtitle: AppText.label(
        enabled
            ? mode.description
            : 'Needs a venue picked on the map, so the distance can be '
                  'measured.',
        color: colors.textMuted,
      ),
    );
  }
}
