import 'package:material_ui/material_ui.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/horizontal_gap.dart';

class RoundsRow extends StatelessWidget {
  final Map<String, dynamic> player;
  const RoundsRow({super.key, required this.player});

  @override
  Widget build(BuildContext context) {
    final List rounds =
        (player['roundsData'] as List?) ?? const <Map<String, dynamic>>[];
    return SizedBox(
      height: 50,
      child: ListView.separated(
        separatorBuilder: (context, i) => const HorizontalGap.small(),
        shrinkWrap: true,
        reverse: true,
        scrollDirection: Axis.horizontal,
        itemCount: rounds.length,
        itemBuilder: (context, i) {
          final Map<String, dynamic> round = rounds[i] as Map<String, dynamic>;
          final int roundHits = (round['hits'] as int?) ?? 0;
          final int roundPutts = (round['putts'] as int?) ?? 0;
          final String percentText = roundPutts > 0
              ? '${((roundHits / roundPutts) * 100).toStringAsFixed(1)}%'
              : '-';
          return Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              AppText.bodySmall(
                roundHits.toString(),
                fontWeight: FontWeight.bold,
              ),
              AppText.label(percentText),
            ],
          );
        },
      ),
    );
  }
}
