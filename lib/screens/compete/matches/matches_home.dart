import 'package:dgputt/providers/profile_provider.dart';
import 'package:dgputt/screens/compete/matches/about_matches.dart';
import 'package:dgputt/services/compete/rating/player_rating_config.dart';
import 'package:dgputt/design_system/app_button.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/horizontal_gap.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/models/entitlement.dart';
import 'package:dgputt/models/environment.dart';
import 'package:dgputt/providers/environment_provider.dart';
import 'package:dgputt/providers/revenuecat_provider.dart';
import 'package:dgputt/providers/setting_provider.dart';
import 'package:dgputt/screens/compete/matches/match_format_registry.dart';
import 'package:dgputt/screens/compete/matches/new_match_screen.dart';
import 'package:dgputt/screens/compete/widgets/compete_upgrade_sheet.dart';
import 'package:dgputt/services/compete/compete_match_service.dart';
import 'package:dgputt/services/compete/match_challenge_service.dart';
import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

class MatchesHome extends StatefulWidget {
  const MatchesHome({super.key});

  @override
  State<MatchesHome> createState() => _MatchesHomeState();
}

class _MatchesHomeState extends State<MatchesHome> {
  final DatabaseReference _db = FirebaseDatabase.instance.ref();
  static const int _matchFeedWindow = 80;
  final Set<String> _autoOpenedOutgoingMatchIds = <String>{};
  bool _isAutoOpeningOutgoingMatch = false;
  final Map<String, bool> _matchHandicapCache = {};

  int _rating = PlayerRatingConfig.initialRating;
  StreamSubscription<DatabaseEvent>? _ratingSubscription;

  @override
  void initState() {
    super.initState();
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid != null) {
      _ratingSubscription = _db
          .child('_competeMatches/ratings/$uid')
          .onValue
          .listen((event) {
            if (!mounted) return;
            int rating = PlayerRatingConfig.initialRating;
            if (event.snapshot.value is Map) {
              final map = Map<dynamic, dynamic>.from(
                event.snapshot.value as Map<dynamic, dynamic>,
              );
              rating =
                  (map['rating'] as num?)?.toInt() ??
                  PlayerRatingConfig.initialRating;
            }
            setState(() => _rating = rating);
          });
    }
  }

  @override
  void dispose() {
    _ratingSubscription?.cancel();
    super.dispose();
  }

  Future<void> _loadMatchHandicaps(List<_ChallengeCardData> matches) async {
    final List<String> missing = matches
        .where((m) => !_matchHandicapCache.containsKey(m.matchId))
        .map((m) => m.matchId)
        .toList();
    if (missing.isEmpty) return;

    final List<DataSnapshot> snapshots = await Future.wait(
      missing.map((id) => CompeteMatchService.matchRef(_db, id).get()),
    );
    if (!mounted) return;

    final Map<String, bool> updates = {};
    for (int i = 0; i < missing.length; i++) {
      updates[missing[i]] = _matchSnapshotIsHandicap(snapshots[i]);
    }
    setState(() => _matchHandicapCache.addAll(updates));
  }

  bool _matchSnapshotIsHandicap(DataSnapshot snapshot) {
    if (snapshot.value is! Map) return false;
    final Map<dynamic, dynamic> raw = Map<dynamic, dynamic>.from(
      snapshot.value as Map<dynamic, dynamic>,
    );
    if (raw['handicap'] == true) return true;

    final int? player1DistanceIndex = (raw['player1DistanceIndex'] as num?)
        ?.toInt();
    final int? player2DistanceIndex = (raw['player2DistanceIndex'] as num?)
        ?.toInt();
    return player1DistanceIndex != null &&
        player2DistanceIndex != null &&
        player1DistanceIndex != player2DistanceIndex;
  }

  void _openNewMatch({required bool hasAccess}) {
    if (!hasAccess) {
      showCompeteUpgradeSheet(context, modeLabel: 'matches');
      return;
    }
    Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => const NewMatchScreen()));
  }

  @override
  Widget build(BuildContext context) {
    final padding = context.appDimensions.paddingPage;
    final EdgeInsets sectionPadding = EdgeInsets.symmetric(
      horizontal: padding.left,
    );
    final settings = context.watch<SettingsProvider>();
    final List<String> cornholeDistances = settings.dst;
    final displayName = context.watch<ProfileProvider>().displayName;
    final String? uid = FirebaseAuth.instance.currentUser?.uid;
    final entitlement = context.watch<RevenueCatProvider>().entitlement;
    final Environment env = context.watch<EnvironmentProvider>().currentEnv;
    final bool hasAccess =
        entitlement == Entitlement.fullAccess || env == Environment.dev;

    return Scaffold(
      backgroundColor: context.appColors.background,
      // The feed drives both the challenges card and the New match action, so
      // it is read once here and handed to both.
      body: StreamBuilder<DatabaseEvent>(
        stream: uid == null
            ? null
            : CompeteMatchService.userByUserRef(
                _db,
                uid,
              ).orderByChild('updatedAt').limitToLast(_matchFeedWindow).onValue,
        builder: (context, snapshot) {
          final _MatchFeed feed = _parseFeed(snapshot);
          if (feed.lastFiveMatches.isNotEmpty) {
            Future.microtask(() => _loadMatchHandicaps(feed.lastFiveMatches));
          }
          _maybeAutoOpenOutgoingChallenge(feed.outgoing);
          final bool canStartMatch =
              uid != null &&
              !feed.hasOpenOutgoingChallenge &&
              !feed.hasOngoingMatch;

          return Column(
            children: [
              Expanded(
                child: CustomScrollView(
                  slivers: [
                    SliverAppBar(
                      pinned: true,
                      expandedHeight: 0,
                      floating: false,
                      snap: false,
                      automaticallyImplyLeading: false,
                      backgroundColor: context.appColors.background,
                      title: _buildTitle(context, displayName),
                      actions: const [AboutMatches()],
                    ),
                    SliverPadding(
                      padding: padding.copyWith(top: 0),
                      sliver: SliverToBoxAdapter(
                        child: uid == null
                            ? const SizedBox.shrink()
                            : _challengesSection(feed, cornholeDistances),
                      ),
                    ),
                  ],
                ),
              ),
              // Kept outside the scroll view so it is always reachable.
              if (canStartMatch)
                Padding(
                  padding: sectionPadding.copyWith(top: 8, bottom: 8),
                  child: AppButton.outlined(
                    label: 'New match',
                    icon: Icons.add,
                    width: double.infinity,
                    onPressed: () => _openNewMatch(hasAccess: hasAccess),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }

  /// Turns the raw match feed into the lists the page renders.
  _MatchFeed _parseFeed(AsyncSnapshot<DatabaseEvent> snapshot) {
    final List<_ChallengeCardData> incoming = [];
    final List<_ChallengeCardData> outgoing = [];
    final List<_ChallengeCardData> lastFiveMatches = [];

    if (snapshot.data?.snapshot.value is Map) {
      final Map<dynamic, dynamic> values =
          snapshot.data!.snapshot.value as Map<dynamic, dynamic>;
      final List<_ChallengeCardData>
      cards = values.entries.where((entry) => entry.value is Map).map((entry) {
        final Map<dynamic, dynamic> value = Map<dynamic, dynamic>.from(
          entry.value as Map<dynamic, dynamic>,
        );
        return _ChallengeCardData(
          matchId: (value['matchId'] ?? entry.key).toString(),
          challengeId: (value['challengeId'] ?? '').toString(),
          challengerName: (value['challengerName'] ?? 'Unknown').toString(),
          opponentName: (value['opponentName'] ?? 'Unknown').toString(),
          otherPlayerName: (value['otherPlayerName'] ?? 'Unknown').toString(),
          matchType: (value['type'] ?? 'match').toString(),
          challengerUid: (value['challengerUid'] ?? '').toString(),
          opponentUid: (value['opponentUid'] ?? '').toString(),
          distanceIndex: (value['distanceIndex'] as num?)?.toInt(),
          player1DistanceIndex: (value['player1DistanceIndex'] as num?)
              ?.toInt(),
          player2DistanceIndex: (value['player2DistanceIndex'] as num?)
              ?.toInt(),
          handicap: value['handicap'] == true,
          status: (value['status'] ?? '').toString(),
          started: value['started'] == true,
          rated: value['rated'] != false,
          role: (value['role'] ?? '').toString(),
          updatedAt: (value['updatedAt'] as num?)?.toInt() ?? 0,
          player1Score: (value['player1Score'] as num?)?.toInt(),
          player2Score: (value['player2Score'] as num?)?.toInt(),
          winnerName: (value['winnerName'] ?? '').toString(),
          ratingOld: (value['ratingOld'] as num?)?.toInt(),
          ratingNew: (value['ratingNew'] as num?)?.toInt(),
          ratingDelta: (value['ratingDelta'] as num?)?.toInt(),
          opponentRatingOld: (value['opponentRatingOld'] as num?)?.toInt(),
          opponentRatingNew: (value['opponentRatingNew'] as num?)?.toInt(),
          opponentRatingDelta: (value['opponentRatingDelta'] as num?)?.toInt(),
        );
      }).toList()..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));

      for (final _ChallengeCardData card in cards) {
        if (card.status == 'pending' || card.status == 'active') {
          if (card.role == 'opponent') {
            incoming.add(card);
          } else if (card.role == 'challenger') {
            outgoing.add(card);
          }
        } else if (card.status == 'finished' && lastFiveMatches.length < 5) {
          lastFiveMatches.add(card);
        }
      }
    }

    incoming.sort(_challengeSort);
    outgoing.sort(_challengeSort);
    return _MatchFeed(
      incoming: incoming,
      outgoing: outgoing,
      lastFiveMatches: lastFiveMatches,
    );
  }

  Widget _buildTitle(BuildContext context, String displayName) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        AppText.body(
          displayName.isNotEmpty ? displayName : 'Player',
          fontWeight: FontWeight.bold,
        ),
        AppText.bodySmall(
          'Rating: $_rating',
          color: context.appColors.textMuted,
        ),
      ],
    );
  }

  Widget _challengesSection(_MatchFeed feed, List<String> cornholeDistances) {
    final List<_ChallengeCardData> incoming = feed.incoming;
    final List<_ChallengeCardData> outgoing = feed.outgoing;
    final List<_ChallengeCardData> lastFiveMatches = feed.lastFiveMatches;
    final bool hasStartedActiveMatch = feed.hasStartedActiveMatch;
    final bool hasChallenges = feed.hasChallenges;

    return Container(
      padding: context.appDimensions.paddingCard,
      decoration: BoxDecoration(
        color: context.appColors.surfaceMutedStrong,
        borderRadius: BorderRadius.circular(context.appDimensions.radiusCard),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionHeading('Challenges'),
          const VerticalGap.tiny(),
          if (hasChallenges) ...[
            for (final challenge in incoming)
              _buildChallengeEntry(
                challenge: challenge,
                cornholeDistances: cornholeDistances,
                isIncoming: true,
                hasStartedActiveMatch: hasStartedActiveMatch,
              ),
            for (final challenge in outgoing)
              _buildChallengeEntry(
                challenge: challenge,
                cornholeDistances: cornholeDistances,
                isIncoming: false,
                hasStartedActiveMatch: hasStartedActiveMatch,
              ),
          ] else
            Container(
              width: double.infinity,
              padding: context.appDimensions.paddingCard,
              decoration: BoxDecoration(
                color: context.appColors.background,
                borderRadius: BorderRadius.circular(
                  context.appDimensions.radiusCard,
                ),
              ),
              child: AppText.bodySmall('No challenges'),
            ),
          const VerticalGap.medium(),
          _sectionHeading('Recent Matches'),
          const VerticalGap.tiny(),
          if (lastFiveMatches.isNotEmpty) ...[
            for (final match in lastFiveMatches)
              _recentMatchCard(match, cornholeDistances),
          ] else
            AppText.bodySmall(
              'No matches yet',
              color: context.appColors.textMuted,
            ),
        ],
      ),
    );
  }

  Widget _challengeCard({
    required String title,
    required String subtitle,
    Widget? badge,
    required List<Widget> actions,
    Widget? actionsTrailing,
    VoidCallback? onTap,
  }) {
    final radius = context.appDimensions.radiusCard;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(radius),
      child: Container(
        padding: context.appDimensions.paddingCard,
        decoration: BoxDecoration(
          color: context.appColors.background.withValues(alpha: 0.52),
          borderRadius: BorderRadius.circular(radius),
          border: Border.all(
            color: context.appColors.textMuted.withValues(alpha: 0.08),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      AppText.bodySmall(title, fontWeight: FontWeight.bold),
                      AppText.bodySmall(
                        subtitle,
                        color: context.appColors.textMuted,
                      ),
                    ],
                  ),
                ),
                if (badge != null) ...[const HorizontalGap.small(), badge],
              ],
            ),
            if (actions.isNotEmpty) ...[
              const VerticalGap.small(),
              Row(
                children: [
                  Wrap(
                    spacing: context.appSpacing.verticalSm,
                    runSpacing: context.appSpacing.verticalSm,
                    children: actions,
                  ),
                  if (actionsTrailing != null) ...[
                    const Spacer(),
                    actionsTrailing,
                  ],
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _sectionHeading(String label) {
    return AppText.bodySmall(label, fontWeight: FontWeight.bold);
  }

  Widget _buildChallengeEntry({
    required _ChallengeCardData challenge,
    required List<String> cornholeDistances,
    required bool isIncoming,
    required bool hasStartedActiveMatch,
  }) {
    final bool isActive = challenge.status == 'active';
    final List<Widget> actions = _challengeActions(
      challenge: challenge,
      isIncoming: isIncoming,
      hasStartedActiveMatch: hasStartedActiveMatch,
    );

    final Widget child = isActive
        ? _ongoingChallengeCard(
            challenge: challenge,
            cornholeDistances: cornholeDistances,
            actions: actions,
          )
        : _challengeCard(
            title: _challengeTitle(challenge, isIncoming: isIncoming),
            subtitle: _challengeStatusSubtitle(challenge, cornholeDistances),
            actions: actions,
          );

    return Padding(
      padding: EdgeInsets.only(bottom: context.appSpacing.verticalSm),
      child: child,
    );
  }

  String _challengeTitle(
    _ChallengeCardData challenge, {
    required bool isIncoming,
  }) {
    final String otherName = isIncoming
        ? challenge.challengerName
        : challenge.opponentName;
    if (challenge.status == 'active') {
      return 'Ongoing with $otherName';
    }
    return isIncoming
        ? '$otherName challenged you'
        : 'Challenge sent to $otherName';
  }

  List<Widget> _challengeActions({
    required _ChallengeCardData challenge,
    required bool isIncoming,
    required bool hasStartedActiveMatch,
  }) {
    if (challenge.status == 'active') {
      return [
        _actionPrimaryIconButton(
          label: 'Go to game',
          onPressed: () => _openActiveMatch(challenge),
        ),
        if (_canCancelOngoingChallenge(challenge))
          _actionOutlinedButton(
            label: 'Cancel',
            onPressed: () => _setChallengeStatus(challenge, 'cancelled'),
          ),
      ];
    }

    if (isIncoming) {
      return [
        _actionPrimaryButton(
          label: hasStartedActiveMatch ? 'Wait' : 'Accept',
          onPressed: hasStartedActiveMatch
              ? null
              : () => _setChallengeStatus(challenge, 'accepted'),
        ),
        _actionOutlinedButton(
          label: 'Decline',
          onPressed: () => _setChallengeStatus(challenge, 'declined'),
        ),
      ];
    }

    return [
      _actionOutlinedButton(
        label: 'Cancel',
        onPressed: () => _setChallengeStatus(challenge, 'cancelled'),
      ),
    ];
  }

  Widget _actionPrimaryButton({
    required String label,
    required VoidCallback? onPressed,
  }) {
    return AppButton.primary(
      label: label,
      onPressed: onPressed,
      size: AppButtonSize.compact,
    );
  }

  Widget _actionPrimaryIconButton({
    required String label,
    required VoidCallback onPressed,
  }) {
    return AppButton.primary(
      label: label,
      onPressed: onPressed,
      size: AppButtonSize.compact,
    );
  }

  Widget _actionOutlinedButton({
    required String label,
    required VoidCallback onPressed,
  }) {
    return AppButton.outlined(
      label: label,
      onPressed: onPressed,
      size: AppButtonSize.compact,
    );
  }

  String _challengeSubtitle(
    _ChallengeCardData challenge,
    List<String> cornholeDistances,
  ) {
    return _recentMatchGameTitle(challenge, cornholeDistances);
  }

  String _challengeStatusSubtitle(
    _ChallengeCardData challenge,
    List<String> cornholeDistances,
  ) {
    final String distanceSummary = _challengeHandicapDistanceSummary(
      challenge,
      cornholeDistances,
    );
    if (distanceSummary.isNotEmpty) {
      return '${_challengeSubtitle(challenge, cornholeDistances)} • ${_ratedStatusLabel(challenge)}\n$distanceSummary';
    }
    final List<String> parts = <String>[
      _challengeSubtitle(challenge, cornholeDistances),
      _ratedStatusLabel(challenge),
    ];
    return parts.join(' • ');
  }

  String _challengeHandicapDistanceSummary(
    _ChallengeCardData challenge,
    List<String> distances,
  ) {
    return MatchFormatRegistry.handicapDistanceSummary(
      matchType: challenge.matchType,
      isHandicap: challenge.handicap,
      role: challenge.role,
      challengerName: challenge.challengerName,
      opponentName: challenge.opponentName,
      challengerDistanceIndex: challenge.player1DistanceIndex,
      opponentDistanceIndex: challenge.player2DistanceIndex,
      distanceLabel: (int? index) => _distanceLabel(index, distances),
    );
  }

  String? _distanceLabel(int? index, List<String> distances) {
    if (index == null || index < 0 || index >= distances.length) return null;
    return distances[index];
  }

  Widget _statusChip(String label) {
    return Container(
      padding: context.appDimensions.paddingMedium,
      decoration: BoxDecoration(
        color: context.appColors.primary.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(999),
      ),
      child: AppText.bodySmall(label, fontWeight: FontWeight.bold),
    );
  }

  Widget _ongoingChallengeCard({
    required _ChallengeCardData challenge,
    required List<String> cornholeDistances,
    required List<Widget> actions,
  }) {
    final bool isCurrentUserChallenger = challenge.role != 'opponent';
    final int currentPlayerScore = isCurrentUserChallenger
        ? (challenge.player1Score ?? 0)
        : (challenge.player2Score ?? 0);
    final int opponentScore = isCurrentUserChallenger
        ? (challenge.player2Score ?? 0)
        : (challenge.player1Score ?? 0);
    final String gameTitle = _recentMatchGameTitle(
      challenge,
      cornholeDistances,
    );

    return InkWell(
      onTap: () => _openActiveMatch(challenge),
      borderRadius: BorderRadius.circular(context.appDimensions.radiusCard),
      child: Container(
        padding: context.appDimensions.paddingMedium,
        decoration: BoxDecoration(
          color: context.appColors.background,
          borderRadius: BorderRadius.circular(context.appDimensions.radiusCard),
          border: Border.all(
            color: context.appColors.textMuted.withValues(alpha: 0.12),
          ),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: context.appDimensions.paddingMedium,
              decoration: BoxDecoration(
                color: context.appColors.surfaceMutedStrong,
                borderRadius: BorderRadius.circular(
                  context.appDimensions.radiusMedium,
                ),
              ),
              child: Icon(
                MatchFormatRegistry.iconFor(challenge.matchType),
                color: context.appColors.textMuted,
              ),
            ),
            const HorizontalGap.small(),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: AppText.body(
                          gameTitle,
                          fontWeight: FontWeight.bold,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const HorizontalGap.small(),
                      _statusChip('Ongoing'),
                    ],
                  ),
                  const VerticalGap.small(),
                  Row(
                    children: [
                      Expanded(
                        child: AppText.bodySmall(
                          'You',
                          fontWeight: FontWeight.bold,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const HorizontalGap.small(),
                      AppText.body(
                        currentPlayerScore.toString(),
                        fontWeight: FontWeight.bold,
                      ),
                      const HorizontalGap.tiny(),
                      AppText.body(
                        '-',
                        fontWeight: FontWeight.bold,
                        color: context.appColors.textMuted,
                      ),
                      const HorizontalGap.tiny(),
                      AppText.body(
                        opponentScore.toString(),
                        fontWeight: FontWeight.bold,
                      ),
                      const HorizontalGap.small(),
                      Expanded(
                        child: AppText.bodySmall(
                          challenge.otherPlayerName,
                          fontWeight: FontWeight.bold,
                          textAlign: TextAlign.end,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                  const VerticalGap.tiny(),
                  AppText.bodySmall(
                    '${_ratedStatusLabel(challenge)} match',
                    color: context.appColors.textMuted,
                  ),
                  if (actions.isNotEmpty) ...[
                    const VerticalGap.small(),
                    Wrap(
                      spacing: context.appSpacing.verticalSm,
                      runSpacing: context.appSpacing.verticalSm,
                      children: actions,
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _recentMatchCard(
    _ChallengeCardData match,
    List<String> cornholeDistances,
  ) {
    final bool isCurrentUserChallenger = match.role != 'opponent';
    final int currentPlayerScore = isCurrentUserChallenger
        ? (match.player1Score ?? 0)
        : (match.player2Score ?? 0);
    final int opponentScore = isCurrentUserChallenger
        ? (match.player2Score ?? 0)
        : (match.player1Score ?? 0);
    final bool isDraw = currentPlayerScore == opponentScore;
    final bool userWon = _userWonMatch(
      match,
      currentPlayerScore: currentPlayerScore,
      opponentScore: opponentScore,
    );
    final String gameTitle = _recentMatchGameTitle(
      match,
      cornholeDistances,
      preferHandicapCache: true,
    );

    return Padding(
      padding: EdgeInsets.only(bottom: context.appSpacing.verticalSm),
      child: Container(
        padding: context.appDimensions.paddingMedium,
        decoration: BoxDecoration(
          color: context.appColors.background,
          borderRadius: BorderRadius.circular(context.appDimensions.radiusCard),
          border: Border.all(
            color: context.appColors.textMuted.withValues(alpha: 0.12),
          ),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: context.appDimensions.paddingMedium,
              decoration: BoxDecoration(
                color: context.appColors.surfaceMutedStrong,
                borderRadius: BorderRadius.circular(
                  context.appDimensions.radiusMedium,
                ),
              ),
              child: Icon(
                MatchFormatRegistry.iconFor(match.matchType),
                color: context.appColors.textMuted,
              ),
            ),
            const HorizontalGap.small(),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: match.opponentRatingNew != null
                            ? RichText(
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                text: TextSpan(
                                  children: [
                                    TextSpan(
                                      text: match.otherPlayerName,
                                      style: context.appText.body.copyWith(
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                    TextSpan(
                                      text: ' (${match.opponentRatingNew})',
                                      style: context.appText.bodySmall.copyWith(
                                        color: context.appColors.textMuted,
                                      ),
                                    ),
                                  ],
                                ),
                              )
                            : AppText.body(
                                match.otherPlayerName,
                                fontWeight: FontWeight.bold,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                      ),
                      const HorizontalGap.small(),
                      AppText.body(
                        '$currentPlayerScore - $opponentScore',
                        fontWeight: FontWeight.bold,
                      ),
                    ],
                  ),
                  const VerticalGap.tiny(),
                  AppText.bodySmall(
                    '$gameTitle • ${_recentMatchDateLabel(match)}',
                    color: context.appColors.textMuted,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            const HorizontalGap.small(),
            Container(
              padding: context.appDimensions.paddingMedium,
              decoration: BoxDecoration(
                color: isDraw
                    ? context.appColors.surfaceMuted
                    : (userWon
                          ? context.appColors.successMuted
                          : context.appColors.errorMuted),
                borderRadius: BorderRadius.circular(
                  context.appDimensions.radiusButton,
                ),
              ),
              child: AppText.bodySmall(
                isDraw ? 'Draw' : (userWon ? 'W' : 'L'),
                fontWeight: FontWeight.bold,
                color: isDraw
                    ? context.appColors.textMuted
                    : (userWon
                          ? context.appColors.success
                          : context.appColors.error),
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _recentMatchGameTitle(
    _ChallengeCardData match,
    List<String> distances, {
    bool preferHandicapCache = false,
  }) {
    final MatchFormatDefinition? format = MatchFormatRegistry.byType(
      match.matchType,
    );
    final String label =
        format?.title ?? MatchFormatRegistry.labelFor(match.matchType);
    if (format?.supportsDistanceLabel == true) {
      final bool? cachedHandicap = _matchHandicapCache[match.matchId];
      final bool isHandicap = cachedHandicap ?? match.handicap;
      if (isHandicap) {
        return '$label • HC';
      }
      if (preferHandicapCache && cachedHandicap == null) {
        return label;
      }
      if (match.distanceIndex != null &&
          match.distanceIndex! >= 0 &&
          match.distanceIndex! < distances.length) {
        return '$label • ${distances[match.distanceIndex!]}';
      }
    }
    return label;
  }

  String _recentMatchDateLabel(_ChallengeCardData match) {
    return DateFormat(
      'MMM d',
    ).format(DateTime.fromMillisecondsSinceEpoch(match.updatedAt));
  }

  bool _userWonMatch(
    _ChallengeCardData match, {
    required int currentPlayerScore,
    required int opponentScore,
  }) {
    if (currentPlayerScore == opponentScore) return false;
    if (MatchFormatRegistry.byType(match.matchType)?.lowerScoreWins == true) {
      return currentPlayerScore < opponentScore;
    }
    return currentPlayerScore > opponentScore;
  }

  String _ratedStatusLabel(_ChallengeCardData match) {
    return match.rated ? 'Rated' : 'Unrated';
  }

  void _maybeAutoOpenOutgoingChallenge(List<_ChallengeCardData> outgoing) {
    if (!mounted || _isAutoOpeningOutgoingMatch) {
      return;
    }

    final ModalRoute<dynamic>? route = ModalRoute.of(context);
    if (route != null && !route.isCurrent) {
      return;
    }

    _ChallengeCardData? activeOutgoingChallenge;
    for (final _ChallengeCardData challenge in outgoing) {
      if (challenge.status == 'active' &&
          challenge.started &&
          challenge.matchId.trim().isNotEmpty) {
        activeOutgoingChallenge = challenge;
        break;
      }
    }
    if (activeOutgoingChallenge == null) {
      return;
    }

    final String matchId = activeOutgoingChallenge.matchId;
    if (_autoOpenedOutgoingMatchIds.contains(matchId)) {
      return;
    }

    _autoOpenedOutgoingMatchIds.add(matchId);
    _isAutoOpeningOutgoingMatch = true;

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      bool opened = false;
      try {
        if (!mounted) return;
        final ModalRoute<dynamic>? latestRoute = ModalRoute.of(context);
        if (latestRoute != null && !latestRoute.isCurrent) {
          return;
        }
        opened = await _openActiveMatch(activeOutgoingChallenge!);
      } finally {
        if (!opened) {
          _autoOpenedOutgoingMatchIds.remove(matchId);
        }
        _isAutoOpeningOutgoingMatch = false;
      }
    });
  }

  Future<void> _setChallengeStatus(
    _ChallengeCardData challenge,
    String status,
  ) async {
    final String challengeId = challenge.challengeId;
    final String matchId = challenge.matchId;
    final String challengerUid = challenge.challengerUid;
    final String opponentUid = challenge.opponentUid;

    if (status == 'accepted') {
      if (challengeId.isEmpty) return;
      final String? matchId = await MatchChallengeService.acceptChallenge(
        challengeId: challengeId,
      );
      if (matchId == null) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: AppText.bodySmall(
                'Challenge unavailable or another match is open.',
              ),
            ),
          );
        }
        return;
      }
      await _openActiveMatch(challenge);
      return;
    }

    if (status == 'cancelled') {
      try {
        await MatchChallengeService.cancelMatchOrChallenge(
          db: _db,
          matchId: matchId,
          challengeId: challengeId,
          fallbackChallengerUid: challengerUid,
          fallbackOpponentUid: opponentUid,
        );
        _autoOpenedOutgoingMatchIds.remove(matchId);
      } catch (error) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: AppText.bodySmall('Failed to cancel challenge: $error'),
          ),
        );
      }
      return;
    }
    if (challengeId.isEmpty) return;
    await _db.child('_matchChallenges/$challengeId/status').set(status);
    await MatchChallengeService.removeTerminalChallenge(
      db: _db,
      challengeId: challengeId,
      fallbackChallengerUid: challengerUid,
      fallbackOpponentUid: opponentUid,
    );
  }

  Future<bool> _openActiveMatch(_ChallengeCardData challenge) async {
    if (!mounted) return false;

    final DataSnapshot snapshot = await CompeteMatchService.matchRef(
      _db,
      challenge.matchId,
    ).get();
    if (snapshot.value is! Map || !mounted) return false;
    final Map<dynamic, dynamic> raw = Map<dynamic, dynamic>.from(
      snapshot.value! as Map<dynamic, dynamic>,
    );
    final String type = (raw['type'] ?? challenge.matchType).toString();
    final MatchFormatDefinition? format = MatchFormatRegistry.byType(type);
    if (format == null) return false;
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => format.buildActiveMatchPage(
          MatchFormatRouteContext(
            db: _db,
            matchId: challenge.matchId,
            challengeId: challenge.challengeId,
            raw: raw,
          ),
        ),
      ),
    );
    return true;
  }

  int _challengeSort(_ChallengeCardData a, _ChallengeCardData b) {
    final int prioA = _challengePriority(a);
    final int prioB = _challengePriority(b);
    if (prioA != prioB) {
      return prioA.compareTo(prioB);
    }
    return b.updatedAt.compareTo(a.updatedAt);
  }

  int _challengePriority(_ChallengeCardData challenge) {
    if (challenge.status == 'active') return 0;
    return 1;
  }

  bool _canCancelOngoingChallenge(_ChallengeCardData challenge) {
    if (challenge.status != 'active' || !challenge.started) return false;
    final int p1 = challenge.player1Score ?? 0;
    final int p2 = challenge.player2Score ?? 0;
    return p1 == 0 && p2 == 0;
  }
}

/// The slice of the match feed the page renders, parsed once per snapshot.
class _MatchFeed {
  const _MatchFeed({
    required this.incoming,
    required this.outgoing,
    required this.lastFiveMatches,
  });

  final List<_ChallengeCardData> incoming;
  final List<_ChallengeCardData> outgoing;
  final List<_ChallengeCardData> lastFiveMatches;

  bool get hasChallenges => incoming.isNotEmpty || outgoing.isNotEmpty;

  bool get hasStartedActiveMatch =>
      [...incoming, ...outgoing].any((c) => c.status == 'active');

  bool get hasOngoingMatch => hasStartedActiveMatch;

  bool get hasOpenOutgoingChallenge =>
      outgoing.any((c) => c.status == 'pending' || c.status == 'active');
}

class _ChallengeCardData {
  const _ChallengeCardData({
    required this.matchId,
    required this.challengeId,
    required this.challengerName,
    required this.opponentName,
    required this.otherPlayerName,
    required this.matchType,
    required this.challengerUid,
    required this.opponentUid,
    required this.distanceIndex,
    required this.player1DistanceIndex,
    required this.player2DistanceIndex,
    required this.handicap,
    required this.status,
    required this.started,
    required this.rated,
    required this.role,
    required this.updatedAt,
    required this.player1Score,
    required this.player2Score,
    required this.winnerName,
    required this.ratingOld,
    required this.ratingNew,
    required this.ratingDelta,
    required this.opponentRatingOld,
    required this.opponentRatingNew,
    required this.opponentRatingDelta,
  });

  final String matchId;
  final String challengeId;
  final String challengerName;
  final String opponentName;
  final String otherPlayerName;
  final String matchType;
  final String challengerUid;
  final String opponentUid;
  final int? distanceIndex;
  final int? player1DistanceIndex;
  final int? player2DistanceIndex;
  final bool handicap;
  final String status;
  final bool started;
  final bool rated;
  final String role;
  final int updatedAt;
  final int? player1Score;
  final int? player2Score;
  final String winnerName;
  final int? ratingOld;
  final int? ratingNew;
  final int? ratingDelta;
  final int? opponentRatingOld;
  final int? opponentRatingNew;
  final int? opponentRatingDelta;
}
