import 'package:dgputt/providers/league_event_provider.dart';
import 'package:dgputt/screens/league/views/event/views/results/components/results.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

class ResultsView extends StatelessWidget {
  const ResultsView({super.key});

  @override
  Widget build(BuildContext context) {
    return Consumer<LeagueEventProvider>(
      builder: (context, value, _) {
        final int r = value.rounds; // total rounds

        final List<Widget> pages = [];

        if (r > 1) {
          pages.add(Results(value: value, tabIndex: 0, total: true));
          for (int i = r; i >= 1; i--) {
            pages.add(Results(value: value, tabIndex: i, total: false));
          }
        } else {
          pages.add(Results(value: value, tabIndex: 1, total: false));
        }

        final int len = pages.length;

        // Reconcile with outer DefaultTabController length to avoid mismatch errors
        final tabController = DefaultTabController.maybeOf(context);
        final int requiredLen = tabController?.length ?? len;
        final List<Widget> children = pages.take(requiredLen).toList();
        // Pad with empty widgets if parent expects more pages than we produced
        while (children.length < requiredLen) {
          children.add(const SizedBox.shrink());
        }

        if (requiredLen == 1) {
          return children.first;
        }
        return Column(
          children: [Expanded(child: TabBarView(children: children))],
        );
      },
    );
  }
}
