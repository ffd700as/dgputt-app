import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/screens/compete/matches/matches_home.dart';
import 'package:dgputt/screens/compete/single_events_home.dart';
import 'package:dgputt/screens/league/views/leagues/leagues.dart';
import 'package:material_ui/material_ui.dart';

const _tabs = ['Leagues', 'Events', 'Matches'];

class CompeteHome extends StatefulWidget {
  const CompeteHome({super.key, this.initialTab = leaguesTab});

  static const int leaguesTab = 0;
  static const int matchesTab = 2;

  final int initialTab;

  @override
  State<CompeteHome> createState() => _CompeteHomeState();
}

class _CompeteHomeState extends State<CompeteHome> {
  late int _tabIndex = widget.initialTab;

  /// Tabs opened at least once during this visit.
  ///
  /// An unopened tab is not built at all, so arriving on Leagues no longer
  /// also starts the Events directory download and the Matches listeners.
  /// Once opened, a tab stays in the stack and keeps its state for the rest
  /// of the visit.
  late final Set<int> _openedTabs = <int>{widget.initialTab};

  Widget _tabView(int index) => switch (index) {
    0 => const Leagues(),
    1 => const SingleEventsHome(),
    _ => const MatchesHome(),
  };

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: _tabs.length,
      initialIndex: widget.initialTab,
      child: Scaffold(
        bottomNavigationBar: TabBar(
          onTap: (i) {
            setState(() {
              _tabIndex = i;
              _openedTabs.add(i);
            });
          },
          indicatorColor: context.appColors.secondary,
          indicatorSize: TabBarIndicatorSize.label,
          indicatorWeight: 4,
          overlayColor: WidgetStatePropertyAll(context.appColors.surfaceMuted),
          labelColor: context.appColors.secondary,
          labelStyle: context.appText.bodySmall.copyWith(
            fontWeight: FontWeight.bold,
          ),
          unselectedLabelColor: context.appColors.textPrimary.withValues(
            alpha: 0.69,
          ),
          unselectedLabelStyle: context.appText.bodySmall,
          tabs: List.generate(_tabs.length, (index) => Tab(text: _tabs[index])),
        ),
        body: SafeArea(
          child: IndexedStack(
            index: _tabIndex,
            children: List.generate(
              _tabs.length,
              (index) => _openedTabs.contains(index)
                  ? _tabView(index)
                  : const SizedBox.shrink(),
            ),
          ),
        ),
      ),
    );
  }
}
