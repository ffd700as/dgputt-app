import 'package:dgputt/models/league_event_enums.dart';
import 'package:dgputt/providers/league_event_provider.dart';
import 'package:dgputt/screens/league/views/event/cornhole/components/td_tools/cornhole_td_tools_page_view.dart';
import 'package:dgputt/screens/league/views/event/components/td_tools/td_tools_event_actions.dart';
import 'package:dgputt/screens/league/views/event/components/td_tools/td_tools_page_view.dart';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

class TdTools extends StatelessWidget {
  const TdTools({super.key});

  @override
  Widget build(BuildContext context) {
    final eventFormat = context.watch<LeagueEventProvider>().eventFormat;
    return Column(
      children: [
        const TdToolsEventActions(),
        eventFormat == EventFormat.cornhole
            ? const CornholeTdToolsPageView()
            : const TdToolsPageView(),
      ],
    );
  }
}
