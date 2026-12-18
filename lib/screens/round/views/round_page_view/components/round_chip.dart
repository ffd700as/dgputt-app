import 'package:material_ui/material_ui.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';

class RoundChip extends StatelessWidget {
  final String label;
  final String? subtitle;
  final bool selected;
  final void Function(bool) onSelected;
  final IconData? icon;
  const RoundChip({
    super.key,
    required this.selected,
    required this.onSelected,
    required this.label,
    this.subtitle = '',
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return ChoiceChip(
      labelPadding: const EdgeInsets.only(right: 4.0),
      avatarBoxConstraints: BoxConstraints.tight(const Size.square(20)),
      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      avatar: icon != null
          ? Icon(
              icon,
              size: 16,
              color: selected
                  ? context.appColors.surface
                  : context.appColors.textPrimary,
            )
          : null,
      label: Text(
        label,
        style: context.appText.bodySmall.copyWith(
          color: selected
              ? context.appColors.surface
              : context.appColors.textPrimary,
        ),
      ),
      selected: selected,
      selectedColor: context.appColors.secondary,
      backgroundColor: context.appColors.surface,
      elevation: 1,
      onSelected: onSelected,
    );
  }
}
