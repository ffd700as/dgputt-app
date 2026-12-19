import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/utils/flex_window_format.dart';
import 'package:material_ui/material_ui.dart';

/// The "Ends" field of a Flex event: when it stops taking new rounds.
///
/// Empty means no end time, and the event runs until the TD finishes it.
/// Shared by the create and edit forms so both pick and check it the same way.
class FlexEndDateField extends StatelessWidget {
  const FlexEndDateField({
    super.key,
    required this.start,
    required this.end,
    required this.onChanged,
  });

  /// The event's start. The end must come after it.
  final DateTime start;

  /// The chosen end, or null for no end time.
  final DateTime? end;

  final ValueChanged<DateTime?> onChanged;

  /// The default window when nothing better is known.
  static const Duration defaultLength = Duration(days: 7);

  /// Why [end] cannot be saved against [start], or null when it can.
  static String? errorFor(DateTime start, DateTime? end) {
    if (end == null) return null;
    if (!end.isAfter(start)) return 'The end must be after the start';
    return null;
  }

  Future<void> _pick(BuildContext context) async {
    final DateTime initial = end ?? start.add(defaultLength);
    final DateTime? date = await showDatePicker(
      context: context,
      initialDate: initial.isBefore(start) ? start : initial,
      firstDate: DateTime(start.year, start.month, start.day),
      lastDate: DateTime(2100),
    );
    if (date == null || !context.mounted) return;
    final TimeOfDay? time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: initial.hour, minute: initial.minute),
    );
    if (time == null) return;
    onChanged(
      DateTime(date.year, date.month, date.day, time.hour, time.minute),
    );
  }

  @override
  Widget build(BuildContext context) {
    final DateTime? value = end;
    final String? error = errorFor(start, value);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextFormField(
          readOnly: true,
          controller: TextEditingController(
            text: value == null ? '' : FlexWindowFormat.dateTime(value),
          ),
          decoration: InputDecoration(
            labelText: 'Ends',
            hintText: 'No end time',
            suffixIcon: value == null
                ? const Icon(Icons.event_busy)
                : IconButton(
                    tooltip: 'Remove end time',
                    icon: const Icon(Icons.clear),
                    onPressed: () => onChanged(null),
                  ),
          ),
          onTap: () => _pick(context),
        ),
        const VerticalGap.tiny(),
        if (error != null)
          AppText.bodySmall(error, color: context.appColors.error)
        else
          AppText.bodySmall(
            value == null
                ? 'Players can start rounds until you finish the event.'
                : 'No new rounds after this. A round already started can '
                      'still be saved. Results come when you finish the event.',
            color: context.appColors.textMuted,
          ),
      ],
    );
  }
}
