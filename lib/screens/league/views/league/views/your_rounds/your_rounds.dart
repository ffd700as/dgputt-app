import 'package:dgputt/components/filter_dropdown.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/models/league_event_enums.dart';
import 'package:dgputt/models/league_models.dart';
import 'package:dgputt/providers/league/active_league/active_league_provider.dart';
import 'package:dgputt/providers/league/active_league/stats_comparison.dart';
import 'package:dgputt/providers/league/active_league/your_rounds_provider.dart';
import 'package:dgputt/providers/setting_provider.dart';
import 'package:dgputt/screens/league/views/league/views/your_rounds/components/all_events.dart';
import 'package:dgputt/screens/league/views/league/views/your_rounds/components/all_rounds/all_rounds.dart';
import 'package:dgputt/screens/league/views/league/views/your_rounds/components/chart_thresholds.dart';
import 'package:dgputt/screens/league/views/league/views/your_rounds/components/compare_button.dart';
import 'package:dgputt/screens/league/views/league/views/your_rounds/components/compare_sheet.dart';
import 'package:dgputt/screens/league/views/league/views/your_rounds/components/hits_per_distance_chart.dart';
import 'package:dgputt/screens/league/views/league/views/your_rounds/components/season_progress_chart.dart';
import 'package:dgputt/screens/league/views/league/views/your_rounds/components/stats_locked.dart';
import 'package:dgputt/screens/league/views/league/views/your_rounds/components/stats_summary.dart';
import 'package:dgputt/screens/league/views/league/views/your_rounds/components/stormputt_progress_chart.dart';
import 'package:dgputt/screens/league/views/league/views/your_rounds/components/stormputt_score_histogram.dart';
import 'package:dgputt/screens/league/views/league/views/your_rounds/cornhole_opponents_view.dart';
import 'package:dgputt/services/league/season_service.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

class YourRounds extends StatelessWidget {
  final String user;
  final bool hasAccess;
  final String? seasonFilter;
  final StatsFormatFilter? formatFilter;

  const YourRounds({
    super.key,
    required this.user,
    required this.hasAccess,
    this.seasonFilter,
    this.formatFilter,
  });

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider<YourRoundsProvider>(
      create: (_) => YourRoundsProvider(
        activeLeagueProvider: Provider.of<ActiveLeagueProvider>(
          context,
          listen: false,
        ),
        user: user,
        seasonFilter: seasonFilter,
        formatFilter: formatFilter,
      ),
      child: YourRoundsContent(hasAccess: hasAccess),
    );
  }
}

class YourRoundsContent extends StatefulWidget {
  const YourRoundsContent({super.key, required this.hasAccess});

  /// Without it only the boxes at the top show.
  final bool hasAccess;

  @override
  State<YourRoundsContent> createState() => _YourRoundsContentState();
}

class _YourRoundsContentState extends State<YourRoundsContent>
    with AutomaticKeepAliveClientMixin {
  TabController? _tabController;
  // Index of the Stats tab in League's TabBarView
  static const int _statsTabIndex = 2;

  bool get _isStatsTabActive => (_tabController?.index == _statsTabIndex);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final controller = DefaultTabController.maybeOf(context);
    if (controller != null && controller != _tabController) {
      _tabController?.removeListener(_handleTabChange);
      _tabController = controller;
      _tabController?.addListener(_handleTabChange);
      // Sync immediately with current tab
      _handleTabChange();
    }
  }

  @override
  void deactivate() {
    final yrp = context.read<YourRoundsProvider?>();
    yrp?.suspend();
    super.deactivate();
  }

  @override
  void dispose() {
    _tabController?.removeListener(_handleTabChange);
    // Pause provider notifications during teardown to avoid chart updates.
    final yrp = context.mounted ? context.read<YourRoundsProvider?>() : null;
    yrp?.suspend();
    super.dispose();
  }

  void _handleTabChange() {
    // Avoid calling setState while the widget tree is mid-build.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final bool shouldBeActive = _isStatsTabActive;
      final yrp = context.read<YourRoundsProvider?>();
      if (shouldBeActive) {
        yrp?.resume();
      } else {
        yrp?.suspend();
      }
      setState(() {});
    });
  }

  bool _isStationsFormat(BuildContext context, YourRoundsProvider? yrp) {
    if (yrp?.formatFilter == StatsFormatFilter.stations ||
        yrp?.formatFilter == StatsFormatFilter.stationsDoubles) {
      return true;
    }
    // Try fields on YourRoundsProvider via dynamic to avoid compile-time errors
    try {
      final dyn = yrp as dynamic;
      final val =
          (dyn?.activeEventFormat ??
                  dyn?.eventFormat ??
                  dyn?.formatType ??
                  dyn?.format)
              ?.toString()
              .toLowerCase();
      if (val != null && val.contains('stations')) return true;
    } catch (_) {}

    // Fallback: peek into ActiveLeagueProvider
    try {
      final alp =
          Provider.of<ActiveLeagueProvider>(context, listen: false) as dynamic;
      final val =
          (alp?.activeEventFormat ??
                  alp?.eventFormat ??
                  alp?.activeEvent?.format?.type ??
                  alp?.activeEvent?.format)
              ?.toString()
              .toLowerCase();
      if (val != null && val.contains('stations')) return true;
    } catch (_) {}

    return false;
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final route = ModalRoute.of(context);
    final yrp = context.watch<YourRoundsProvider?>();
    final bool routeCurrent = route == null || route.isCurrent;
    if (!routeCurrent) {
      yrp?.suspend();
    } else {
      yrp?.resume();
    }

    final yourRoundsProvider = yrp;
    final settings = Provider.of<SettingsProvider>(context);
    final bool hasRounds = (yourRoundsProvider?.yourRounds.isNotEmpty ?? false);
    final activeLeague = context.read<ActiveLeagueProvider>().activeLeague;

    final List<LeagueSeason> seasons = SeasonService.distinctById(
      activeLeague?.seasons ?? const [],
    );
    final bool seasonsEnabled = activeLeague?.seasonsEnabled ?? false;
    final bool showSeasonFilter = seasonsEnabled && seasons.isNotEmpty;

    final Set<StatsFormatFilter> formatSet = {};
    for (final e in activeLeague?.events ?? const <LeagueEvent>[]) {
      if (e.format == null) continue;
      if (e.format == EventFormat.stormputt &&
          e.playerMode == PlayerMode.doubles) {
        formatSet.add(StatsFormatFilter.stormputtDoubles);
      } else if (e.format == EventFormat.stormputt) {
        formatSet.add(StatsFormatFilter.stormputt);
      } else if (e.format == EventFormat.stations &&
          e.playerMode == PlayerMode.doubles) {
        formatSet.add(StatsFormatFilter.stationsDoubles);
      } else if (e.format == EventFormat.stations) {
        formatSet.add(StatsFormatFilter.stations);
      } else if (e.format == EventFormat.cornhole &&
          e.playerMode == PlayerMode.doubles) {
        formatSet.add(StatsFormatFilter.cornholeDoubles);
      } else if (e.format == EventFormat.cornhole) {
        formatSet.add(StatsFormatFilter.cornhole);
      }
    }
    if (formatSet.isEmpty) {
      formatSet.addAll(StatsFormatFilter.values);
    }
    final List<StatsFormatFilter> formats = formatSet.toList();
    final bool showFormatFilter = formats.length > 1;

    final List<String> dstLabels = List<String>.from(settings.dst);

    if (yourRoundsProvider == null) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator.adaptive()),
      );
    }
    if (!seasonsEnabled && yourRoundsProvider.seasonFilter != null) {
      // ensure no season filter when seasons disabled
      yourRoundsProvider.setSeasonFilter(null);
    }
    // The season filtered on was deleted, as auto-assign can do: move the
    // filter itself, not just the dropdown, or the list would stay empty.
    final String? pickedSeason = yourRoundsProvider.seasonFilter;
    if (seasonsEnabled && pickedSeason != null) {
      final String? stillThere = SeasonService.selectableId(
        pickedSeason,
        seasons,
        fallbackId: activeLeague?.activeSeasonId,
      );
      if (stillThere != pickedSeason) {
        WidgetsBinding.instance.addPostFrameCallback(
          (_) => yourRoundsProvider.setSeasonFilter(stillThere),
        );
      }
    }

    final StatsComparison? comparison = yourRoundsProvider.comparison;
    final StatsFormatFilter? format = yourRoundsProvider.formatFilter;
    final bool overall = format == null;
    final bool showDistances =
        yourRoundsProvider.totals.player.puttsPerDst.fold(0, (a, b) => a + b) >=
        ChartThresholds.distancePutts;
    final bool showProgress =
        !overall &&
        progressPoints(yourRoundsProvider.yourRounds).length >=
            ChartThresholds.progressEvents;
    final bool showDistribution =
        yourRoundsProvider.yourRounds.length >=
        ChartThresholds.distributionRounds;
    final bool hasStats =
        hasRounds || yourRoundsProvider.totals.player.putts > 0;
    final bool cornhole =
        format == StatsFormatFilter.cornhole ||
        format == StatsFormatFilter.cornholeDoubles;

    return TickerMode(
      enabled: routeCurrent,
      child: SingleChildScrollView(
        primary: false,
        physics: const ClampingScrollPhysics(),
        padding: EdgeInsets.symmetric(
          horizontal: context.appSpacing.verticalSm,
          vertical: context.appSpacing.verticalSm,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _StatsControlsBar(
              showSeasonFilter: showSeasonFilter,
              seasons: seasons,
              // A season deleted since it was picked, as auto-assign can do,
              // shows as the active season rather than throwing.
              selectedSeasonId: yourRoundsProvider.seasonFilter == null
                  ? null
                  : SeasonService.selectableId(
                      yourRoundsProvider.seasonFilter,
                      seasons,
                      fallbackId: activeLeague?.activeSeasonId,
                    ),
              onSeasonChanged: yourRoundsProvider.setSeasonFilter,
              formats: formats,
              showFormatFilter: showFormatFilter,
              selectedFormat: yourRoundsProvider.formatFilter,
              onFormatChanged: yourRoundsProvider.setFormatFilter,
            ),
            if (widget.hasAccess &&
                yourRoundsProvider.totals.player.hasDistances) ...[
              CompareButton(
                label: comparison?.label,
                onTap: () => _openCompare(yourRoundsProvider),
              ),
              const VerticalGap.small(),
            ],
            StatsSummary(
              totals: yourRoundsProvider.totals,
              comparison: comparison,
            ),
            const VerticalGap.small(),
            if (!hasStats) _emptyRounds(),
            if (!widget.hasAccess) ...[
              if (!hasStats) const VerticalGap.medium(),
              const StatsLocked(),
            ] else if (hasStats)
              (cornhole
                  ? CornholeOpponentsView(
                      key: ValueKey(
                        'cornhole-${yourRoundsProvider.seasonFilter ?? 'all'}',
                      ),
                      seasonFilter: yourRoundsProvider.seasonFilter,
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (showDistances) ...[
                          Card(
                            margin: EdgeInsets.zero,
                            child: ExpansionTile(
                              maintainState: true,
                              initiallyExpanded: true,
                              title: AppText.heading2('Hits per distance'),
                              childrenPadding: const EdgeInsets.symmetric(
                                horizontal: 0.0,
                                vertical: 0.0,
                              ),
                              children: [
                                HitsPerDistanceChart(
                                  dst: dstLabels,
                                  comparison: comparison,
                                  showTitle: false,
                                ),
                              ],
                            ),
                          ),
                          const VerticalGap.small(),
                        ],
                        // One format at a time: scores and points from
                        // different formats don't share a scale.
                        if (overall) ...[
                          if (SeasonProgressChart.hasEnough(
                            yourRoundsProvider.seasonPutts,
                          )) ...[
                            Card(
                              margin: EdgeInsets.zero,
                              child: ExpansionTile(
                                maintainState: true,
                                initiallyExpanded: true,
                                title: AppText.heading2('Progress over time'),
                                children: [
                                  SeasonProgressChart(
                                    seasons: yourRoundsProvider.seasonPutts,
                                  ),
                                ],
                              ),
                            ),
                            const VerticalGap.small(),
                          ],
                          AllEvents(events: yourRoundsProvider.playedEvents),
                        ] else ...[
                          if (showProgress) ...[
                            Card(
                              margin: EdgeInsets.zero,
                              child: ExpansionTile(
                                maintainState: true,
                                initiallyExpanded: true,
                                title: AppText.heading2('Progress over time'),
                                childrenPadding: const EdgeInsets.symmetric(
                                  horizontal: 0,
                                  vertical: 0,
                                ),
                                children: const [StormputtProgressChart()],
                              ),
                            ),
                            const VerticalGap.small(),
                          ],
                          if (showDistribution) ...[
                            Card(
                              margin: EdgeInsets.zero,
                              child: ExpansionTile(
                                maintainState: true,
                                initiallyExpanded: true,
                                title: AppText.heading2('Score distribution'),
                                childrenPadding: const EdgeInsets.symmetric(
                                  horizontal: 0.0,
                                  vertical: 0.0,
                                ),
                                children: const [StormputtScoreHistogram()],
                              ),
                            ),
                            const VerticalGap.small(),
                          ],
                          AllRounds(
                            dst: dstLabels,
                            initiallyExpanded: _isStationsFormat(
                              context,
                              yourRoundsProvider,
                            ),
                          ),
                        ],
                      ],
                    )),
          ],
        ),
      ),
    );
  }

  bool _openingCompare = false;

  Future<void> _openCompare(YourRoundsProvider provider) async {
    if (_openingCompare) return;
    _openingCompare = true;
    try {
      // The sheet shows the players as they are when it opens, and covering
      // this page stops the loading.
      await provider.loaded().timeout(
        const Duration(seconds: 5),
        onTimeout: () {},
      );
    } finally {
      _openingCompare = false;
    }
    if (!mounted || !(ModalRoute.of(context)?.isCurrent ?? true)) return;
    final CompareChoice? choice = await showModalBottomSheet<CompareChoice>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => CompareSheet(
        selected: provider.compareChoice,
        me: provider.user,
        totals: provider.totals,
        candidates: provider.compareCandidates,
        oneSeason: provider.seasonFilter != null,
        practice: provider.loadPractice(),
        standings: provider.loadStandings(),
        lastCompared: provider.lastCompared(),
      ),
    );
    if (choice == null || !mounted) return;
    // The provider is quiet while the sheet covers this page.
    setState(() => provider.setCompareChoice(choice));
  }

  Widget _emptyRounds() {
    return Center(child: AppText.bodySmall('No rounds available.'));
  }

  @override
  bool get wantKeepAlive => true;
}

class _StatsControlsBar extends StatelessWidget {
  final bool showSeasonFilter;
  final List<LeagueSeason> seasons;
  final String? selectedSeasonId;
  final ValueChanged<String?> onSeasonChanged;
  final List<StatsFormatFilter> formats;
  final bool showFormatFilter;
  final StatsFormatFilter? selectedFormat;
  final ValueChanged<StatsFormatFilter?> onFormatChanged;

  const _StatsControlsBar({
    required this.showSeasonFilter,
    required this.seasons,
    required this.selectedSeasonId,
    required this.onSeasonChanged,
    required this.formats,
    required this.showFormatFilter,
    required this.selectedFormat,
    required this.onFormatChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      // Level with the boxes and cards below, which start at the edge.
      padding: context.appDimensions.paddingCard.copyWith(left: 0, right: 0),
      child: Wrap(
        spacing: context.appSpacing.verticalSm,
        runSpacing: context.appSpacing.verticalSm,
        children: [
          if (showSeasonFilter)
            FilterDropdown<String?>(
              semanticLabel: 'Season',
              options: [
                const FilterOption(value: null, label: 'All seasons'),
                for (final s in seasons)
                  FilterOption(value: s.id, label: s.title),
              ],
              selected: selectedSeasonId,
              onChanged: onSeasonChanged,
            ),
          if (showFormatFilter)
            FilterDropdown<StatsFormatFilter?>(
              semanticLabel: 'Format',
              options: [
                const FilterOption(value: null, label: 'Overall'),
                for (final f in formats) FilterOption(value: f, label: f.label),
              ],
              selected: selectedFormat,
              onChanged: onFormatChanged,
            ),
        ],
      ),
    );
  }
}
