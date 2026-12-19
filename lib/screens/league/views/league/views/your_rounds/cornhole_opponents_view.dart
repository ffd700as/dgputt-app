import 'package:dgputt/design_system/app_text.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:dgputt/providers/league/active_league/active_league_provider.dart';
import 'package:dgputt/providers/league/active_league/opponent_stats_provider.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/horizontal_gap.dart';
import 'package:dgputt/providers/setting_provider.dart';
import 'package:dgputt/providers/league/active_league/your_rounds_provider.dart';
import 'package:dgputt/screens/league/views/league/views/your_rounds/components/hits_per_distance_chart.dart';
import 'package:dgputt/screens/league/views/league/views/your_rounds/components/hits_per_sequence_chart.dart';
import 'package:dgputt/screens/league/views/league/views/your_rounds/components/compare_selector.dart';

class CornholeOpponentsView extends StatefulWidget {
  final String? seasonFilter;
  const CornholeOpponentsView({super.key, this.seasonFilter});

  @override
  State<CornholeOpponentsView> createState() => _CornholeOpponentsViewState();
}

class _CornholeOpponentsViewState extends State<CornholeOpponentsView>
    with AutomaticKeepAliveClientMixin {
  late final OpponentStatsProvider oppProv;
  TabController? _tabController;
  static const int _statsTabIndex = 2;
  StatsFormatFilter? _formatFilter;
  bool get _isStatsTabActive => _tabController?.index == _statsTabIndex;

  @override
  void initState() {
    super.initState();
    final alp = context.read<ActiveLeagueProvider>();
    oppProv = OpponentStatsProvider(activeLeagueProvider: alp);
    _formatFilter = context.read<YourRoundsProvider?>()?.formatFilter;
    // Use the logged in player uid directly from FirebaseAuth.
    final String? me = FirebaseAuth.instance.currentUser?.uid;
    if (me != null) {
      // Aggregate opponent stats across ALL events in the active league
      oppProv.loadCornholeOpponentStatsAllEvents(
        meUid: me,
        seasonFilter: widget.seasonFilter,
        formatFilter: _formatFilter,
      );
    }
  }

  @override
  void dispose() {
    _tabController?.removeListener(_handleTabChange);
    oppProv.suspend();
    oppProv.dispose();
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final controller = DefaultTabController.maybeOf(context);
    if (controller != null && controller != _tabController) {
      _tabController?.removeListener(_handleTabChange);
      _tabController = controller;
      _tabController?.addListener(_handleTabChange);
      _handleTabChange();
    }
  }

  void _handleTabChange() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final bool shouldBeActive = _isStatsTabActive;
      if (shouldBeActive) {
        final String? me = FirebaseAuth.instance.currentUser?.uid;
        if (me != null) {
          oppProv.resume(
            meUid: me,
            seasonFilter: widget.seasonFilter,
            formatFilter: _formatFilter,
          );
        } else {
          oppProv.resume();
        }
      } else {
        oppProv.suspend();
      }
      setState(() {});
    });
  }

  @override
  void deactivate() {
    oppProv.suspend();
    super.deactivate();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final route = ModalRoute.of(context);
    final bool routeCurrent = route == null || route.isCurrent;
    if (!routeCurrent) {
      oppProv.suspend();
    } else {
      final String? me = FirebaseAuth.instance.currentUser?.uid;
      if (me != null) {
        oppProv.resume(
          meUid: me,
          seasonFilter: widget.seasonFilter,
          formatFilter: _formatFilter,
        );
      } else {
        oppProv.resume();
      }
    }
    final StatsFormatFilter? currentFilter = context
        .watch<YourRoundsProvider?>()
        ?.formatFilter;
    if (currentFilter != _formatFilter) {
      _formatFilter = currentFilter;
      final String? meReload = FirebaseAuth.instance.currentUser?.uid;
      if (routeCurrent && meReload != null) {
        oppProv.loadCornholeOpponentStatsAllEvents(
          meUid: meReload,
          seasonFilter: widget.seasonFilter,
          formatFilter: _formatFilter,
        );
      }
    }
    return TickerMode(
      enabled: routeCurrent,
      child: ChangeNotifierProvider.value(
        value: oppProv,
        child: Consumer<OpponentStatsProvider>(
          builder: (context, v, _) {
            final settings = context.watch<SettingsProvider>();
            final List<String> distances = List<String>.from(settings.dst);
            final int seqCount = v.cornholePuttsPerSeq.length;
            final List<String> sequences = List.generate(
              seqCount,
              (i) => 'Seq ${i + 1}',
            );
            final compareCandidates = v.compareCandidates;

            if (v.isLoading) {
              return const Center(child: CircularProgressIndicator.adaptive());
            }
            final bool hasRows = v.rows.isNotEmpty;
            final bool hasDistanceData = v.cornholePuttsPerDst.any(
              (p) => p > 0,
            );
            final bool hasSeqData = v.cornholePuttsPerSeq.any((p) => p > 0);
            final bool hasData = hasRows || hasDistanceData || hasSeqData;
            if (!hasData) {
              return Center(child: AppText.bodySmall('No rounds found.'));
            }
            // Sort rows by number of games descending before display
            final sortedRows = [...v.rows]
              ..sort((a, b) => b.games.compareTo(a.games));
            return Container(
              color: context.appColors.surface,
              child: SingleChildScrollView(
                primary: false,
                physics: const ClampingScrollPhysics(),
                padding: const EdgeInsets.all(8),
                child: Column(
                  children: [
                    if (compareCandidates.isNotEmpty) ...[
                      CompareSelector(
                        enabled: compareCandidates.isNotEmpty,
                        items: compareCandidates
                            .map(
                              (c) => DropdownMenuItem<String>(
                                value: c.uid,
                                child: Text(c.name),
                              ),
                            )
                            .toList(),
                        selectedUid: v.compareUid,
                        onDisable: () {
                          v.setCompareUid(null);
                          setState(() {});
                        },
                        onSelect: (uid) {
                          v.setCompareUid(uid);
                          setState(() {});
                        },
                      ),
                      const VerticalGap.small(),
                    ],
                    _ExpandableCard(
                      title: 'Hits per distance',
                      child: HitsPerDistanceChart(
                        dst: distances,
                        hitsOverride: v.cornholeHitsPerDst,
                        puttsOverride: v.cornholePuttsPerDst,
                        compareHits: v.compareUid != null
                            ? v.compareHitsPerDst
                            : const [],
                        comparePutts: v.compareUid != null
                            ? v.comparePuttsPerDst
                            : const [],
                        compareLabel: v.compareUid != null
                            ? v.compareName
                            : null,
                        showTitle: false,
                      ),
                    ),
                    if (sequences.isNotEmpty) ...[
                      const VerticalGap.small(),
                      _ExpandableCard(
                        title: 'Hits per set',
                        child: HitsPerSequenceChart(
                          hits: v.cornholeHitsPerSeq,
                          putts: v.cornholePuttsPerSeq,
                          maxSets: 10,
                          compareHits: v.compareHitsPerSeq,
                          comparePutts: v.comparePuttsPerSeq,
                          compareLabel: v.compareName,
                          showTitle: false,
                        ),
                      ),
                    ],
                    const VerticalGap.small(),
                    if (hasRows)
                      _ExpandableCard(
                        title: 'Opponent stats',
                        initiallyExpanded: true,
                        child: Column(
                          children: [
                            const _StatsHeader(),
                            const VerticalGap.small(),
                            _StatsTable(rows: sortedRows),
                          ],
                        ),
                      )
                    else
                      const _ExpandableCard(
                        title: 'Opponent stats',
                        initiallyExpanded: true,
                        child: Center(child: Text('No matches yet')),
                      ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  @override
  bool get wantKeepAlive => true;
}

class _ExpandableCard extends StatelessWidget {
  final String title;
  final Widget child;
  final bool initiallyExpanded;

  const _ExpandableCard({
    required this.title,
    required this.child,
    this.initiallyExpanded = true,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: EdgeInsets.zero,
      child: ExpansionTile(
        title: AppText.body(title, fontWeight: FontWeight.bold),
        initiallyExpanded: initiallyExpanded,
        maintainState: true,
        tilePadding: context.appDimensions.paddingCard.copyWith(
          left: 0,
          right: 0,
        ),
        childrenPadding: context.appDimensions.paddingCard.copyWith(
          left: 0,
          right: 0,
          top: 0,
          bottom: 0,
        ),
        children: [child],
      ),
    );
  }
}

class _StatsHeader extends StatelessWidget {
  const _StatsHeader();

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const Icon(Icons.table_chart, size: 24),
        const HorizontalGap.small(),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AppText.heading2('Opponent stats'),
              AppText.bodySmall('Aggregated across all events'),
            ],
          ),
        ),
      ],
    );
  }
}

class _StatsTable extends StatelessWidget {
  final List<OpponentRow> rows;

  const _StatsTable({required this.rows});

  @override
  Widget build(BuildContext context) {
    final headerStyle = context.appText.bodySmall.copyWith(
      fontWeight: FontWeight.w600,
    );

    final headerRow = <TableRow>[
      TableRow(
        children: [
          _cell('Opponent', headerStyle, center: false),
          _cell('MP', headerStyle, center: true),
          _cell('W', headerStyle, center: true),
          _cell('L', headerStyle, center: true),
          _cell('Diff', headerStyle, center: true),
          _cell('Hit%', headerStyle, center: true),
        ],
      ),
    ];

    final opponentRows = <TableRow>[];
    for (final row in rows) {
      opponentRows.add(
        TableRow(
          children: [
            _cell(
              row.name,
              context.appText.bodySmall.copyWith(fontWeight: FontWeight.bold),
              center: false,
            ),
            _cell('${row.games}', context.appText.bodySmall, center: true),
            _cell('${row.wins}', context.appText.bodySmall, center: true),
            _cell('${row.losses}', context.appText.bodySmall, center: true),
            _diffCell(context, row.scoreDiff),
            _cell(
              '${row.hitPct.toStringAsFixed(0)}%',
              context.appText.bodySmall.copyWith(fontWeight: FontWeight.bold),
              center: true,
            ),
          ],
        ),
      );
    }

    return Table(
      defaultColumnWidth: const FlexColumnWidth(30),
      columnWidths: const {0: FlexColumnWidth(100)},
      children: [...headerRow, ...opponentRows],
    );
  }

  static Widget _cell(String text, TextStyle style, {bool center = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Align(
        alignment: center ? Alignment.center : Alignment.centerLeft,
        child: Text(text, style: style),
      ),
    );
  }

  static Widget _diffCell(BuildContext context, int diff) {
    Color fg;
    if (diff > 0) {
      fg = context.appColors.success;
    } else if (diff < 0) {
      fg = context.appColors.error;
    } else {
      fg = context.appColors.textPrimary;
    }
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Center(
        child: Text(
          diff > 0 ? '+$diff' : '$diff',
          style: context.appText.bodySmall.copyWith(color: fg),
        ),
      ),
    );
  }
}
