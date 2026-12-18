import 'package:material_ui/material_ui.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/horizontal_gap.dart';

class CompareSelector extends StatelessWidget {
  final bool enabled;
  final List<DropdownMenuItem<String>> items;
  final String? selectedUid;
  final VoidCallback onDisable;
  final ValueChanged<String> onSelect;

  const CompareSelector({
    super.key,
    required this.enabled,
    required this.items,
    required this.selectedUid,
    required this.onDisable,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    final String? safeValue = items.any((i) => i.value == selectedUid)
        ? selectedUid
        : null;
    final bool isChecked = safeValue != null;
    return Row(
      children: [
        AppText.bodySmall('Compare player'),
        Checkbox(
          value: isChecked,
          onChanged: (!enabled || items.isEmpty)
              ? null
              : (val) {
                  if (val == true) {
                    onSelect(safeValue ?? items.first.value!);
                  } else {
                    onDisable();
                  }
                },
        ),
        const HorizontalGap.small(),
        if (enabled && isChecked)
          Expanded(
            child: DropdownButtonFormField<String>(
              isExpanded: true,
              initialValue: safeValue,
              hint: const Text('Select player'),
              items: items,
              onChanged: (uid) {
                if (uid == null) return;
                onSelect(uid);
              },
            ),
          ),
      ],
    );
  }
}
