import 'package:dgputt/providers/league_event_provider.dart';
import 'package:dgputt/screens/league/views/event/cornhole/components/results/cornhole_leaderboard.dart';
import 'package:dgputt/screens/league/views/event/cornhole/components/results/cornhole_results.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

class CornholeResultsView extends StatelessWidget {
  const CornholeResultsView({super.key});

  @override
  Widget build(BuildContext context) {
    return Consumer<LeagueEventProvider>(
      builder: (context, value, _) {
        final int r = value.rounds; // r = rounds
        final List<int> roundOrder = List<int>.generate(
          r,
          (index) => r - 1 - index,
        );

        return TabBarView(
          key: ValueKey<int>(r + 1), // rebuild safely when tab count changes
          children: [
            const CornholeLeaderboard(),
            for (final roundIndex in roundOrder)
              CornholeResults(roundIndex: roundIndex),
          ],
        );
      },
    );
  }
}
