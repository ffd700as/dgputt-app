import 'package:dgputt/components/filter_dropdown.dart';
import 'package:dgputt/services/league/season_service.dart';
import 'package:dgputt/models/valid_rounds_share.dart';
import 'package:dgputt/models/league_models.dart';
import 'package:dgputt/models/points_system.dart';
import 'package:dgputt/models/league_event_enums.dart';
import 'package:dgputt/providers/league/active_league/active_league_provider.dart';
import 'package:dgputt/providers/league/active_league/leaderboard_provider.dart';
import 'package:dgputt/screens/league/views/league/views/leaderboard/components/generate_pdf_button.dart';
import 'package:dgputt/screens/league/views/league/views/leaderboard/components/leaderboard_table.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/vertical_gap.dart';

class Leaderboard extends StatelessWidget {
  const Leaderboard({super.key, this.currentUid});

  /// The signed-in player, whose row is highlighted.
  final String? currentUid;

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider<LeaderboardProvider>(
      create: (_) => LeaderboardProvider(
        activeLeagueProvider: Provider.of<ActiveLeagueProvider>(
          context,
          listen: false,
        ),
      ),
      child: LeaderboardContent(currentUid: currentUid),
    );
  }
}

class LeaderboardContent extends StatefulWidget {
  const LeaderboardContent({super.key, this.currentUid});

  final String? currentUid;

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

    // Only divisions somebody in this season's table played in.
    final List<String> divisions = leaderboardProvider.availableDivisions(
      seasonFilter: _seasonFilter,
      formatFilter: effectiveFormatFilter,
    );
    // One picked for another season or format would leave the table empty.
    // While a refresh loads the events there is nothing to check it against.
    if (leagueData.events != null && !divisions.contains(_divisionFilter)) {
      _divisionFilter = null;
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
        final LeaderboardColumn column = effectiveView == 'standings'
            ? LeaderboardColumn.points
            : isCornholeFormatSelected
            ? LeaderboardColumn.wins
            : LeaderboardColumn.score;

        return Column(
          children: [
            _ControlsBar(
              isCornhole: hideScores,
              effectiveView: effectiveView,
              selectedView: _selectedView,
              onViewChanged: (val) => setState(() => _selectedView = val),
              divisions: divisions,
              selectedDivision: _divisionFilter,
              onDivisionChanged: (value) =>
                  setState(() => _divisionFilter = value),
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
                Container(
                  alignment: Alignment.centerLeft,
                  padding: EdgeInsets.symmetric(
                    horizontal: context.appSpacing.verticalSm,
                  ),
                  child: AppText.bodySmall(
                    note,
                    color: context.appColors.textMuted,
                  ),
                ),
              Expanded(
                child: SafeArea(
                  top: false,
                  minimum: EdgeInsets.all(context.appSpacing.verticalSm),
                  child: Align(
                    alignment: Alignment.topCenter,
                    child: LeaderboardTable(
                      column: column,
                      rows: [
                        for (final (i, data) in playersList.indexed)
                          LeaderboardRow.fromData(
                            data,
                            column: column,
                            index: i,
                            currentUid: widget.currentUid,
                          ),
                      ],
                    ),
                  ),
                ),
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
  final List<String> divisions;
  final String? selectedDivision;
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
    required this.divisions,
    required this.selectedDivision,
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
    final ValueChanged<LeaderboardFormatFilter?>? formatChanged =
        showFormatFilter ? onFormatChanged : null;
    final filters = <Widget>[
      if (showSeasonFilter)
        FilterDropdown<String?>(
          semanticLabel: 'Season',
          options: [
            const FilterOption(value: null, label: 'All seasons'),
            for (final s in seasons) FilterOption(value: s.id, label: s.title),
          ],
          selected: selectedSeasonId,
          onChanged: onSeasonChanged,
        ),
      if (formatChanged != null)
        FilterDropdown<LeaderboardFormatFilter?>(
          semanticLabel: 'Format',
          options: [
            const FilterOption(value: null, label: 'Overall'),
            for (final f in availableFormats)
              FilterOption(value: f, label: f.label),
          ],
          selected: formatFilter,
          onChanged: formatChanged,
        ),
      if (divisions.isNotEmpty)
        FilterDropdown<String?>(
          semanticLabel: 'Division',
          options: [
            const FilterOption(value: null, label: 'All divisions'),
            for (final d in divisions) FilterOption(value: d, label: d),
          ],
          selected: selectedDivision,
          onChanged: onDivisionChanged,
        ),
    ];

    final controls = <Widget>[];

    if (!isCornhole) {
      final periods = [
        {'label': 'Scores', 'value': 'scores'},
        {'label': 'Standings', 'value': 'standings'},
      ];
      controls.add(
        ToggleButtons(
          isSelected: periods.map((p) => p['value'] == selectedView).toList(),
          onPressed: (idx) => onViewChanged(periods[idx]['value']!),
          // Plain text, so the theme can color the selected one.
          children: [
            for (final p in periods)
              Padding(
                padding: context.appDimensions.paddingButtonTextCompact,
                child: Text(p['label']!),
              ),
          ],
        ),
      );
    }

    if (showPdf) {
      controls.add(
        GeneratePdfButton(playersList: playersList, leagueData: leagueData),
      );
    }

    final double edge = context.appSpacing.verticalSm;
    final EdgeInsets card = context.appDimensions.paddingCard;
    return Padding(
      // Where the pulldowns sit on the Stats tab, so they stay put when
      // switching between the two.
      padding: EdgeInsets.fromLTRB(edge, edge + card.top, edge, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (filters.isNotEmpty) ...[
            Wrap(
              spacing: context.appSpacing.verticalSm,
              runSpacing: context.appSpacing.verticalSm,
              children: filters,
            ),
            const VerticalGap.small(),
          ],
          if (controls.isNotEmpty)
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
