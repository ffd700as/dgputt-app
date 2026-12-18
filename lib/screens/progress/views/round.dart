import 'package:material_ui/material_ui.dart';
import 'package:dgputt/screens/progress/components/round_stats.dart';

class Round extends StatelessWidget {
  const Round({super.key});

  @override
  Widget build(BuildContext context) {
    return const Padding(padding: EdgeInsets.all(8.0), child: RoundStatsView());
  }
}
