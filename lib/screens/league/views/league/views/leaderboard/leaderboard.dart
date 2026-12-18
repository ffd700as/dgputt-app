import 'package:dgputt/services/league/season_service.dart';
import 'package:dgputt/models/valid_rounds_share.dart';
import 'package:dgputt/models/league_models.dart';
import 'package:dgputt/models/points_system.dart';
import 'package:dgputt/models/league_event_enums.dart';
import 'package:dgputt/providers/league/active_league/active_league_provider.dart';
import 'package:dgputt/providers/league/active_league/leaderboard_provider.dart';
import 'package:dgputt/screens/league/views/league/views/leaderboard/components/generate_pdf_button.dart';
import 'package:dgputt/screens/league/views/league/views/leaderboard/components/player_tile/player_tile.dart';
import 'package:dgputt/screens/league/views/league/views/leaderboard/components/table_header.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/design_system/horizontal_gap.dart';

class Leaderboard extends StatelessWidget {
  const Leaderboard({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider<LeaderboardProvider>(
      create: (_) => LeaderboardProvider(
        activeLeagueProvider: Provider.of<ActiveLeagueProvider>(
          context,
          listen: false,
        ),
      ),
      child: const LeaderboardContent(),
    );
  }
}

class LeaderboardContent extends StatefulWidget {
  const LeaderboardContent({super.key});

  @override
  State<LeaderboardContent> createState() => _LeaderboardContentState();
}

class _LeaderboardContentState extends State<LeaderboardContent> {
  // Toggle between 'scores' and 'standings'
  String _selectedView = 'scores';
  String? _divisionFilter;
  String? _seasonFilter;
  LeaderboardFormatFilter? _formatFilter;
  bool _seasonInitialized = false;
  Future<List<Map<String, dynamic>>>? _playersFuture;
  String? _playersFutureKey;

  void _refreshPlayersFuture({
    required LeaderboardProvider leaderboardProvider,
    required ValidRoundsShare? validRoundsShare,
    required String effectiveView,
    required String? divisionFilter,
    required String? seasonFilter,
    required LeaderboardFormatFilter? formatFilter,
    required bool useStandingsDataForScores,
    required bool rankByMatchWins,
    required int leagueIdentity,
    required String pointsKey,
  }) {
    final bool useStandings =
        effectiveView == 'standings' || useStandingsDataForScores;
    final String requestType = useStandings ? 'standings' : 'scores';
    final String requestKey = [
      leagueIdentity,
      requestType,
      validRoundsShare?.key ?? '',
      pointsKey,
      divisionFilter ?? '',
      seasonFilter ?? '',
      formatFilter?.name ?? '',
      rankByMatchWins,
    ].join('|');
    if (_playersFutureKey == requestKey && _playersFuture != null) return;

    _playersFutureKey = requestKey;
    _playersFuture = useStandings
        ? leaderboardProvider.getOverallStandings(
            divisionFilter: divisionFilter,
            seasonFilter: seasonFilter,
            formatFilter: formatFilter,
            rankByMatchWins: rankByMatchWins,
            validRoundsShare: validRoundsShare,
          )
        : leaderboardProvider.getLeaderboardPlayers(
            validRoundsShare,
            divisionFilter: divisionFilter,
            seasonFilter: seasonFilter,
            formatFilter: formatFilter,
          );
  }

  /// "Best 8 out of 12 rounds": the rounds that count, and the rounds the
  /// league has played, which every row carries.
  String? _validRoundsNote(List<Map<String, dynamic>> players, String unit) {
    final Map<String, dynamic> first = players.first;
    final int? counting =
        (first[unit == 'rounds' ? 'validRounds' : 'validEvents']) as int?;
    final int played =
        (first[unit == 'rounds' ? 'leagueRounds' : 'leagueEvents'] as int?) ??
        0;
    if (counting == null) return null;
    if (counting >= played) return 'All $played $unit count';
    return 'Best $counting out of $played $unit';
  }

  @override
  Widget build(BuildContext context) {
    // Watched, not read: the table is built from the league's copy of its
    // events, so a refreshed league has to rebuild it.
    final activeLeagueProvider = context.watch<ActiveLeagueProvider>();
    final leaderboardProvider = context.read<LeaderboardProvider>();
    final LeagueInstance? leagueData = activeLeagueProvider.activeLeague;
    final ValidRoundsShare leagueShare =
        leagueData!.validRoundsShare ?? ValidRoundsShare.defaultShare;
    // Determine available formats based on events present in the league.
    final Set<LeaderboardFormatFilter> formatsInLeague = {};
    if (leagueData.events != null) {
      for (final e in leagueData.events!) {
        if (e.format == null) continue;
        if (e.format == EventFormat.stormputt &&
            e.playerMode == PlayerMode.doubles) {
          formatsInLeague.add(LeaderboardFormatFilter.stormputtDoubles);
        } else if (e.format == EventFormat.stormputt) {
          formatsInLeague.add(LeaderboardFormatFilter.stormputt);
        } else if (e.format == EventFormat.stations &&
            e.playerMode == PlayerMode.doubles) {
          formatsInLeague.add(LeaderboardFormatFilter.stationsDoubles);
        } else if (e.format == EventFormat.stations) {
          formatsInLeague.add(LeaderboardFormatFilter.stations);
        } else if (e.format == EventFormat.cornhole &&
            e.playerMode == PlayerMode.doubles) {
          formatsInLeague.add(LeaderboardFormatFilter.cornholeDoubles);
        } else if (e.format == EventFormat.cornhole) {
          formatsInLeague.add(LeaderboardFormatFilter.cornhole);
        }
      }
    }
    final List<LeaderboardFormatFilter> availableFormats = formatsInLeague
        .toList();
    final bool showFormatFilter = availableFormats.length > 1;
    // If only one format, pin the filter to it so cornhole logic still applies.
    final LeaderboardFormatFilter? effectiveFormatFilter = showFormatFilter
        ? _formatFilter
        : (availableFormats.isNotEmpty ? availableFormats.first : null);
    final bool isCornholeFormatSelected =
        effectiveFormatFilter == LeaderboardFormatFilter.cornhole ||
        effectiveFormatFilter == LeaderboardFormatFilter.cornholeDoubles;
    final bool hideScores = (effectiveFormatFilter == null);
    final String effectiveView = hideScores ? 'standings' : _selectedView;
    const String allDivisionsOption = '__ALL__';
    final List<String> availableDivisions = leaderboardProvider
        .availableDivisions();
    final bool showDivisionFilter = availableDivisions.isNotEmpty;
    final String selectedDivision = _divisionFilter ?? allDivisionsOption;
    final List<String> divisionDropdownItems = [
      allDivisionsOption,
      ...availableDivisions,
    ];
    final List<LeagueSeason> seasons = SeasonService.distinctById(
      leagueData.seasons ?? const [],
    );
    final bool showSeasonFilter =
        (leagueData.seasonsEnabled ?? false) && seasons.isNotEmpty;
    final String? activeSeasonId = leagueData.activeSeasonId;
    if (!_seasonInitialized) {
      _seasonFilter = activeSeasonId;
      _seasonInitialized = true;
    }
    if (!showSeasonFilter && _seasonFilter != null) {
      _seasonFilter = null; // seasons disabled -> use all events
    }
    // A season deleted since it was picked, as auto-assign can do, falls back
    // to the active season. "All seasons" (null) is a choice and is kept.
    if (showSeasonFilter && _seasonFilter != null) {
      _seasonFilter = SeasonService.selectableId(
        _seasonFilter,
        seasons,
        fallbackId: activeSeasonId,
      );
    }

    // The share limits the league as a whole. A format picked on purpose shows
    // everything it has; a league with one format is not picking.
    final ValidRoundsShare? validRoundsShare =
        (!showFormatFilter || _formatFilter == null) ? leagueShare : null;
    final bool useStandingsDataForScores = isCornholeFormatSelected;
    final int leagueIdentity = identityHashCode(leagueData);
    _refreshPlayersFuture(
      leaderboardProvider: leaderboardProvider,
      validRoundsShare: validRoundsShare,
      effectiveView: effectiveView,
      divisionFilter: _divisionFilter,
      seasonFilter: _seasonFilter,
      formatFilter: effectiveFormatFilter,
      useStandingsDataForScores: useStandingsDataForScores,
      rankByMatchWins: isCornholeFormatSelected && effectiveView != 'standings',
      leagueIdentity: leagueIdentity,
      pointsKey: (leagueData.pointsSystem ?? PointsSystem.standard)
          .toJson()
          .toString(),
    );

    return FutureBuilder<List<Map<String, dynamic>>>(
      future: _playersFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator.adaptive());
        }

        if (snapshot.hasError) {
          debugPrint('Error fetching leaderboard: ${snapshot.error}');
          return Center(child: Text('Error: ${snapshot.error}'));
        }

        final playersList = snapshot.data ?? const <Map<String, dynamic>>[];

        return Column(
          children: [
            _ControlsBar(
              isCornhole: hideScores,
              effectiveView: effectiveView,
              selectedView: _selectedView,
              onViewChanged: (val) => setState(() => _selectedView = val),
              showDivisionFilter: showDivisionFilter,
              selectedDivision: selectedDivision,
              divisionItems: divisionDropdownItems,
              onDivisionChanged: (value) => setState(() {
                _divisionFilter = value == allDivisionsOption ? null : value;
              }),
              showSeasonFilter: showSeasonFilter,
              seasons: seasons,
              activeSeasonId: activeSeasonId,
              selectedSeasonId: _seasonFilter,
              onSeasonChanged: (val) => setState(() => _seasonFilter = val),
              showPdf:
                  !hideScores &&
                  effectiveView != 'standings' &&
                  playersList.isNotEmpty,
              playersList: playersList,
              leagueData: leagueData,
              formatFilter: effectiveFormatFilter,
              availableFormats: availableFormats,
              showFormatFilter: showFormatFilter,
              onFormatChanged: showFormatFilter
                  ? (fmt) => setState(() => _formatFilter = fmt)
                  : null,
            ),
            const VerticalGap.small(),
            if (playersList.isEmpty)
              Expanded(
                child: Center(child: AppText.bodySmall('Nothing here yet...')),
              )
            else ...[
              if (_validRoundsNote(
                    playersList,
                    effectiveView == 'standings' ? 'events' : 'rounds',
                  )
                  case final String note)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: AppText.bodySmall(
                    note,
                    color: context.appColors.textMuted,
                  ),
                ),
              if (effectiveView != 'standings' && !isCornholeFormatSelected)
                const TableHeader(),
              Expanded(
                child: effectiveView != 'standings'
                    ? (isCornholeFormatSelected
                          ? _CornholeScoresTable(players: playersList)
                          : ListView.builder(
                              padding: EdgeInsets.zero,
                              itemCount: playersList.length,
                              shrinkWrap: true,
                              itemBuilder: (context, index) {
                                final player = playersList[index];
                                return PlayerTile(player: player);
                              },
                            ))
                    : _StandingsTable(players: playersList),
              ),
            ],
          ],
        );
      },
    );
  }
}

class _ControlsBar extends StatelessWidget {
  final bool isCornhole;
  final String effectiveView;
  final String selectedView;
  final ValueChanged<String> onViewChanged;
  final bool showDivisionFilter;
  final String selectedDivision;
  final List<String> divisionItems;
  final ValueChanged<String?> onDivisionChanged;
  final bool showSeasonFilter;
  final List<LeagueSeason> seasons;
  final String? activeSeasonId;
  final String? selectedSeasonId;
  final ValueChanged<String?> onSeasonChanged;
  final bool showPdf;
  final List<Map<String, dynamic>> playersList;
  final LeagueInstance leagueData;
  final LeaderboardFormatFilter? formatFilter;
  final List<LeaderboardFormatFilter> availableFormats;
  final bool showFormatFilter;
  final ValueChanged<LeaderboardFormatFilter?>? onFormatChanged;

  const _ControlsBar({
    required this.isCornhole,
    required this.effectiveView,
    required this.selectedView,
    required this.onViewChanged,
    required this.showDivisionFilter,
    required this.selectedDivision,
    required this.divisionItems,
    required this.onDivisionChanged,
    required this.showSeasonFilter,
    required this.seasons,
    required this.activeSeasonId,
    required this.selectedSeasonId,
    required this.onSeasonChanged,
    required this.showPdf,
    required this.playersList,
    required this.leagueData,
    required this.formatFilter,
    required this.availableFormats,
    required this.showFormatFilter,
    required this.onFormatChanged,
  });

  @override
  Widget build(BuildContext context) {
    final filtersRow = <Widget>[];
    if (showSeasonFilter) {
      filtersRow.add(
        Expanded(
          child: DropdownButtonFormField<String?>(
            // Keyed on the value: a form field reads initialValue only once,
            // so a season swapped out from under it would keep showing.
            key: ValueKey<String?>(selectedSeasonId),
            initialValue: selectedSeasonId,
            decoration: const InputDecoration(labelText: 'Season'),
            isExpanded: true,
            items: [
              DropdownMenuItem<String?>(
                value: null,
                child: AppText.bodySmall('All seasons'),
              ),
              ...seasons.map(
                (s) => DropdownMenuItem<String?>(
                  value: s.id,
                  child: AppText.bodySmall(s.title),
                ),
              ),
            ],
            onChanged: onSeasonChanged,
          ),
        ),
      );
    }

    if (showFormatFilter && onFormatChanged != null) {
      if (filtersRow.isNotEmpty) {
        filtersRow.add(SizedBox(width: context.appSpacing.verticalSm));
      }
      filtersRow.add(
        Expanded(
          child: DropdownButtonFormField<LeaderboardFormatFilter?>(
            initialValue: formatFilter,
            decoration: const InputDecoration(labelText: 'Format'),
            isExpanded: true,
            hint: AppText.bodySmall('Overall'),
            items: [
              DropdownMenuItem<LeaderboardFormatFilter?>(
                value: null,
                child: AppText.bodySmall('Overall'),
              ),
              ...availableFormats.map(
                (f) => DropdownMenuItem<LeaderboardFormatFilter?>(
                  value: f,
                  child: AppText.bodySmall(f.label),
                ),
              ),
            ],
            onChanged: onFormatChanged,
          ),
        ),
      );
    }

    final controls = <Widget>[];

    if (!isCornhole) {
      final periods = [
        {'label': 'Scores', 'value': 'scores'},
        {'label': 'Standings', 'value': 'standings'},
      ];
      controls.add(
        Container(
          padding: context.appDimensions.paddingButtonTextCompact,
          child: ToggleButtons(
            isSelected: periods.map((p) => p['value'] == selectedView).toList(),
            onPressed: (idx) => onViewChanged(periods[idx]['value']!),
            borderRadius: BorderRadius.circular(8),
            constraints: const BoxConstraints(minHeight: 44, minWidth: 64),
            children: periods
                .map(
                  (p) => Padding(
                    padding: context.appDimensions.paddingButtonTextCompact,
                    child: AppText.bodySmall(p['label']!),
                  ),
                )
                .toList(),
          ),
        ),
      );
    }

    if (showDivisionFilter) {
      controls.add(
        Container(
          padding: context.appDimensions.paddingButtonTextCompact,
          decoration: BoxDecoration(
            color: context.appColors.surfaceMuted,
            borderRadius: BorderRadius.circular(
              context.appDimensions.radiusButton,
            ),
          ),
          child: DropdownButton<String>(
            value: selectedDivision,
            isDense: true,
            underline: const SizedBox.shrink(),
            icon: Icon(Icons.filter_list, color: context.appColors.textPrimary),
            onChanged: onDivisionChanged,
            items: divisionItems
                .map(
                  (code) => DropdownMenuItem<String>(
                    value: code,
                    child: AppText.bodySmall(
                      code == '__ALL__' ? 'All' : code,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                )
                .toList(),
          ),
        ),
      );
    }

    if (showPdf) {
      controls.add(
        GeneratePdfButton(playersList: playersList, leagueData: leagueData),
      );
    }

    return Padding(
      padding: context.appDimensions.paddingCard,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (filtersRow.isNotEmpty) Row(children: filtersRow),
          if (filtersRow.isNotEmpty)
            SizedBox(height: context.appSpacing.verticalSm),
          Wrap(
            spacing: context.appSpacing.verticalSm,
            runSpacing: context.appSpacing.verticalSm,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: controls,
          ),
        ],
      ),
    );
  }
}

class _StandingsTable extends StatefulWidget {
  final List<Map<String, dynamic>> players;

  const _StandingsTable({required this.players});

  @override
  State<_StandingsTable> createState() => _StandingsTableState();
}

class _StandingsTableState extends State<_StandingsTable> {
  @override
  Widget build(BuildContext context) {
    // Match the stats table UI: simple cells, sticky first two columns, horizontal scroll for the rest
    const double rankColW = 20;
    const double nameColW = 120;
    const double colW = 50; // width for each scrollable column

    final headerStyle = context.appText.body.copyWith(
      fontWeight: FontWeight.w600,
    );
    final rows = widget.players;
    final activeLeagueProvider = context.read<ActiveLeagueProvider>();
    final EventFormat? primaryFormat =
        activeLeagueProvider.activeLeague?.format ??
        ((activeLeagueProvider.eventSummaries?.isNotEmpty ?? false)
            ? activeLeagueProvider.eventSummaries!.first.format
            : null);
    final bool isCornhole = primaryFormat == EventFormat.cornhole;

    // LEFT (sticky) table: Rank + Player
    final leftRows = <TableRow>[
      TableRow(
        children: [_cell('#', headerStyle), _cell('Player', headerStyle)],
      ),
    ];

    // RIGHT (scrollable) table: MP, W, L, EP, EW, H%, Pts
    final rightRows = <TableRow>[
      TableRow(
        children: [
          if (isCornhole) ...[
            _cell('MP', headerStyle, center: true),
            _cell('W', headerStyle, center: true),
            _cell('L', headerStyle, center: true),
          ],
          _cell('H%', headerStyle, center: true),
          _cell('EP', headerStyle, center: true),
          _cell('EW', headerStyle, center: true),
          _cell('Pts', headerStyle, center: true),
        ],
      ),
    ];

    for (int i = 0; i < rows.length; i++) {
      final data = rows[i];
      final int rank = (data['pos'] as int?) ?? (i + 1);
      final String name =
          (data['player'] ?? data['displayName'] ?? data['name'] ?? 'Unknown')
              .toString();

      final int matches = (data['matches'] as int?) ?? 0;
      final int wins = (data['matchWins'] as int?) ?? 0;
      final int losses = (data['matchLosses'] as int?) ?? 0;
      final int events = (data['events'] as int?) ?? 0;
      final int eventWins =
          (data['eventWins'] as int?) ?? (data['wins'] as int? ?? 0);
      final double? hitPct = (data['hitPct'] is num)
          ? (data['hitPct'] as num).toDouble()
          : null;
      final int points = (data['points'] as int?) ?? 0;

      // LEFT row
      leftRows.add(
        TableRow(
          children: [
            _cell('$rank', context.appText.bodySmall),
            _cell(
              name,
              context.appText.bodySmall.copyWith(fontWeight: FontWeight.bold),
            ),
          ],
        ),
      );

      // RIGHT row
      rightRows.add(
        TableRow(
          children: [
            if (isCornhole) ...[
              _cell('$matches', context.appText.bodySmall, center: true),
              _cell('$wins', context.appText.bodySmall, center: true),
              _cell('$losses', context.appText.bodySmall, center: true),
            ],
            _cell(
              hitPct == null ? '–' : '${hitPct.round()}%',
              context.appText.bodySmall,
              center: true,
            ),
            _cell('$events', context.appText.bodySmall, center: true),
            _cell(
              '$eventWins',
              context.appText.bodySmall.copyWith(fontWeight: FontWeight.bold),
              center: true,
            ),
            _cell(
              '$points',
              context.appText.bodySmall.copyWith(fontWeight: FontWeight.bold),
              center: true,
            ),
          ],
        ),
      );
    }

    return Container(
      color: context.appColors.surface,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      child: SingleChildScrollView(
        // single vertical scroll just like the stats view
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Sticky left side
            SizedBox(
              width: rankColW + nameColW,
              child: Table(
                defaultVerticalAlignment: TableCellVerticalAlignment.middle,
                columnWidths: const {
                  0: FixedColumnWidth(rankColW),
                  1: FixedColumnWidth(nameColW),
                },
                children: leftRows,
              ),
            ),
            const HorizontalGap.small(),
            // Scrollable right side
            Expanded(
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Table(
                  defaultVerticalAlignment: TableCellVerticalAlignment.middle,
                  columnWidths: const {
                    0: FixedColumnWidth(colW),
                    1: FixedColumnWidth(colW),
                    2: FixedColumnWidth(colW),
                    3: FixedColumnWidth(69),
                    4: FixedColumnWidth(colW),
                    5: FixedColumnWidth(colW),
                    6: FixedColumnWidth(colW),
                  },
                  children: rightRows,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CornholeScoresTable extends StatelessWidget {
  final List<Map<String, dynamic>> players;
  const _CornholeScoresTable({required this.players});

  @override
  Widget build(BuildContext context) {
    const double rankColW = 24;
    const double nameColW = 140;
    const double colW = 50;

    final headerStyle = context.appText.body.copyWith(
      fontWeight: FontWeight.w600,
    );

    final leftRows = <TableRow>[
      TableRow(
        children: [_cell('#', headerStyle), _cell('Player', headerStyle)],
      ),
    ];

    final rightRows = <TableRow>[
      TableRow(
        children: [
          _cell('MP', headerStyle, center: true),
          _cell('W', headerStyle, center: true),
          _cell('L', headerStyle, center: true),
          _cell('H%', headerStyle, center: true),
        ],
      ),
    ];

    for (int i = 0; i < players.length; i++) {
      final data = players[i];
      final int rank = (data['pos'] as int?) ?? (i + 1);
      final String name =
          (data['player'] ?? data['displayName'] ?? data['name'] ?? 'Unknown')
              .toString();
      final int matches = (data['matches'] as int?) ?? 0;
      final int wins = (data['matchWins'] as int?) ?? 0;
      final int losses = (data['matchLosses'] as int?) ?? 0;
      final double? hitPct = (data['hitPct'] is num)
          ? (data['hitPct'] as num).toDouble()
          : null;

      leftRows.add(
        TableRow(
          children: [
            _cell('$rank', context.appText.bodySmall),
            _cell(
              name,
              context.appText.bodySmall.copyWith(fontWeight: FontWeight.bold),
            ),
          ],
        ),
      );

      rightRows.add(
        TableRow(
          children: [
            _cell('$matches', context.appText.bodySmall, center: true),
            _cell('$wins', context.appText.bodySmall, center: true),
            _cell('$losses', context.appText.bodySmall, center: true),
            _cell(
              hitPct != null ? '${hitPct.toStringAsFixed(0)}%' : '-',
              context.appText.bodySmall,
              center: true,
            ),
          ],
        ),
      );
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      scrollDirection: Axis.horizontal,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Table(
            columnWidths: const {
              0: FixedColumnWidth(rankColW),
              1: FixedColumnWidth(nameColW),
            },
            border: TableBorder.all(
              color: context.appColors.surfaceMutedStrong,
              width: 0.5,
            ),
            children: leftRows,
          ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Table(
              defaultColumnWidth: const FixedColumnWidth(colW),
              border: TableBorder.all(
                color: context.appColors.surfaceMutedStrong,
                width: 0.5,
              ),
              children: rightRows,
            ),
          ),
        ],
      ),
    );
  }
}

Widget _cell(String text, TextStyle style, {bool center = false}) {
  return Padding(
    padding: const EdgeInsets.symmetric(vertical: 8),
    child: Align(
      alignment: center ? Alignment.center : Alignment.centerLeft,
      child: Text(text, style: style),
    ),
  );
}
