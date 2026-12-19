import 'package:dgputt/components/bottomsheet_scrollcontrolled.dart';
import 'package:dgputt/screens/league/views/league/components/edit_league/edit_league.dart';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

class LeagueAppBarActions extends StatelessWidget {
  const LeagueAppBarActions({super.key});

  @override
  Widget build(BuildContext context) {
    return Consumer(
      builder: (context, value, _) {
        return Row(
          children: [
            IconButton(
              onPressed: () => showEditLeague(context),
              icon: const Icon(Icons.edit),
            ),
          ],
        );
      },
    );
  }

  dynamic showEditLeague(BuildContext context) {
    bottomSheetScrollcontrolled(
      context: context,
      header: 'Edit League',
      height: 0.9,
      content: [const EditLeagueForm()],
    );
  }
}
