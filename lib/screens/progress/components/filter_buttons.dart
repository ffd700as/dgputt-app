import 'package:material_ui/material_ui.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';

class FilterButtons extends StatelessWidget {
  final ValueNotifier<bool> valueNotifier;
  final List<String> labels;

  const FilterButtons({
    super.key,
    required this.valueNotifier,
    required this.labels,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 5),
      height: 20,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          ValueListenableBuilder<bool>(
            valueListenable: valueNotifier,
            builder: (context, value, child) {
              return ElevatedButton(
                onPressed: () => valueNotifier.value = true,
                style: TextButton.styleFrom(
                  backgroundColor: valueNotifier.value
                      ? context.appColors.secondary
                      : context.appColors.textPrimary.withValues(alpha: 0.2),
                ),
                child: Text(labels[0]),
              );
            },
          ),
          ValueListenableBuilder<bool>(
            valueListenable: valueNotifier,
            builder: (context, value, child) {
              return ElevatedButton(
                onPressed: () => valueNotifier.value = false,
                style: TextButton.styleFrom(
                  backgroundColor: !valueNotifier.value
                      ? context.appColors.secondary
                      : context.appColors.textPrimary.withValues(alpha: 0.2),
                ),
                child: Text(labels[1]),
              );
            },
          ),
        ],
      ),
    );
  }
}
