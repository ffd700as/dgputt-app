import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:material_ui/material_ui.dart';

/// A labelled dropdown for picking a whole number from [min] to [max].
///
/// A number needs little room, so the field (and with it the menu, which is
/// as wide as the field) is kept narrow instead of spanning the page. The
/// menu gets rounded corners and a capped height so long ranges scroll.
class NumberDropdownField extends StatelessWidget {
  const NumberDropdownField({
    super.key,
    required this.label,
    required this.value,
    required this.min,
    required this.max,
    required this.onChanged,
  });

  final String label;
  final int? value;
  final int min;
  final int max;
  final ValueChanged<int> onChanged;

  static const double _width = 180;
  static const double _menuMaxHeight = 320;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: SizedBox(
        width: _width,
        child: DropdownButtonFormField<int>(
          initialValue: value,
          decoration: InputDecoration(labelText: label),
          borderRadius: BorderRadius.circular(
            context.appDimensions.radiusMedium,
          ),
          dropdownColor: context.appColors.surface,
          menuMaxHeight: _menuMaxHeight,
          items: [
            for (int n = min; n <= max; n++)
              DropdownMenuItem<int>(value: n, child: Text('$n')),
          ],
          onChanged: (int? picked) {
            if (picked != null) onChanged(picked);
          },
        ),
      ),
    );
  }
}
