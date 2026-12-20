import 'package:dgputt/components/rating/player_rating_label.dart';
import 'package:dgputt/constants/constants.dart';
import 'package:dgputt/models/cornhole_models.dart';
import 'package:dgputt/models/league_models.dart';
import 'package:dgputt/models/league_event_enums.dart';
import 'package:dgputt/providers/league_event_provider.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:material_ui/material_ui.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/horizontal_gap.dart';
import 'package:provider/provider.dart';

class MatchCard extends StatelessWidget {
  final CornholeMatch match;
  final bool initiallyExpanded;
  final VoidCallback? onEdit;

  /// Which round this match belongs to, where the caller knows it.
  ///
  /// Only a bracket passes it, and only so the card can show seeds in the
  /// rounds where they explain the draw: round one, and round two for anyone
  /// who reached it on a bye.
  final int? roundIndex;

  const MatchCard({
    required this.match,
    super.key,
    this.initiallyExpanded = false,
    this.onEdit,
    this.roundIndex,
  });

  @override
  Widget build(BuildContext context) {
    final LeagueEventProvider eventProvider = context
        .read<LeagueEventProvider>();
    final bool isCornholeFormat =
        eventProvider.eventFormat == EventFormat.cornhole;
    // This match's round: stations can change between rounds.
    final List<int> requiredPuttsPerStation = eventProvider.inRound(
      roundIndex,
      () => eventProvider.requiredPuttsPerStation,
    );
    final List<int> roundWeights = eventProvider.inRound(
      roundIndex,
      () => eventProvider.stationWeights,
    );
    final roundCfg = eventProvider.formatConfigForRound(roundIndex);
    final String? uid = FirebaseAuth.instance.currentUser?.uid;
    // Always show player1 on the left and player2 on the right
    Map<String, dynamic> leftPlayer = match.player1;
    Map<String, dynamic> rightPlayer = match.player2;

    // Extract basic info
    String leftName = leftPlayer['displayName'] ?? '';
    String rightName = rightPlayer['displayName'] ?? '';
    String leftUid = leftPlayer['uid'] ?? '';
    String rightUid = rightPlayer['uid'] ?? '';

    final bool isWalkover = (rightUid == 'BYE');
    final String walkoverName = isWalkover ? leftName : '';

    // Identify which side is the logged-in user
    final bool leftIsMe = uid != null && leftUid == uid;
    final bool rightIsMe = uid != null && rightUid == uid;

    // Scores might come in as int or string; normalize to int
    int leftScoreVal = int.tryParse((leftPlayer['score'] ?? 0).toString()) ?? 0;
    int rightScoreVal =
        int.tryParse((rightPlayer['score'] ?? 0).toString()) ?? 0;

    // Match rules (target score, HORSE, Survival, Time) show each side's
    // own result; the score underneath only decides the winner.
    final int labelRound = roundIndex ?? 0;
    String leftScore =
        eventProvider.bracketSideLabel(leftPlayer, labelRound) ??
        leftScoreVal.toString();
    String rightScore =
        eventProvider.bracketSideLabel(rightPlayer, labelRound) ??
        rightScoreVal.toString();

    bool finished = match.finished ?? false;
    bool started = match.started ?? false;
    final String shortId = match.shortId?.trim() ?? '';
    final int? matchNumber = match.number;
    final String? matchLabel = shortId.isNotEmpty
        ? 'Match $shortId'
        : (matchNumber != null ? 'Match $matchNumber' : null);

    List<Map<String, dynamic>> membersFor(Map<String, dynamic> player) {
      final raw = player['members'];
      if (raw is! List) return const [];
      return raw
          .whereType<Map>()
          .map((m) => Map<String, dynamic>.from(m))
          .toList();
    }

    final List<Map<String, dynamic>> leftMembers = membersFor(leftPlayer);
    final List<Map<String, dynamic>> rightMembers = membersFor(rightPlayer);

    /// One entry per line of the side's name.
    ///
    /// A floating team has no name, so it shows its players one per line
    /// rather than squeezing "Erlend & Jonathan" into half a card.
    List<String> nameLinesFor(
      Map<String, dynamic> player,
      List<Map<String, dynamic>> members,
      String fallback,
    ) {
      if (!eventProvider.isDoubles) return <String>[fallback];
      final String uid = player['uid']?.toString() ?? '';
      if (uid.isEmpty || uid == 'BYE') return <String>[fallback];
      // A team given a name keeps it on one line.
      if (!eventProvider.isFloatingTeams &&
          (eventProvider.pairNameForId(uid) != null ||
              eventProvider.pairNameForId(eventProvider.pairIdForUid(uid)) !=
                  null)) {
        return <String>[fallback];
      }
      final List<String> names = <String>[
        for (final Map<String, dynamic> member in members)
          (member['displayName']?.toString() ?? '').trim(),
      ].where((String name) => name.isNotEmpty).toList();
      return names.isEmpty ? <String>[fallback] : names;
    }

    String resolveTeamName(
      Map<String, dynamic> player,
      List<Map<String, dynamic>> members,
    ) {
      final String uid = player['uid']?.toString() ?? '';
      final String displayName = player['displayName']?.toString() ?? '';
      if (!eventProvider.isDoubles) {
        return displayName;
      }
      if (uid.isEmpty || uid == 'BYE') {
        return displayName;
      }
      // Floating teams are never named, so nothing to look up: the members
      // are the name.
      if (eventProvider.isFloatingTeams) {
        if (displayName.isNotEmpty) return displayName;
        final List<String> names = <String>[
          for (final Map<String, dynamic> member in members)
            (member['displayName']?.toString() ?? '').trim(),
        ].where((String name) => name.isNotEmpty).toList();
        return names.isEmpty ? displayName : names.join(' & ');
      }
      final String? direct = eventProvider.pairNameForId(uid);
      if (direct != null && direct.isNotEmpty) {
        return direct;
      }
      final String? pairId = eventProvider.pairIdForUid(uid);
      if (pairId != null) {
        final String? named = eventProvider.pairNameForId(pairId);
        if (named != null && named.isNotEmpty) {
          return named;
        }
      }
      if (displayName.isNotEmpty) return displayName;
      if (members.isNotEmpty) {
        final names = members
            .map((member) => member['displayName']?.toString() ?? '')
            .where((name) => name.isNotEmpty)
            .toList();
        if (names.isNotEmpty) {
          return names.take(2).join(' / ');
        }
      }
      return displayName;
    }

    leftName = resolveTeamName(leftPlayer, leftMembers);
    rightName = resolveTeamName(rightPlayer, rightMembers);
    final List<String> leftNameLines = nameLinesFor(
      leftPlayer,
      leftMembers,
      leftName,
    );
    final List<String> rightNameLines = nameLinesFor(
      rightPlayer,
      rightMembers,
      rightName,
    );

    // Seeds explain how the draw came out, so they are worth showing while
    // that is still the question: the first round, and the second for anyone
    // who got there on a bye. After that the bracket speaks for itself.
    // A random draw leaves no seeds behind, so the seeds themselves say
    // whether there is anything to show.
    final bool showSeeds =
        eventProvider.eventType == EventType.bracket &&
        roundIndex != null &&
        roundIndex! <= 1;

    /// The uids a side is made of: its members, or the side itself in singles.
    List<String> sideUids(Map<String, dynamic> side) {
      final List<String> members = <String>[
        for (final Object? m in (side['members'] as List?) ?? const <Object?>[])
          if (m is Map && m['uid'] != null) m['uid'].toString(),
      ];
      if (members.isNotEmpty) return members;
      final String uid = side['uid']?.toString() ?? '';
      return uid.isEmpty ? const <String>[] : <String>[uid];
    }

    LeaguePlayer? rosterPlayer(String uid) {
      for (final LeaguePlayer p in eventProvider.players) {
        if (p.uid == uid) return p;
      }
      return null;
    }

    _SideSeed? seedFor(Map<String, dynamic> side) {
      if (!showSeeds) return null;
      if (side['uid']?.toString() == 'BYE') return null;
      int? seed;
      final List<int> ratings = <int>[];
      for (final String uid in sideUids(side)) {
        final LeaguePlayer? p = rosterPlayer(uid);
        if (p == null) continue;
        // A team's seed is its own, so either member answers for it.
        if (seed == null && (p.bracketSeed ?? 0) > 0) seed = p.bracketSeed;
        final int? rating = p.bracketSeedRating;
        if (rating != null && rating > 0) ratings.add(rating);
      }
      if (seed == null) return null;
      return _SideSeed(seed: seed, ratings: ratings);
    }

    final _SideSeed? seedLeft = seedFor(leftPlayer);
    final _SideSeed? seedRight = seedFor(rightPlayer);

    // Determine winner: prefer explicit winner flag; fall back to score or BYE
    bool leftWinner = false;
    bool rightWinner = false;
    String winnerName = '';
    final bool isDraw = match.isDraw;
    if (finished && !isDraw) {
      if (leftPlayer['winner'] == true) {
        leftWinner = true;
        winnerName = leftName;
      } else if (rightPlayer['winner'] == true) {
        rightWinner = true;
        winnerName = rightName;
      } else if (rightUid == 'BYE') {
        leftWinner = true;
        winnerName = leftName;
      } else if (leftScoreVal > rightScoreVal) {
        leftWinner = true;
        winnerName = leftName;
      } else if (rightScoreVal > leftScoreVal) {
        rightWinner = true;
        winnerName = rightName;
      }
    }

    List<dynamic> leftSequences = leftPlayer['sequences'] ?? [];
    List<dynamic> rightSequences = rightPlayer['sequences'] ?? [];
    List<dynamic> leftPutts = leftPlayer['puttsPerSequence'] ?? [];
    List<dynamic> rightPutts = rightPlayer['puttsPerSequence'] ?? [];
    List<dynamic> leftTieBreakSequences = leftPlayer['tieBreakSequences'] ?? [];
    List<dynamic> rightTieBreakSequences =
        rightPlayer['tieBreakSequences'] ?? [];
    List<dynamic> leftTieBreakPutts =
        leftPlayer['tieBreakPuttsPerSequence'] ?? [];
    List<dynamic> rightTieBreakPutts =
        rightPlayer['tieBreakPuttsPerSequence'] ?? [];

    int sequenceCount = leftSequences.length > rightSequences.length
        ? leftSequences.length
        : rightSequences.length;
    int tieBreakSequenceCount =
        leftTieBreakSequences.length > rightTieBreakSequences.length
        ? leftTieBreakSequences.length
        : rightTieBreakSequences.length;

    int sumHits(List<dynamic> sequences) {
      int total = 0;
      for (final dynamic value in sequences) {
        total += int.tryParse(value.toString()) ?? 0;
      }
      return total;
    }

    final int leftTotalHits = sumHits(leftSequences);
    final int rightTotalHits = sumHits(rightSequences);

    double? calculateHitPercentage(int totalHits, int attempts) {
      if (attempts <= 0) {
        return null;
      }
      return (totalHits / attempts) * 100;
    }

    int attemptsForSequenceCount(int count) {
      if (count <= 0) return 0;
      if (isCornholeFormat) return count * 2;
      int total = 0;
      for (int i = 0; i < count; i++) {
        total += (i >= 0 && i < requiredPuttsPerStation.length)
            ? requiredPuttsPerStation[i]
            : 0;
      }
      return total;
    }

    int attemptsFromPutts(List<dynamic> putts) {
      int total = 0;
      for (final dynamic value in putts) {
        total += int.tryParse('$value') ?? 0;
      }
      return total;
    }

    (int hits, int attempts) totalsFromMembers(
      List<Map<String, dynamic>> members,
    ) {
      int hits = 0;
      int attempts = 0;
      for (final member in members) {
        final List<dynamic> mSeq = (member['sequences'] as List?) ?? const [];
        final List<dynamic> mPutts =
            (member['puttsPerSequence'] as List?) ?? const [];
        hits += sumHits(mSeq);
        attempts += mPutts.isNotEmpty
            ? attemptsFromPutts(mPutts)
            : attemptsForSequenceCount(mSeq.length);
      }
      return (hits, attempts);
    }

    int leftHitsForPct = leftTotalHits;
    int rightHitsForPct = rightTotalHits;
    int leftAttempts = leftPutts.isNotEmpty
        ? attemptsFromPutts(leftPutts)
        : attemptsForSequenceCount(leftSequences.length);
    int rightAttempts = rightPutts.isNotEmpty
        ? attemptsFromPutts(rightPutts)
        : attemptsForSequenceCount(rightSequences.length);
    if (!isCornholeFormat && eventProvider.isDoubles) {
      final (int lh, int la) = totalsFromMembers(leftMembers);
      final (int rh, int ra) = totalsFromMembers(rightMembers);
      if (la > 0) {
        leftHitsForPct = lh;
        leftAttempts = la;
      }
      if (ra > 0) {
        rightHitsForPct = rh;
        rightAttempts = ra;
      }
    }

    final double? leftHitPercentage = calculateHitPercentage(
      leftHitsForPct,
      leftAttempts,
    );
    final double? rightHitPercentage = calculateHitPercentage(
      rightHitsForPct,
      rightAttempts,
    );

    // Other Cornhole events show ratings in their standings. A bracket has
    // none, so the match says what it did to each player's rating.
    final bool showRatings =
        finished && eventProvider.eventType == EventType.bracket;
    final CornholeMatchRatingChange? leftRating = showRatings
        ? match.ratingChangeFor(leftUid)
        : null;
    final CornholeMatchRatingChange? rightRating = showRatings
        ? match.ratingChangeFor(rightUid)
        : null;

    // Center the card and constrain its max width so it doesn't sprawl
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560),
        child: Card(
          margin: const EdgeInsets.symmetric(vertical: 6, horizontal: 8),
          elevation: 1,
          color: context.appColors.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          child: ExpansionTile(
            initiallyExpanded: initiallyExpanded,
            collapsedBackgroundColor: context.appColors.surface,
            backgroundColor: context.appColors.surface,
            tilePadding: const EdgeInsets.symmetric(horizontal: 12),
            childrenPadding: const EdgeInsets.symmetric(
              horizontal: 12,
              vertical: 8,
            ),
            collapsedShape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
            controlAffinity: ListTileControlAffinity.leading,
            leading: Container(
              margin: const EdgeInsets.only(left: 4),
              width: 12,
              height: 12,
              decoration: BoxDecoration(
                color: finished
                    ? context.appColors.successMutedStrong
                    : started
                    ? context.appColors.primary.withValues(alpha: 0.8)
                    : context.appColors.errorMuted,
                borderRadius: BorderRadius.circular(50),
              ),
            ),
            title: Column(
              mainAxisAlignment: MainAxisAlignment.start,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (matchLabel != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Text(
                      matchLabel,
                      style: context.appText.bodySmall
                          .copyWith(fontWeight: FontWeight.bold)
                          .copyWith(
                            color: context.appColors.textPrimary.withValues(
                              alpha: 0.6,
                            ),
                          ),
                    ),
                  ),
                isWalkover
                    ? _WalkoverHeader(name: walkoverName)
                    : _HeaderRow(
                        leftNameLines: leftNameLines,
                        rightNameLines: rightNameLines,
                        leftScore: leftScore,
                        rightScore: rightScore,
                        leftHitPercentage: leftHitPercentage,
                        rightHitPercentage: rightHitPercentage,
                        leftWinner: leftWinner,
                        rightWinner: rightWinner,
                        finished: finished,
                        leftHighlight: leftIsMe,
                        rightHighlight: rightIsMe,
                        leftRating: leftRating,
                        rightRating: rightRating,
                      ),
                if (onEdit != null)
                  Align(
                    alignment: Alignment.center,
                    child: Wrap(
                      spacing: 12,
                      alignment: WrapAlignment.center,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        TextButton.icon(
                          style: TextButton.styleFrom(
                            foregroundColor: context.appColors.secondary,
                          ),
                          onPressed: onEdit,
                          icon: const Icon(Icons.edit),
                          label: Text(
                            'Edit Scores',
                            style: context.appText.bodySmall
                                .copyWith(fontWeight: FontWeight.bold)
                                .copyWith(color: context.appColors.secondary),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
            children: [
              if (seedLeft != null || seedRight != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: _SeedRow(left: seedLeft, right: seedRight),
                ),
              if (finished && winnerName.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: _WinnerBanner(
                    winnerName: winnerName,
                    isWalkover: isWalkover,
                  ),
                ),
              if (isDraw)
                const Padding(
                  padding: EdgeInsets.only(bottom: 4),
                  child: _DrawBanner(),
                ),
              if (eventProvider.isDoubles &&
                  (leftMembers.isNotEmpty || rightMembers.isNotEmpty))
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: _MemberHitList(
                          title: eventProvider.isFloatingTeams
                              ? null
                              : leftName,
                          members: leftMembers,
                          isCornholeFormat: isCornholeFormat,
                          requiredPuttsPerStation: requiredPuttsPerStation,
                        ),
                      ),
                      const HorizontalGap.medium(),
                      Expanded(
                        child: _MemberHitList(
                          title: eventProvider.isFloatingTeams
                              ? null
                              : rightName,
                          members: rightMembers,
                          isCornholeFormat: isCornholeFormat,
                          requiredPuttsPerStation: requiredPuttsPerStation,
                        ),
                      ),
                    ],
                  ),
                ),
              if (!isWalkover)
                SizedBox(
                  height: MediaQuery.of(context).size.height * 0.2,
                  child: ListView.separated(
                    padding: EdgeInsets.zero,
                    itemCount:
                        sequenceCount +
                        (tieBreakSequenceCount > 0
                            ? tieBreakSequenceCount + 1
                            : 0),
                    separatorBuilder: (_, _) => Divider(
                      height: 10,
                      thickness: 0.5,
                      color: context.appColors.textPrimary.withValues(
                        alpha: 0.18,
                      ),
                    ),
                    itemBuilder: (context, i) {
                      if (tieBreakSequenceCount > 0 && i == sequenceCount) {
                        return Padding(
                          padding: const EdgeInsets.symmetric(vertical: 6),
                          child: Center(
                            child: AppText.bodySmall(
                              'Tie-break',
                              fontWeight: FontWeight.bold,
                              color: context.appColors.textMuted,
                            ),
                          ),
                        );
                      }

                      final bool isTieBreakRow =
                          tieBreakSequenceCount > 0 && i > sequenceCount;
                      final int displayIndex = isTieBreakRow
                          ? tieBreakSequenceCount - 1 - (i - sequenceCount - 1)
                          : sequenceCount - 1 - i;

                      int? parseHits(List<dynamic> sequences, int index) {
                        if (sequences.length <= index) return null;
                        final dynamic value = sequences[index];
                        if (value == null) return null;
                        return int.tryParse(value.toString());
                      }

                      final int? leftHits = parseHits(
                        isTieBreakRow ? leftTieBreakSequences : leftSequences,
                        displayIndex,
                      );
                      final int? rightHits = parseHits(
                        isTieBreakRow ? rightTieBreakSequences : rightSequences,
                        displayIndex,
                      );
                      int? parsePutts(List<dynamic> sequences, int index) {
                        if (sequences.length <= index) return null;
                        final dynamic value = sequences[index];
                        if (value == null) return null;
                        return int.tryParse(value.toString());
                      }

                      final int? leftPuttsAtSet = parsePutts(
                        isTieBreakRow ? leftTieBreakPutts : leftPutts,
                        displayIndex,
                      );
                      final int? rightPuttsAtSet = parsePutts(
                        isTieBreakRow ? rightTieBreakPutts : rightPutts,
                        displayIndex,
                      );

                      int requiredPuttsAt(int index) {
                        if (isCornholeFormat) return 2;
                        if (requiredPuttsPerStation.isEmpty) return 0;
                        if (isTieBreakRow) return requiredPuttsPerStation.last;
                        return (displayIndex >= 0 &&
                                displayIndex < requiredPuttsPerStation.length)
                            ? requiredPuttsPerStation[displayIndex]
                            : requiredPuttsPerStation.last;
                      }

                      int stationWeightAt(int index) {
                        if (isCornholeFormat) return 1;
                        if (isTieBreakRow) {
                          final List<int> weights = roundWeights;
                          if (weights.isEmpty) return 1;
                          return weights.last <= 0 ? 1 : weights.last;
                        }
                        final cfg = roundCfg;
                        if (cfg != null &&
                            index >= 0 &&
                            index < cfg.stations.length) {
                          return cfg.stations[index].weight;
                        }
                        return 1;
                      }

                      final int requiredPutts = requiredPuttsAt(displayIndex);
                      final int stationWeight = stationWeightAt(displayIndex);

                      // Station points under the format's points rules.
                      // Doubles add each member's own points, since
                      // escalating and made-putt bonuses are per player.
                      int stationPointsFor(
                        Map<String, dynamic> side,
                        int hits,
                      ) {
                        final cfg = roundCfg;
                        if (isTieBreakRow ||
                            cfg == null ||
                            displayIndex < 0 ||
                            displayIndex >= cfg.stations.length ||
                            cfg.stations[displayIndex].points.isPlain) {
                          return hits * stationWeight;
                        }
                        int? at(dynamic list) {
                          if (list is! List || displayIndex >= list.length) {
                            return null;
                          }
                          return int.tryParse('${list[displayIndex]}');
                        }

                        final List<Map> members =
                            ((side['members'] as List?) ?? const [])
                                .whereType<Map>()
                                .toList();
                        if (members.length > 1) {
                          int total = 0;
                          for (final Map m in members) {
                            total += cfg.stationPointsAt(
                              displayIndex,
                              at(m['sequences']) ?? 0,
                              madeMask: at(m['madePerSequence']),
                            );
                          }
                          return total;
                        }
                        return cfg.stationPointsAt(
                          displayIndex,
                          hits,
                          madeMask: at(side['madePerSequence']),
                        );
                      }

                      final int? leftPts = leftHits == null
                          ? null
                          : (isCornholeFormat
                                ? _getPoints(leftHits)
                                : stationPointsFor(leftPlayer, leftHits));
                      final int? rightPts = rightHits == null
                          ? null
                          : (isCornholeFormat
                                ? _getPoints(rightHits)
                                : stationPointsFor(rightPlayer, rightHits));

                      final bool leftHighest =
                          leftPts != null &&
                          rightPts != null &&
                          leftPts > rightPts;
                      final bool rightHighest =
                          rightPts != null &&
                          leftPts != null &&
                          rightPts > leftPts;
                      final bool tie =
                          leftPts != null &&
                          rightPts != null &&
                          leftPts == rightPts;

                      Color pointsColor(int? points, bool highlight) {
                        if (points == null) {
                          return context.appColors.textPrimary.withValues(
                            alpha: 0.35,
                          );
                        }
                        if (highlight) return context.appColors.success;
                        return context.appColors.textPrimary;
                      }

                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        child: Row(
                          children: [
                            // LEFT SIDE (align right)
                            Expanded(
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.end,
                                children: [
                                  if (isCornholeFormat) ...[
                                    _HitDots(
                                      hits: leftHits,
                                      activeColor:
                                          context.appColors.textPrimary,
                                    ),
                                    const HorizontalGap.small(),
                                  ],
                                  Text(
                                    leftPts == null
                                        ? '-'
                                        : isCornholeFormat
                                        ? '${leftPts}p'
                                        : '$leftHits/${leftPuttsAtSet ?? requiredPutts}',
                                    style: context.appText.heading2.copyWith(
                                      color: pointsColor(
                                        leftPts,
                                        leftHighest && !tie,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            // CENTER: Set number
                            SizedBox(
                              width: 64,
                              child: Center(
                                child: AppText.bodySmall(
                                  isCornholeFormat
                                      ? 'Set ${displayIndex + 1}'
                                      : isTieBreakRow
                                      ? 'TB ${displayIndex + 1}'
                                      : 'S${displayIndex + 1}',
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                            // RIGHT SIDE (align left)
                            Expanded(
                              child: Row(
                                children: [
                                  Text(
                                    rightPts == null
                                        ? '-'
                                        : isCornholeFormat
                                        ? '${rightPts}p'
                                        : '$rightHits/${rightPuttsAtSet ?? requiredPutts}',
                                    style: context.appText.heading2.copyWith(
                                      color: pointsColor(
                                        rightPts,
                                        rightHighest && !tie,
                                      ),
                                    ),
                                  ),
                                  if (isCornholeFormat) ...[
                                    const HorizontalGap.small(),
                                    _HitDots(
                                      hits: rightHits,
                                      activeColor:
                                          context.appColors.textPrimary,
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _HeaderRow extends StatelessWidget {
  /// A side's name, one entry per line: one for a player or a named team, one
  /// per player for a floating team, which has no name of its own.
  final List<String> leftNameLines;
  final List<String> rightNameLines;
  final String leftScore;
  final String rightScore;
  final double? leftHitPercentage;
  final double? rightHitPercentage;
  final bool leftWinner;
  final bool rightWinner;
  final bool finished;
  final bool leftHighlight;
  final bool rightHighlight;
  final CornholeMatchRatingChange? leftRating;
  final CornholeMatchRatingChange? rightRating;
  const _HeaderRow({
    required this.leftNameLines,
    required this.rightNameLines,
    required this.leftScore,
    required this.rightScore,
    required this.leftHitPercentage,
    required this.rightHitPercentage,
    required this.leftWinner,
    required this.rightWinner,
    required this.finished,
    this.leftHighlight = false,
    this.rightHighlight = false,
    this.leftRating,
    this.rightRating,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: _HeaderPlayerBox(
            nameLines: leftNameLines,
            score: leftScore,
            hitPercentage: leftHitPercentage,
            isWinner: leftWinner,
            finished: finished,
            alignRight: true,
            highlight: leftHighlight,
            rating: leftRating,
          ),
        ),
        const HorizontalGap.medium(),
        SizedBox(
          width: 36,
          child: Center(
            child: AppText.bodySmall('vs', fontWeight: FontWeight.bold),
          ),
        ),
        const HorizontalGap.medium(),
        Expanded(
          child: _HeaderPlayerBox(
            nameLines: rightNameLines,
            score: rightScore,
            hitPercentage: rightHitPercentage,
            isWinner: rightWinner,
            finished: finished,
            alignRight: false,
            highlight: rightHighlight,
            rating: rightRating,
          ),
        ),
      ],
    );
  }
}

class _HeaderPlayerBox extends StatelessWidget {
  final List<String> nameLines;
  final String score;
  final double? hitPercentage;
  final bool isWinner;
  final bool finished;
  final bool alignRight;
  final bool highlight;
  final CornholeMatchRatingChange? rating;

  const _HeaderPlayerBox({
    required this.nameLines,
    required this.score,
    required this.hitPercentage,
    required this.isWinner,
    required this.finished,
    required this.alignRight,
    this.highlight = false,
    this.rating,
  });

  @override
  Widget build(BuildContext context) {
    final TextAlign textAlign = alignRight ? TextAlign.right : TextAlign.left;
    final CrossAxisAlignment crossAxis = alignRight
        ? CrossAxisAlignment.end
        : CrossAxisAlignment.start;
    final Alignment textAlignment = alignRight
        ? Alignment.centerRight
        : Alignment.centerLeft;

    String formatHitPercentage(double? value) {
      if (value == null) {
        return 'Hits: -';
      }
      return 'Hits: ${value.round()}%';
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: kCornhole2C.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
        border: highlight
            ? Border.all(color: context.appColors.primary, width: 2)
            : null,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: crossAxis,
        children: [
          for (final String line in nameLines)
            Text(
              line,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: textAlign,
              style: isWinner && finished
                  ? context.appText.bodySmall.copyWith(
                      fontWeight: FontWeight.bold,
                    )
                  : context.appText.bodySmall,
            ),
          Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: alignRight
                ? MainAxisAlignment.end
                : MainAxisAlignment.start,
            children: [
              if (hitPercentage == 100.0 && alignRight) ...[
                Icon(Icons.star, color: context.appColors.primary, size: 20),
              ],
              if (finished && isWinner && alignRight) ...[
                Icon(
                  Icons.emoji_events,
                  color: context.appColors.secondary,
                  size: 16,
                ),
                const HorizontalGap.tiny(),
              ],
              // Match-rule labels ('1:05.4 · TB 3') can be wider than a
              // number; scale them down rather than overflow.
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: AppText.heading2(score),
                ),
              ),
              if (finished && isWinner && !alignRight) ...[
                const HorizontalGap.tiny(),
                Icon(
                  Icons.emoji_events,
                  color: context.appColors.secondary,
                  size: 16,
                ),
              ],
              if (hitPercentage == 100.0 && !alignRight) ...[
                Icon(Icons.star, color: context.appColors.primary, size: 20),
              ],
            ],
          ),
          Align(
            alignment: textAlignment,
            child: Text(
              formatHitPercentage(hitPercentage),
              textAlign: textAlign,
              style: context.appText.bodySmall.copyWith(
                color: context.appColors.textPrimary.withValues(alpha: 0.6),
              ),
            ),
          ),
          if (rating != null)
            Align(
              alignment: textAlignment,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: PlayerRatingLabel(
                  uid: null,
                  rating: rating!.newRating,
                  delta: rating!.delta,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// The two sides' seeds, laid out like the header above them.
/// What one side of a match was seeded as, and on what.
class _SideSeed {
  const _SideSeed({required this.seed, required this.ratings});

  final int seed;

  /// The players' own ratings as the draw read them, empty where the draw did
  /// not go by rating.
  final List<int> ratings;

  String get seedLabel => 'Seed $seed';

  /// "Rating 1490", or null where rating did not decide the seed. A doubles
  /// side shows both players', since the seed is the pair's.
  String? get ratingLabel =>
      ratings.isEmpty ? null : 'Rating ${ratings.join(' / ')}';
}

class _SeedRow extends StatelessWidget {
  const _SeedRow({required this.left, required this.right});

  final _SideSeed? left;
  final _SideSeed? right;

  @override
  Widget build(BuildContext context) {
    final TextStyle style = context.appText.bodySmall.copyWith(
      color: context.appColors.textPrimary.withValues(alpha: 0.7),
      fontWeight: FontWeight.bold,
    );
    // Two lines rather than one: the rating and the seed together are wider
    // than half a card, so on one line the pair of them ran off the end.
    Widget side(_SideSeed? seed, {required bool alignRight}) {
      if (seed == null) return const SizedBox.shrink();
      final TextAlign align = alignRight ? TextAlign.right : TextAlign.left;
      return Column(
        crossAxisAlignment: alignRight
            ? CrossAxisAlignment.end
            : CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            seed.seedLabel,
            textAlign: align,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: style,
          ),
          if (seed.ratingLabel != null)
            Text(
              seed.ratingLabel!,
              textAlign: align,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: style.copyWith(fontWeight: FontWeight.normal),
            ),
        ],
      );
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: side(left, alignRight: true)),
        const HorizontalGap.medium(),
        const SizedBox(width: 36),
        const HorizontalGap.medium(),
        Expanded(child: side(right, alignRight: false)),
      ],
    );
  }
}

class _WalkoverHeader extends StatelessWidget {
  final String name;
  const _WalkoverHeader({required this.name});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Align(
            alignment: Alignment.centerLeft,
            child: AppText.bodySmall(name, overflow: TextOverflow.ellipsis),
          ),
        ),
        SizedBox(
          width: 80,
          child: Center(child: AppText.bodySmall('walkover')),
        ),
        const Expanded(child: SizedBox()),
      ],
    );
  }
}

class _WinnerBanner extends StatelessWidget {
  final String winnerName;
  final bool isWalkover;
  const _WinnerBanner({required this.winnerName, this.isWalkover = false});
  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: context.appColors.successMuted,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.emoji_events, color: context.appColors.success, size: 18),
          const HorizontalGap.small(),
          Text(
            isWalkover
                ? '$winnerName won on walkover'
                : '$winnerName won the match',
            style: context.appText.bodySmall
                .copyWith(fontWeight: FontWeight.bold)
                .copyWith(color: context.appColors.success),
          ),
        ],
      ),
    );
  }
}

class _DrawBanner extends StatelessWidget {
  const _DrawBanner();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: context.appColors.surfaceMuted,
        borderRadius: BorderRadius.circular(context.appDimensions.radiusCard),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.handshake, color: context.appColors.textPrimary, size: 18),
          const HorizontalGap.small(),
          AppText.bodySmall(
            'The match ended in a draw',
            fontWeight: FontWeight.bold,
          ),
        ],
      ),
    );
  }
}

class _MemberHitList extends StatelessWidget {
  /// The team's name, or null where it has none: a floating team is only ever
  /// its players, and they are already the rows below.
  final String? title;
  final List<Map<String, dynamic>> members;
  final bool isCornholeFormat;
  final List<int> requiredPuttsPerStation;

  const _MemberHitList({
    this.title,
    required this.members,
    required this.isCornholeFormat,
    required this.requiredPuttsPerStation,
  });

  String _memberName(Map<String, dynamic> member) {
    final String name = member['displayName']?.toString() ?? '';
    if (name.isNotEmpty) return name;
    return member['uid']?.toString() ?? '';
  }

  String _hitLabel(List<dynamic> sequences, List<dynamic> puttsPerSequence) {
    final int hits = sequences.fold<int>(
      0,
      (sum, value) => sum + (int.tryParse('$value') ?? 0),
    );

    int attemptsForSequenceCount(int count) {
      if (count <= 0) return 0;
      if (isCornholeFormat) return count * 2;
      int total = 0;
      for (int i = 0; i < count; i++) {
        total += (i >= 0 && i < requiredPuttsPerStation.length)
            ? requiredPuttsPerStation[i]
            : 0;
      }
      return total;
    }

    int attemptsFromPutts(List<dynamic> putts) {
      int total = 0;
      for (final dynamic value in putts) {
        total += int.tryParse('$value') ?? 0;
      }
      return total;
    }

    final int attempts = puttsPerSequence.isNotEmpty
        ? attemptsFromPutts(puttsPerSequence)
        : attemptsForSequenceCount(sequences.length);
    if (attempts <= 0) return '-';
    final int pct = ((hits / attempts) * 100).round();
    return '$pct%';
  }

  @override
  Widget build(BuildContext context) {
    if (members.isEmpty) return const SizedBox.shrink();
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: kCornhole2C.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (title != null) ...[
            Text(
              title!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: context.appText.bodySmall.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const HorizontalGap.tiny(),
          ],
          for (final member in members)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      _memberName(member),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.appText.bodySmall,
                    ),
                  ),
                  const HorizontalGap.tiny(),
                  Text(
                    _hitLabel(
                      (member['sequences'] as List?) ?? const [],
                      (member['puttsPerSequence'] as List?) ?? const [],
                    ),
                    style: context.appText.bodySmall.copyWith(
                      color: context.appColors.textPrimary.withValues(
                        alpha: 0.6,
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _HitDots extends StatelessWidget {
  final int? hits; // null => pending
  final Color activeColor;
  const _HitDots({required this.hits, required this.activeColor});

  Widget _dot(bool active, {required bool pending}) => Container(
    width: 10,
    height: 10,
    decoration: BoxDecoration(
      color: pending
          ? activeColor.withValues(alpha: 0.15)
          : active
          ? activeColor
          : activeColor.withValues(alpha: 0.25),
      shape: BoxShape.circle,
    ),
  );

  @override
  Widget build(BuildContext context) {
    final bool pending = hits == null;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _dot(hits != null && hits! >= 1, pending: pending),
        const HorizontalGap.small(),
        _dot(hits != null && hits! >= 2, pending: pending),
      ],
    );
  }
}

int _getPoints(int hits) {
  switch (hits) {
    case 0:
      return 0;
    case 1:
      return 1;
    case 2:
      return 3;
    default:
      return 0;
  }
}
