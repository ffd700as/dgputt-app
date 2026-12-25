import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/models/custom_game_icon.dart';
import 'package:material_ui/material_ui.dart';

/// Every icon a game can have, with [selected] marked.
class IconPicker extends StatelessWidget {
  const IconPicker({
    super.key,
    required this.selected,
    required this.onChanged,
  });

  final CustomGameIcon selected;
  final ValueChanged<CustomGameIcon> onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return Wrap(
      children: [
        for (final icon in CustomGameIcon.values)
          IconButton(
            tooltip: icon.name,
            isSelected: icon == selected,
            icon: Icon(icon.data),
            color: icon == selected ? colors.onPrimary : colors.textMuted,
            style: IconButton.styleFrom(
              backgroundColor: icon == selected ? colors.primary : null,
            ),
            onPressed: () => onChanged(icon),
          ),
      ],
    );
  }
}
