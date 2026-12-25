import 'package:dgputt/models/practice_home.dart';
import 'package:dgputt/screens/compete/compete_home.dart';
import 'package:dgputt/screens/more/more_view.dart';
import 'package:dgputt/screens/progress/progress_root.dart';
import 'package:dgputt/screens/putt/putt_view.dart';
import 'package:dgputt/screens/round/round_root.dart';
import 'package:dgputt/services/data/recap_trigger.dart';
import 'package:dgputt/services/league/league_event_card_trigger.dart';
import 'package:dgputt/theme/size_config.dart';
import 'package:material_ui/material_ui.dart';

class Home extends StatefulWidget {
  final int btmNavBarIndex;

  /// Whether a game was just saved, which is when today's recap can be due.
  final bool gameSaved;

  const Home({super.key, required this.btmNavBarIndex, this.gameSaved = false});

  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> {
  late int btmNavBarIndex;

  /// Which tab Compete opens on.
  int _competeTab = CompeteHome.leaguesTab;

  void changeBtmNavBarIndex(int index) {
    setState(() {
      btmNavBarIndex = index;
      _competeTab = CompeteHome.leaguesTab;
    });
  }

  /// Opens the tab [shortcut] on the practice page belongs to.
  void _openShortcut(HomeShortcut shortcut) => setState(() {
    btmNavBarIndex = switch (shortcut) {
      HomeShortcut.c1 || HomeShortcut.week => 0,
      HomeShortcut.nextEvent || HomeShortcut.challenges => 1,
      HomeShortcut.round => 3,
    };
    _competeTab = shortcut == HomeShortcut.challenges
        ? CompeteHome.matchesTab
        : CompeteHome.leaguesTab;
  });

  @override
  void initState() {
    btmNavBarIndex = widget.btmNavBarIndex;

    super.initState();
    // First screen the app settles on, so it's where the month- and
    // year-turn recaps are due. The trigger no-ops once they have been handled.
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      if (widget.gameSaved) {
        await const RecapTrigger().showTodayIfDue(context);
        if (!mounted) return;
      }
      await const RecapTrigger().showIfDue(context);
      // Queued behind the recaps rather than raced with them, so two dialogs can
      // never fight over the same frame on the one morning all are due.
      if (!mounted) return;
      await const LeagueEventCardTrigger().showIfDue(context);
    });
  }

  @override
  Widget build(BuildContext context) {
    List<Widget> selectedView = <Widget>[
      const ProgressRoot(),
      CompeteHome(initialTab: _competeTab),
      PuttView(onShortcut: _openShortcut),
      const RoundRoot(),
      const MoreView(),
    ];

    SizeConfig().init(context);
    return Scaffold(
      body: selectedView.elementAt(btmNavBarIndex),
      bottomNavigationBar: BottomNavigationBar(
        type: BottomNavigationBarType.fixed,
        currentIndex: btmNavBarIndex,
        onTap: changeBtmNavBarIndex,
        items: const [
          BottomNavigationBarItem(
            icon: Icon(Icons.bar_chart_sharp),
            label: 'Progress',
          ),
          BottomNavigationBarItem(icon: Icon(Icons.groups), label: 'Compete'),
          BottomNavigationBarItem(icon: Icon(Icons.circle), label: 'Practice'),
          BottomNavigationBarItem(
            icon: Icon(Icons.crop_7_5_rounded),
            label: 'Round',
          ),
          BottomNavigationBarItem(icon: Icon(Icons.more_horiz), label: 'More'),
        ],
      ),
    );
  }
}
