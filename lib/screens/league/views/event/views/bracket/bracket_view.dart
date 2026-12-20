import 'package:dgputt/components/error_snackbar.dart';
import 'package:dgputt/components/rating/player_rating_label.dart';
import 'package:dgputt/components/success_snackbar.dart';
import 'package:dgputt/design_system/app_button.dart';
import 'package:dgputt/design_system/horizontal_gap.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/models/cornhole_models.dart';
import 'package:dgputt/models/league_event_enums.dart';
import 'package:dgputt/models/league_models.dart';
import 'package:dgputt/providers/league_event_provider.dart';
import 'package:dgputt/screens/league/views/event/components/td_tools/teams_setup/teams_setup.dart';
import 'package:dgputt/screens/league/views/event/cornhole/components/results/match_card.dart';
import 'package:dgputt/screens/league/views/event/views/results/components/player_identity_tokens.dart';
import 'package:dgputt/services/league/bracket_view_service.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

class BracketView extends StatelessWidget {
  const BracketView({
    super.key,
    this.showAdminTools = false,
    this.showStageTabs = true,
    this.stageIndex,
    this.enableTdCornholeEdit = false,
    this.onEditCornholeMatch,
  });

  final bool showAdminTools;
  final bool showStageTabs;
  final int? stageIndex;
  final bool enableTdCornholeEdit;
  final Future<void> Function(int roundIndex, Map<String, dynamic> match)?
  onEditCornholeMatch;

  @override
  Widget build(BuildContext context) {
    return Consumer<LeagueEventProvider>(
      builder: (context, value, _) {
        if (value.eventRef == null) {
          return const SizedBox.shrink();
        }
        return StreamBuilder(
          stream: value.eventRef!.child('matches').onValue,
          builder: (context, snapshot) {
            final DatabaseEvent? dbEvent = snapshot.hasData
                ? snapshot.data as DatabaseEvent
                : null;
            final dynamic raw = dbEvent?.snapshot.value;
            final List<Map<String, dynamic>> rounds =
                BracketViewService.parseRounds(raw);

            return Column(
              children: [
                if (showAdminTools) _AdminTools(value: value),
                if (rounds.isEmpty)
                  Expanded(
                    child: Center(
                      child: AppText.body('Bracket not generated yet.'),
                    ),
                  )
                else
                  _buildBody(context, value, rounds),
              ],
            );
          },
        );
      },
    );
  }

  Widget _buildBody(
    BuildContext context,
    LeagueEventProvider value,
    List<Map<String, dynamic>> rounds,
  ) {
    final List<Map<String, dynamic>> displayRounds = rounds.reversed.toList();

    if (stageIndex != null) {
      final int idx = stageIndex!.clamp(0, rounds.length - 1);
      return Expanded(
        child: ListView(
          children: [
            _RoundBlock(
              round: rounds[idx],
              value: value,
              enableTdCornholeEdit: enableTdCornholeEdit,
              onEditCornholeMatch: onEditCornholeMatch,
            ),
          ],
        ),
      );
    }

    if (!showStageTabs) {
      return Expanded(
        child: ListView(
          children: [
            for (final round in rounds)
              _RoundBlock(
                round: round,
                value: value,
                enableTdCornholeEdit: enableTdCornholeEdit,
                onEditCornholeMatch: onEditCornholeMatch,
              ),
          ],
        ),
      );
    }

    return Expanded(
      child: DefaultTabController(
        key: ValueKey<String>('${rounds.length}-${value.currentRound}'),
        length: rounds.length + 1,
        initialIndex: (() {
          final int roundIdx = value.currentRound - 1;
          if (roundIdx < 0) return 0; // Summary when no active round
          final int clampedRound = roundIdx >= rounds.length
              ? rounds.length - 1
              : roundIdx;
          final int reversedIndex = (rounds.length - 1) - clampedRound;
          return reversedIndex + 1; // +1 because Summary is tab 0
        })(),
        child: Column(
          children: [
            TabBar(
              isScrollable: true,
              indicatorColor: context.appColors.secondary,
              labelColor: context.appColors.textPrimary,
              unselectedLabelColor: context.appColors.textMuted,
              tabs:
                  const [Tab(text: 'Summary')] +
                  [
                    for (final round in displayRounds)
                      Tab(text: round['shortName']?.toString() ?? 'Round'),
                  ],
            ),
            const VerticalGap.small(),
            Expanded(
              child: TabBarView(
                children: [
                  _BracketSummaryTab(rounds: rounds, value: value),
                  for (final round in displayRounds)
                    ListView(
                      children: [
                        _RoundBlock(
                          round: round,
                          value: value,
                          enableTdCornholeEdit: enableTdCornholeEdit,
                          onEditCornholeMatch: onEditCornholeMatch,
                        ),
                      ],
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BracketSummaryTab extends StatefulWidget {
  const _BracketSummaryTab({required this.rounds, required this.value});

  final List<Map<String, dynamic>> rounds;
  final LeagueEventProvider value;

  @override
  State<_BracketSummaryTab> createState() => _BracketSummaryTabState();
}

class _BracketSummaryTabState extends State<_BracketSummaryTab> {
  BracketSummarySort _sortMode = BracketSummarySort.position;

  @override
  Widget build(BuildContext context) {
    final List<Map<String, dynamic>> rows =
        BracketViewService.computeSummaryRows(widget.rounds, sort: _sortMode);

    String pct(Map<String, dynamic> r) {
      final int hits = (r['hits'] as int?) ?? 0;
      final int attempts = (r['attempts'] as int?) ?? 0;
      if (attempts <= 0) return '-';
      return '${((hits / attempts) * 100).round()}%';
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(10, 0, 10, 12),
      children: [
        AppText.body('Tournament Summary', fontWeight: FontWeight.bold),
        const VerticalGap.small(),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            AppText.bodySmall('Sort by:'),
            const HorizontalGap.small(),
            DropdownButtonHideUnderline(
              child: DropdownButton<BracketSummarySort>(
                borderRadius: BorderRadius.circular(16),
                elevation: 1,
                value: _sortMode,
                style: context.appText.bodySmall.copyWith(
                  fontWeight: FontWeight.bold,
                ),
                onChanged: (mode) {
                  if (mode == null) return;
                  setState(() => _sortMode = mode);
                },
                items: BracketSummarySort.values
                    .map(
                      (mode) => DropdownMenuItem(
                        value: mode,
                        child: Text(_sortOptionLabel(mode)),
                      ),
                    )
                    .toList(),
              ),
            ),
          ],
        ),
        const VerticalGap.small(),
        Table(
          columnWidths: const {
            0: FixedColumnWidth(34),
            1: FlexColumnWidth(),
            2: FixedColumnWidth(44),
            3: FixedColumnWidth(52),
            4: FixedColumnWidth(42),
          },
          defaultVerticalAlignment: TableCellVerticalAlignment.middle,
          children: [
            TableRow(
              decoration: BoxDecoration(
                color: context.appColors.surfaceMuted,
                borderRadius: BorderRadius.circular(10),
              ),
              children: [
                _cell(
                  '#',
                  context.appText.label.copyWith(fontWeight: FontWeight.bold),
                  align: TextAlign.right,
                ),
                _cell(
                  'Player',
                  context.appText.label.copyWith(fontWeight: FontWeight.bold),
                ),
                _cell(
                  'W',
                  context.appText.label.copyWith(fontWeight: FontWeight.bold),
                  align: TextAlign.right,
                ),
                _cell(
                  'Hit%',
                  context.appText.label.copyWith(fontWeight: FontWeight.bold),
                  align: TextAlign.right,
                ),
                _cell(
                  'Stg',
                  context.appText.label.copyWith(fontWeight: FontWeight.bold),
                  align: TextAlign.right,
                ),
              ],
            ),
            const TableRow(
              children: [
                VerticalGap.small(),
                SizedBox.shrink(),
                SizedBox.shrink(),
                SizedBox.shrink(),
                SizedBox.shrink(),
              ],
            ),
            for (int i = 0; i < rows.length; i++) ...[
              TableRow(
                decoration: BoxDecoration(
                  color: context.appColors.surface,
                  borderRadius: BorderRadius.circular(10),
                ),
                children: [
                  _clickableCell(
                    '${rows[i]['position'] ?? i + 1}',
                    context.appText.bodySmall.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                    align: TextAlign.right,
                    onTap: () => _showPlayerMatchesBottomSheet(
                      context,
                      rows[i]['uid']?.toString() ?? '',
                      rows[i]['name']?.toString() ?? '',
                    ),
                  ),
                  _clickableCell(
                    rows[i]['name']?.toString() ?? '',
                    context.appText.bodySmall.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                    onTap: () => _showPlayerMatchesBottomSheet(
                      context,
                      rows[i]['uid']?.toString() ?? '',
                      rows[i]['name']?.toString() ?? '',
                    ),
                  ),
                  _clickableCell(
                    '${rows[i]['wins'] ?? 0}',
                    context.appText.bodySmall,
                    align: TextAlign.right,
                    onTap: () => _showPlayerMatchesBottomSheet(
                      context,
                      rows[i]['uid']?.toString() ?? '',
                      rows[i]['name']?.toString() ?? '',
                    ),
                  ),
                  _clickableCell(
                    pct(rows[i]),
                    context.appText.bodySmall,
                    align: TextAlign.right,
                    onTap: () => _showPlayerMatchesBottomSheet(
                      context,
                      rows[i]['uid']?.toString() ?? '',
                      rows[i]['name']?.toString() ?? '',
                    ),
                  ),
                  _clickableCell(
                    (rows[i]['outStage']?.toString().isNotEmpty ?? false)
                        ? rows[i]['outStage']!.toString()
                        : '',
                    context.appText.bodySmall.copyWith(
                      color: context.appColors.textMuted,
                    ),
                    align: TextAlign.right,
                    onTap: () => _showPlayerMatchesBottomSheet(
                      context,
                      rows[i]['uid']?.toString() ?? '',
                      rows[i]['name']?.toString() ?? '',
                    ),
                  ),
                ],
              ),
              const TableRow(
                children: [
                  VerticalGap.small(),
                  SizedBox(),
                  SizedBox(),
                  SizedBox(),
                  SizedBox(),
                ],
              ),
            ],
          ],
        ),
      ],
    );
  }

  Widget _cell(String text, TextStyle? style, {TextAlign? align}) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      child: AppText.bodySmall(
        text,
        context: context,
        textAlign: align ?? TextAlign.start,
        fontWeight: style?.fontWeight,
        color: style?.color,
      ),
    );
  }

  Widget _clickableCell(
    String text,
    TextStyle? style, {
    TextAlign? align,
    VoidCallback? onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: AppText.bodySmall(
          text,
          context: context,
          textAlign: align ?? TextAlign.start,
          fontWeight: style?.fontWeight,
          color: style?.color,
        ),
      ),
    );
  }

  String _sortOptionLabel(BracketSummarySort sort) {
    switch (sort) {
      case BracketSummarySort.position:
        return 'Position';
      case BracketSummarySort.hitPct:
        return 'Hit%';
    }
  }

  void _showPlayerMatchesBottomSheet(
    BuildContext context,
    String playerUid,
    String playerName,
  ) {
    if (playerUid.isEmpty || playerUid == 'BYE') return;

    // The summary row only carries wins/hits/stage, not a roster player, so
    // rating and identity (flag/PDGA) have to be looked up here - the same
    // gap that left this sheet without them in the first place.
    final LeaguePlayer player = widget.value.players.firstWhere(
      (p) => p.uid == playerUid,
      orElse: () => LeaguePlayer(uid: playerUid, displayName: playerName),
    );

    final List<_BracketPlayerMatchDetails> playerMatches = [];
    for (final round in widget.rounds) {
      final int roundIndex = (round['index'] as num?)?.toInt() ?? 0;
      final String stageName =
          round['name']?.toString() ?? 'Round ${roundIndex + 1}';
      final List<dynamic> matches =
          round['matches'] as List<dynamic>? ?? const [];
      for (final dynamic raw in matches) {
        if (raw is! Map) continue;
        final Map<String, dynamic> m = Map<String, dynamic>.from(raw);
        final String uidA = m['playerAId']?.toString() ?? '';
        final String uidB = m['playerBId']?.toString() ?? '';
        if (uidA != playerUid && uidB != playerUid) continue;
        playerMatches.add(
          _BracketPlayerMatchDetails(
            roundIndex: roundIndex,
            stageName: stageName,
            match: _toCornholeMatch(m),
          ),
        );
      }
    }

    playerMatches.sort((a, b) {
      final int roundCompare = b.roundIndex.compareTo(a.roundIndex);
      if (roundCompare != 0) return roundCompare;
      return -CornholeMatch.compareByNumberThenId(a.match, b.match);
    });

    // The newest rated match has the rating the player ended on, and the
    // changes add up to the event's.
    int? ratingAfter;
    int? ratingDelta;
    for (final _BracketPlayerMatchDetails info in playerMatches) {
      final CornholeMatchRatingChange? change = info.match.ratingChangeFor(
        playerUid,
      );
      if (change == null) continue;
      ratingAfter ??= change.newRating;
      ratingDelta = (ratingDelta ?? 0) + change.delta;
    }

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (sheetContext) {
        return FractionallySizedBox(
          heightFactor: 0.9,
          child: Container(
            decoration: BoxDecoration(
              color: context.appColors.surface,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(24),
              ),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const VerticalGap.custom(12),
                Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: context.appColors.onSurface,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            AppText.heading2(playerName),
                            const VerticalGap.tiny(),
                            Row(
                              children: [
                                Flexible(
                                  child: Text(
                                    playerMatches.isEmpty
                                        ? 'No matches yet'
                                        : '${playerMatches.length} ${playerMatches.length == 1 ? 'match' : 'matches'}',
                                    overflow: TextOverflow.ellipsis,
                                    style: context.appText.bodySmall.copyWith(
                                      color: context.appColors.onSurface,
                                    ),
                                  ),
                                ),
                                PlayerRatingLabel(
                                  uid: playerUid,
                                  rating: ratingAfter,
                                  delta: ratingDelta,
                                  compact: false,
                                  wrap: (context, child) => Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      AppText.bodySmall(
                                        ' • ',
                                        color: context.appColors.textMuted,
                                      ),
                                      child,
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            if (PlayerIdentityTokens.hasAny(player)) ...[
                              const VerticalGap.tiny(),
                              PlayerIdentityTokens(player: player),
                            ],
                          ],
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close),
                        onPressed: () => Navigator.of(sheetContext).maybePop(),
                      ),
                    ],
                  ),
                ),
                const Divider(height: 1),
                Expanded(
                  child: playerMatches.isEmpty
                      ? Center(
                          child: AppText.bodySmall('No matches to show yet.'),
                        )
                      : ListView.separated(
                          padding: const EdgeInsets.only(
                            left: 12,
                            right: 12,
                            top: 12,
                            bottom: 24,
                          ),
                          itemBuilder: (context, index) {
                            final info = playerMatches[index];
                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                  ),
                                  child: AppText.bodySmall(
                                    info.stageName,
                                    fontWeight: FontWeight.bold,
                                    color: context.appColors.onSurface,
                                  ),
                                ),
                                const VerticalGap.small(),
                                MatchCard(
                                  match: info.match,
                                  roundIndex: info.roundIndex,
                                ),
                              ],
                            );
                          },
                          separatorBuilder: (_, _) =>
                              const VerticalGap.custom(12),
                          itemCount: playerMatches.length,
                        ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  CornholeMatch _toCornholeMatch(Map<String, dynamic> match) {
    final String uidA = match['playerAId']?.toString() ?? '';
    final String uidB = match['playerBId']?.toString() ?? '';
    final String nameA = match['playerASlot']?.toString() ?? uidA;
    final String nameB = match['playerBSlot']?.toString() ?? uidB;
    final String status = match['status']?.toString().toLowerCase() ?? '';
    final bool isBye = uidA == 'BYE' || uidB == 'BYE';
    final bool dbFinished =
        status == 'done' || status == 'walkover' || status == 'bye';
    final bool finished = dbFinished || isBye;

    final int scoreA = (match['scoreA'] as num?)?.toInt() ?? 0;
    final int scoreB = (match['scoreB'] as num?)?.toInt() ?? 0;
    String winner = match['winnerId']?.toString() ?? '';
    if (winner.isEmpty && finished) {
      if (isBye) {
        if (uidA == 'BYE' && uidB.isNotEmpty) {
          winner = uidB;
        } else if (uidB == 'BYE' && uidA.isNotEmpty) {
          winner = uidA;
        }
      } else if (scoreA != scoreB) {
        winner = scoreA > scoreB ? uidA : uidB;
      }
    }
    final List<dynamic> seqA =
        (match['sequencesA'] as List?)?.toList() ?? const <dynamic>[];
    final List<dynamic> seqB =
        (match['sequencesB'] as List?)?.toList() ?? const <dynamic>[];
    final List<dynamic> tieBreakSeqA =
        (match['tieBreakSequencesA'] as List?)?.toList() ?? const <dynamic>[];
    final List<dynamic> tieBreakSeqB =
        (match['tieBreakSequencesB'] as List?)?.toList() ?? const <dynamic>[];
    final List<dynamic> membersA =
        (match['membersA'] as List?)?.toList() ?? const <dynamic>[];
    final List<dynamic> membersB =
        (match['membersB'] as List?)?.toList() ?? const <dynamic>[];

    List<Map<String, dynamic>> normalizeMembers(
      List<dynamic> rawMembers,
      String fallbackUid,
      String fallbackName,
      List<dynamic> fallbackSeq,
    ) {
      final List<Map<String, dynamic>> normalized = rawMembers
          .whereType<Map>()
          .map((m) => Map<String, dynamic>.from(m))
          .toList();
      if (normalized.isNotEmpty) return normalized;
      return <Map<String, dynamic>>[
        <String, dynamic>{
          'uid': fallbackUid,
          'displayName': fallbackName,
          'sequences': fallbackSeq,
        },
      ];
    }

    return CornholeMatch(
      id: match['matchId']?.toString(),
      shortId: match['humanShortId']?.toString() ?? match['code']?.toString(),
      player1: <String, dynamic>{
        'uid': uidA,
        'displayName': nameA,
        'score': scoreA,
        'winner': winner.isNotEmpty && winner == uidA,
        'sequences': seqA,
        'puttsPerSequence': match['puttsPerSequenceA'] ?? const <dynamic>[],
        'madePerSequence': match['madePerSequenceA'] ?? const <dynamic>[],
        'tieBreakSequences': tieBreakSeqA,
        'members': normalizeMembers(membersA, uidA, nameA, seqA),
      },
      player2: <String, dynamic>{
        'uid': uidB,
        'displayName': nameB,
        'score': scoreB,
        'winner': winner.isNotEmpty && winner == uidB,
        'sequences': seqB,
        'puttsPerSequence': match['puttsPerSequenceB'] ?? const <dynamic>[],
        'madePerSequence': match['madePerSequenceB'] ?? const <dynamic>[],
        'tieBreakSequences': tieBreakSeqB,
        'members': normalizeMembers(membersB, uidB, nameB, seqB),
      },
      finished: finished,
      started: true,
      number: ((match['index'] as num?)?.toInt() ?? 0) + 1,
      ratingSummary: match['ratingSummary'] as Map<String, dynamic>?,
    );
  }
}

class _BracketPlayerMatchDetails {
  const _BracketPlayerMatchDetails({
    required this.roundIndex,
    required this.stageName,
    required this.match,
  });

  final int roundIndex;
  final String stageName;
  final CornholeMatch match;
}

class _AdminTools extends StatelessWidget {
  const _AdminTools({required this.value});

  final LeagueEventProvider value;

  @override
  Widget build(BuildContext context) {
    final bool bracketGenerated = value.matchesPerRound.values.any(
      (roundMatches) => roundMatches.isNotEmpty,
    );
    final bool needsTeamsSetup = value.isDoubles;
    final bool teamsReady = !needsTeamsSetup || value.allDoublesPaired;
    final bool canGenerateBracket = teamsReady;
    final int checkedInCount = value.checkedInPlayers.length;
    final int totalRegisteredCount = value.players.length;
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: context.appColors.surfaceMuted,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.admin_panel_settings, size: 16),
              const HorizontalGap.small(),
              Expanded(
                child: AppText.bodySmall(
                  '$checkedInCount/$totalRegisteredCount players checked in',
                ),
              ),
            ],
          ),
          const VerticalGap.small(),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (needsTeamsSetup) TeamsSetup(index: 0, value: value),
              if (!value.bracketScoresEntered)
                AppButton.primary(
                  size: AppButtonSize.compact,
                  label: bracketGenerated
                      ? 'Re-generate bracket'
                      : 'Generate bracket',
                  disabled: !canGenerateBracket,
                  onPressed: () async {
                    final BracketDrawMode? mode = await _pickDrawMode(
                      context,
                      canSeedByPlacement: value.canSeedBracketByPlacement,
                    );
                    if (mode == null || !context.mounted) return;
                    try {
                      await value.generateBracket(drawMode: mode);
                      if (!context.mounted) return;
                      showSuccessSnackbar('Bracket generated', switch (mode) {
                        BracketDrawMode.random =>
                          'Drawn at random. Matches have been created.',
                        BracketDrawMode.rating =>
                          'Seeded by putting rating. Matches have been '
                              'created.',
                        BracketDrawMode.placement =>
                          'Seeded by placement from the copied event. '
                              'Matches have been created.',
                      }, context);
                    } catch (e) {
                      if (!context.mounted) return;
                      showErrorSnackbar(
                        'Generate failed',
                        e.toString(),
                        context,
                      );
                    }
                  },
                ),
            ],
          ),
          if (!teamsReady && !value.bracketScoresEntered) ...[
            const VerticalGap.small(),
            AppText.bodySmall(
              'Team setup is required before generating the bracket.',
              color: context.appColors.textMuted,
            ),
          ],
        ],
      ),
    );
  }
}

/// Asks how to draw the bracket, at the moment it is drawn.
///
/// Placement is only offered when somebody actually carries one, since a
/// placement draw has nothing to rank on otherwise.
Future<BracketDrawMode?> _pickDrawMode(
  BuildContext context, {
  required bool canSeedByPlacement,
}) {
  return showDialog<BracketDrawMode>(
    context: context,
    builder: (dialogCtx) {
      Widget option({
        required BracketDrawMode mode,
        required IconData icon,
        required String title,
        required String subtitle,
      }) {
        return ListTile(
          contentPadding: EdgeInsets.zero,
          leading: Icon(icon, color: dialogCtx.appColors.secondary),
          title: AppText.body(title, fontWeight: FontWeight.bold),
          subtitle: AppText.bodySmall(subtitle),
          onTap: () => Navigator.of(dialogCtx).pop(mode),
        );
      }

      return AlertDialog(
        title: AppText.body('Draw the bracket', fontWeight: FontWeight.bold),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              option(
                mode: BracketDrawMode.random,
                icon: Icons.shuffle,
                title: 'Random',
                subtitle: 'Shuffle the field. No seeds.',
              ),
              option(
                mode: BracketDrawMode.rating,
                icon: Icons.trending_up,
                title: 'Seed by rating',
                subtitle:
                    'Rank by putting rating, strongest apart for as long as '
                    'possible. Byes go to the top seeds.',
              ),
              if (canSeedByPlacement)
                option(
                  mode: BracketDrawMode.placement,
                  icon: Icons.emoji_events_outlined,
                  title: 'Seed by placement',
                  subtitle:
                      'Rank by where players finished in the event they were '
                      'copied from.',
                ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop(),
            child: AppText.body(
              'Cancel',
              fontWeight: FontWeight.bold,
              color: dialogCtx.appColors.textMuted,
            ),
          ),
        ],
      );
    },
  );
}

class _RoundBlock extends StatelessWidget {
  const _RoundBlock({
    required this.round,
    required this.value,
    required this.enableTdCornholeEdit,
    required this.onEditCornholeMatch,
  });

  final Map<String, dynamic> round;
  final LeagueEventProvider value;
  final bool enableTdCornholeEdit;
  final Future<void> Function(int roundIndex, Map<String, dynamic> match)?
  onEditCornholeMatch;

  String _nameForUid(String? uid) {
    if (uid == null || uid.isEmpty) return '';
    for (final p in value.players) {
      if (p.uid == uid) return p.displayName ?? uid;
    }
    return uid;
  }

  String _slotLabel(Map<String, dynamic> match, String side) {
    final String uidKey = side == 'A' ? 'playerAId' : 'playerBId';
    final String slotKey = side == 'A' ? 'playerASlot' : 'playerBSlot';
    final String sourceKey = side == 'A' ? 'sourceA' : 'sourceB';

    final String? uid = match[uidKey]?.toString();
    final String? slot = match[slotKey]?.toString();
    final String direct = _nameForUid(uid);

    if (direct.isNotEmpty) return direct;
    if (slot != null && slot.toUpperCase() == 'BYE') {
      return 'BYE';
    }
    if (slot != null && slot.isNotEmpty) return slot;

    final String? source = match[sourceKey]?.toString();
    if (source != null && source.isNotEmpty) {
      return 'Winner $source';
    }

    return 'TBD';
  }

  CornholeMatch? _existingMatchById(
    int roundIndex,
    String matchId,
    String shortId,
  ) {
    if (matchId.isEmpty && shortId.isEmpty) return null;
    final List<CornholeMatch> roundMatches =
        value.matchesPerRound[roundIndex] ?? const <CornholeMatch>[];
    for (final m in roundMatches) {
      final String id = m.id?.toString().trim() ?? '';
      final String sid = m.shortId?.toString().trim() ?? '';
      if (matchId.isNotEmpty && id == matchId) return m;
      if (shortId.isNotEmpty && sid == shortId) return m;
    }
    return null;
  }

  CornholeMatch _toCornholeMatch(Map<String, dynamic> match, int roundIndex) {
    final String matchId = match['matchId']?.toString() ?? '';
    final String shortId =
        match['humanShortId']?.toString() ?? match['code']?.toString() ?? '';
    final CornholeMatch? existing = _existingMatchById(
      roundIndex,
      matchId,
      shortId,
    );
    if (existing != null) {
      final String left = _slotLabel(match, 'A');
      final String right = _slotLabel(match, 'B');
      final Map<String, dynamic> player1 = Map<String, dynamic>.from(
        existing.player1,
      );
      final Map<String, dynamic> player2 = Map<String, dynamic>.from(
        existing.player2,
      );
      final String p1Name = player1['displayName']?.toString().trim() ?? '';
      final String p2Name = player2['displayName']?.toString().trim() ?? '';
      if (p1Name.isEmpty) {
        player1['displayName'] = left;
      }
      if (p2Name.isEmpty) {
        player2['displayName'] = right;
      }
      return CornholeMatch(
        id: existing.id,
        shortId: shortId.isNotEmpty ? shortId : existing.shortId,
        player1: player1,
        player2: player2,
        finished: existing.finished,
        started: existing.started,
        number: existing.number,
        suddenDeath: existing.suddenDeath,
        startingMemberOffset: existing.startingMemberOffset,
        ratingSummary: existing.ratingSummary,
      );
    }

    final String left = _slotLabel(match, 'A');
    final String right = _slotLabel(match, 'B');
    final String? aUid = match['playerAId']?.toString();
    final String? bUid = match['playerBId']?.toString();
    final int scoreA = (match['scoreA'] as num?)?.toInt() ?? 0;
    final int scoreB = (match['scoreB'] as num?)?.toInt() ?? 0;
    String winnerId = match['winnerId']?.toString() ?? '';
    final List<dynamic> seqA =
        (match['sequencesA'] as List?)?.toList() ?? const <dynamic>[];
    final List<dynamic> seqB =
        (match['sequencesB'] as List?)?.toList() ?? const <dynamic>[];
    final List<dynamic> tieBreakSeqA =
        (match['tieBreakSequencesA'] as List?)?.toList() ?? const <dynamic>[];
    final List<dynamic> tieBreakSeqB =
        (match['tieBreakSequencesB'] as List?)?.toList() ?? const <dynamic>[];
    final List<dynamic> membersA =
        (match['membersA'] as List?)?.toList() ?? const <dynamic>[];
    final List<dynamic> membersB =
        (match['membersB'] as List?)?.toList() ?? const <dynamic>[];
    final bool isBye =
        right.toUpperCase() == 'BYE' || left.toUpperCase() == 'BYE';
    if (winnerId.isEmpty) {
      if (isBye) {
        if ((aUid ?? '') == 'BYE' && (bUid ?? '').isNotEmpty) {
          winnerId = bUid!;
        } else if ((bUid ?? '') == 'BYE' && (aUid ?? '').isNotEmpty) {
          winnerId = aUid!;
        }
      } else if (scoreA != scoreB) {
        winnerId = scoreA > scoreB ? (aUid ?? '') : (bUid ?? '');
      }
    }
    String digitsOnly(String input) {
      final StringBuffer out = StringBuffer();
      for (final int code in input.codeUnits) {
        if (code >= 48 && code <= 57) out.writeCharCode(code);
      }
      return out.toString();
    }

    final int? number = int.tryParse(
      digitsOnly(match['humanShortId']?.toString() ?? ''),
    );

    final String status = match['status']?.toString().toLowerCase() ?? '';
    final bool dbFinished =
        status == 'done' || status == 'walkover' || status == 'bye';
    return CornholeMatch(
      id: matchId.isNotEmpty ? matchId : null,
      shortId: shortId.isNotEmpty ? shortId : null,
      player1: <String, dynamic>{
        'uid': (aUid != null && aUid.isNotEmpty) ? aUid : left,
        'displayName': left,
        'sequences': seqA,
        'puttsPerSequence': match['puttsPerSequenceA'] ?? const <dynamic>[],
        'madePerSequence': match['madePerSequenceA'] ?? const <dynamic>[],
        'tieBreakSequences': tieBreakSeqA,
        'score': scoreA,
        'winner': winnerId.isNotEmpty && winnerId == aUid,
        'members': membersA.isNotEmpty
            ? membersA
            : <Map<String, dynamic>>[
                <String, dynamic>{
                  'uid': (aUid != null && aUid.isNotEmpty) ? aUid : left,
                  'displayName': left,
                  'sequences': seqA,
                },
              ],
      },
      player2: <String, dynamic>{
        'uid': (bUid != null && bUid.isNotEmpty) ? bUid : right,
        'displayName': right,
        'sequences': seqB,
        'puttsPerSequence': match['puttsPerSequenceB'] ?? const <dynamic>[],
        'madePerSequence': match['madePerSequenceB'] ?? const <dynamic>[],
        'tieBreakSequences': tieBreakSeqB,
        'score': scoreB,
        'winner': winnerId.isNotEmpty && winnerId == bUid,
        'members': membersB.isNotEmpty
            ? membersB
            : <Map<String, dynamic>>[
                <String, dynamic>{
                  'uid': (bUid != null && bUid.isNotEmpty) ? bUid : right,
                  'displayName': right,
                  'sequences': seqB,
                },
              ],
      },
      finished: dbFinished || isBye,
      started: true,
      number: number,
      ratingSummary: match['ratingSummary'] as Map<String, dynamic>?,
    );
  }

  @override
  Widget build(BuildContext context) {
    final String roundName = round['name']?.toString() ?? 'Round';
    final List<dynamic> rawMatches =
        round['matches'] as List<dynamic>? ?? const [];
    final List<Map<String, dynamic>> matches = rawMatches
        .whereType<Map>()
        .map((m) => Map<String, dynamic>.from(m))
        .toList();

    bool isWalkoverLike(Map<String, dynamic> m) {
      final String status = m['status']?.toString().toLowerCase() ?? '';
      if (status == 'bye' || status == 'walkover') return true;
      final String? aUid = m['playerAId']?.toString();
      final String? bUid = m['playerBId']?.toString();
      final String slotA = m['playerASlot']?.toString().toUpperCase() ?? '';
      final String slotB = m['playerBSlot']?.toString().toUpperCase() ?? '';
      return aUid == 'BYE' || bUid == 'BYE' || slotA == 'BYE' || slotB == 'BYE';
    }

    int matchNo(Map<String, dynamic> m) {
      final String raw = m['humanShortId']?.toString() ?? '';
      final StringBuffer digits = StringBuffer();
      for (final int code in raw.codeUnits) {
        if (code >= 48 && code <= 57) digits.writeCharCode(code);
      }
      final int? n = int.tryParse(digits.toString());
      if (n != null) return n;
      final dynamic idx = m['index'];
      if (idx is num) return idx.toInt() + 1;
      return 9999;
    }

    matches.sort((a, b) {
      final bool aWalk = isWalkoverLike(a);
      final bool bWalk = isWalkoverLike(b);
      if (aWalk != bWalk) return aWalk ? 1 : -1; // walkovers always at bottom
      return matchNo(a).compareTo(matchNo(b));
    });

    final String? currentUid = value.uid;
    final String? currentPairId = value.pairIdForUid(currentUid);
    if (currentUid != null && currentUid.isNotEmpty) {
      int userMatchIndex = -1;
      for (int i = 0; i < matches.length; i++) {
        final String aUid = matches[i]['playerAId']?.toString() ?? '';
        final String bUid = matches[i]['playerBId']?.toString() ?? '';
        final bool mine =
            aUid == currentUid ||
            bUid == currentUid ||
            (currentPairId != null &&
                currentPairId.isNotEmpty &&
                (aUid == currentPairId || bUid == currentPairId));
        if (mine) {
          userMatchIndex = i;
          break;
        }
      }
      if (userMatchIndex > 0) {
        final Map<String, dynamic> mine = matches.removeAt(userMatchIndex);
        matches.insert(0, mine);
      }
    }

    Map<String, String>? finalSummary() {
      String sideDisplayLabel(Map<String, dynamic> m, String side) {
        final String uidKey = side == 'A' ? 'playerAId' : 'playerBId';
        final String membersKey = side == 'A' ? 'membersA' : 'membersB';
        final String base = _slotLabel(m, side);
        if (!value.isDoubles) return base;

        final String sideId = m[uidKey]?.toString() ?? '';
        final String? pairName = value.pairNameForId(sideId);
        if (pairName != null && pairName.isNotEmpty) return pairName;

        final dynamic membersRaw = m[membersKey];
        if (membersRaw is List) {
          final List<String> memberNames = <String>[];
          for (final dynamic member in membersRaw) {
            if (member is! Map) continue;
            final String name =
                member['displayName']?.toString().trim().isNotEmpty == true
                ? member['displayName'].toString().trim()
                : (member['uid']?.toString().trim() ?? '');
            if (name.isNotEmpty) memberNames.add(name);
          }
          if (memberNames.isNotEmpty) return memberNames.join(' / ');
        }
        return base;
      }

      final bool isFinalRound = roundName.trim().toLowerCase() == 'final';
      if (!isFinalRound) return null;
      if (matches.isEmpty) return null;

      for (final m in matches) {
        final String status = m['status']?.toString().toLowerCase() ?? '';
        final bool isFinished =
            status == 'done' || status == 'walkover' || status == 'bye';
        if (!isFinished) continue;

        final String aName = sideDisplayLabel(m, 'A');
        final String bName = sideDisplayLabel(m, 'B');
        final String aUid = m['playerAId']?.toString() ?? '';
        final String bUid = m['playerBId']?.toString() ?? '';
        final String? winnerId = m['winnerId']?.toString();
        final int scoreA = (m['scoreA'] as num?)?.toInt() ?? 0;
        final int scoreB = (m['scoreB'] as num?)?.toInt() ?? 0;

        String winner = '';
        String runnerUp = '';
        if (winnerId != null && winnerId.isNotEmpty) {
          if (winnerId == aUid) {
            winner = aName;
            runnerUp = bName;
          } else if (winnerId == bUid) {
            winner = bName;
            runnerUp = aName;
          }
        }
        if (winner.isEmpty && scoreA != scoreB) {
          if (scoreA > scoreB) {
            winner = aName;
            runnerUp = bName;
          } else {
            winner = bName;
            runnerUp = aName;
          }
        }
        if (winner.isEmpty || runnerUp.isEmpty) return null;
        return <String, String>{'winner': winner, 'runnerUp': runnerUp};
      }
      return null;
    }

    final Map<String, String>? summary = finalSummary();

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: context.appColors.surface,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AppText.body(roundName, fontWeight: FontWeight.bold),
          const VerticalGap.small(),
          for (final Map<String, dynamic> match in matches)
            Builder(
              builder: (_) {
                final int roundIndex = (round['index'] as num?)?.toInt() ?? 0;
                final String? aUid = match['playerAId']?.toString();
                final String? bUid = match['playerBId']?.toString();
                final bool canEdit =
                    enableTdCornholeEdit &&
                    aUid != null &&
                    aUid.isNotEmpty &&
                    bUid != null &&
                    bUid.isNotEmpty &&
                    aUid != 'BYE' &&
                    bUid != 'BYE' &&
                    onEditCornholeMatch != null;
                return MatchCard(
                  match: _toCornholeMatch(match, roundIndex),
                  roundIndex: roundIndex,
                  onEdit: canEdit
                      ? () {
                          onEditCornholeMatch!(roundIndex, match);
                        }
                      : null,
                );
              },
            ),
          if (summary != null) ...[
            const VerticalGap.custom(12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    context.appColors.secondary.withValues(alpha: 0.16),
                    context.appColors.surfaceMuted,
                  ],
                ),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: context.appColors.secondary.withValues(alpha: 0.28),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.emoji_events,
                        color: context.appColors.secondary,
                        size: 20,
                      ),
                      const HorizontalGap.small(),
                      AppText.body(
                        'Final Summary',
                        fontWeight: FontWeight.bold,
                      ),
                    ],
                  ),
                  const VerticalGap.custom(10),
                  Row(
                    children: [
                      Expanded(
                        child: Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: context.appColors.surface,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: context.appColors.secondary.withValues(
                                alpha: 0.32,
                              ),
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              AppText.label(
                                'Champion',
                                color: context.appColors.secondary,
                                fontWeight: FontWeight.bold,
                              ),
                              const VerticalGap.tiny(),
                              AppText.bodySmall(
                                summary['winner'] ?? '',
                                fontWeight: FontWeight.bold,
                              ),
                            ],
                          ),
                        ),
                      ),
                      const HorizontalGap.small(),
                      Expanded(
                        child: Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: context.appColors.surface,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: context.appColors.textMuted.withValues(
                                alpha: 0.28,
                              ),
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              AppText.label(
                                'Runner-up',
                                color: context.appColors.textMuted,
                                fontWeight: FontWeight.bold,
                              ),
                              const VerticalGap.tiny(),
                              AppText.bodySmall(
                                summary['runnerUp'] ?? '',
                                fontWeight: FontWeight.bold,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
