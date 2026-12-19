import 'package:material_ui/material_ui.dart';
import 'package:dgputt/design_system/app_text.dart';

class WorstBestRowDetails extends StatelessWidget {
  final String emoji;
  final double hits, percent;
  final bool isAvg;
  const WorstBestRowDetails({
    super.key,
    required this.hits,
    required this.percent,
    required this.emoji,
    this.isAvg = false,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        AppText.bodySmall(
          hits.toStringAsFixed(isAvg ? 1 : 0),
          fontWeight: FontWeight.bold,
        ),
        AppText.label('${percent.toStringAsFixed(0)}%'),
        AppText.heading2(emoji),
      ],
    );
  }
}
