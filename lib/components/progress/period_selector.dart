import 'package:material_ui/material_ui.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';

class PeriodSelector extends StatelessWidget {
  final String selectedPeriod;
  final List<Map<String, String>> periods;
  final ValueChanged<String> onChanged;

  const PeriodSelector({
    super.key,
    required this.selectedPeriod,
    required this.periods,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: context.appColors.surface,
        borderRadius: BorderRadius.circular(8),
      ),
      child: ToggleButtons(
        isSelected: periods.map((p) => p['value'] == selectedPeriod).toList(),
        onPressed: (idx) => onChanged(periods[idx]['value']!),
        children: periods
            .map(
              (p) => Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 18,
                ),
                child: Text(p['label']!),
              ),
            )
            .toList(),
      ),
    );
  }
}
