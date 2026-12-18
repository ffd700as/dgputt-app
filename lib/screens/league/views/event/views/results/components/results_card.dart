import 'package:dgputt/components/rating/player_rating_label.dart';
import 'package:dgputt/models/league_models.dart';
import 'package:dgputt/models/league_event_enums.dart';
import 'package:dgputt/models/round.dart';
import 'package:dgputt/providers/league_event_provider.dart';
import 'package:dgputt/providers/setting_provider.dart';
import 'package:dgputt/screens/league/views/event/views/results/components/player_identity_tokens.dart';
import 'package:dgputt/screens/league/views/event/views/results/components/results_card_round_details_table.dart';
import 'package:dgputt/screens/league/views/event/views/results/components/results_card_title.dart';
import 'package:dgputt/screens/league/views/event/views/results/components/results_row_tile.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';

class ResultsCard extends StatelessWidget {
  final LeaguePlayer player;
  final int index, tabIndex, position;
  final bool total;
  final bool isExpanded;
  final ValueChanged<bool> onExpansionChanged;
  final bool compact;

  /// Reserves the live status column, and the colour of this row's dot in it.
  final bool showStatus;
  final Color? statusColor;

  const ResultsCard({
    super.key,
    required this.player,
    required this.index,
    required this.total,
    required this.tabIndex,
    required this.position,
    required this.isExpanded,
    required this.onExpansionChanged,
    this.compact = false,
    this.showStatus = false,
    this.statusColor,
  });

  List<int> _ensureLen(List<int>? src, int len) {
    final List<int> base = List<int>.from(src ?? const <int>[]);
    if (base.length >= len) return base;
    return base..addAll(List<int>.filled(len - base.length, 0));
  }

  int _rawHitsForRound(
    LeagueEventProvider lep,
    Round round,
    bool isStations,
    int stationCount,
  ) {
    if (!isStations) {
      return round.hits ?? 0;
    }
    // Target round: nothing after the round's end station counts.
    if (lep.isTargetRound) return lep.countedHitsFor(round);
    final List<int> hitsPerSeq = _ensureLen(
      List<int>.from(round.hitsPerSequence ?? const <int>[]),
      stationCount,
    );
    return hitsPerSeq.fold<int>(0, (sum, e) => sum + e);
  }

  @override
  Widget build(BuildContext context) {
    List<Round> rounds = player.rounds!;
    final lep = context.read<LeagueEventProvider>();
    final bool isStations = lep.eventFormat == EventFormat.stations;
    final int stationCount = isStations
        ? (lep.activeEvent?.formatConfig?.stations.length ?? 0)
        : 0;
    final bool isStormputt = lep.eventFormat == EventFormat.stormputt;
    final bool hideGroupBadge =
        lep.isDoubles &&
        (isStations || isStormputt) &&
        (player.pairId?.isNotEmpty ?? false);

    int scoreHits;
    int totalPutts;
    int rawHits;
    if (total) {
      scoreHits = rounds.fold<int>(
        0,
        (sum, round) => sum + lep.roundPointsFor(round),
      );
      totalPutts = rounds.fold<int>(
        0,
        (sum, round) => sum + lep.countedPuttsFor(round),
      );
      rawHits = rounds.fold<int>(
        0,
        (sum, round) =>
            sum + _rawHitsForRound(lep, round, isStations, stationCount),
      );
    } else {
      final Round round = rounds[tabIndex - 1];
      scoreHits = lep.roundPointsFor(round);
      totalPutts = lep.countedPuttsFor(round);
      rawHits = _rawHitsForRound(lep, round, isStations, stationCount);
    }
    double totalPercent = totalPutts != 0 ? (rawHits / totalPutts) * 100 : 0;

    final String uid = FirebaseAuth.instance.currentUser!.uid;
    return ResultsRowTile(
      tileKey: ValueKey(player.uid),
      position: position,
      content: ResultsCardTitle(
        player: player,
        tabIndex: tabIndex,
        showGroupBadge: !hideGroupBadge,
        compact: compact,
      ),
      // Survival: the letters or lives left, next to the score.
      // Time: the time fills the score column, so the putts made show here,
      // straight from the hits: rounds saved before Time dropped station
      // points still have points stored.
      percentLabel: lep.isHorseRound
          ? lep.horseLettersLabel(rounds, total: total, tabIndex: tabIndex)
          : lep.showsScoreInPercentColumn
          ? '$rawHits'
          : '${totalPercent.toStringAsFixed(0)}%',
      scoreFlag: lep.reachedTarget(rounds, total: total, tabIndex: tabIndex),
      widePercent: lep.isHorseRound,
      wideScore: lep.isTimeRound || lep.isScoreTiesOnTime,
      // Score settled on time: the time that orders equal scores.
      scoreSubLabel: lep.isScoreTiesOnTime
          ? lep.timeLabel(rounds, total: total, tabIndex: tabIndex)
          : null,
      scoreLabel: lep.isTimeRound
          ? lep.timeLabel(rounds, total: total, tabIndex: tabIndex)
          // Survival: the score wins; with increasing distance, the
          // distance reached.
          : lep.isHorseRound
          ? lep.survivalScoreLabel(
              [rounds],
              total: total,
              tabIndex: tabIndex,
              points: scoreHits,
              standardLabels: context.read<SettingsProvider>().dst,
            )
          // Gauntlet: putts taken, fewest wins.
          : lep.isGauntletRound
          ? lep.gauntletPuttsLabel([rounds], total: total, tabIndex: tabIndex)
          : '$scoreHits',
      showStatus: showStatus,
      statusColor: statusColor,
      highlight: uid == player.uid,
      compact: compact,
      isExpanded: isExpanded,
      onExpansionChanged: onExpansionChanged,
      children: [
        _metaLine(context, rounds, lep),
        ResultsCardRoundDetailsTable(
          rounds: rounds,
          total: total,
          tabIndex: tabIndex,
        ),
      ],
    );
  }

  /// Rating this card covers: the number the player sits on and, once the
  /// event has been rated, how far this round (or the whole event, on the
  /// total tab) moved it.
  ({int? rating, int? delta}) _ratingForTab(List<Round> rounds) {
    if (total) {
      int? rating;
      int? delta;
      for (final Round round in rounds) {
        final RoundRatingSummary? summary = round.ratingSummary;
        if (summary == null) continue;
        rating = summary.newRating;
        delta = (delta ?? 0) + summary.delta;
      }
      return (rating: rating, delta: delta);
    }
    final int roundIndex = tabIndex - 1;
    if (roundIndex < 0 || roundIndex >= rounds.length) {
      return (rating: null, delta: null);
    }
    final RoundRatingSummary? summary = rounds[roundIndex].ratingSummary;
    if (summary == null) return (rating: null, delta: null);
    return (rating: summary.newRating, delta: summary.delta);
  }

  /// Thin strip above the details table: the player's rating on the left,
  /// flag and PDGA number on the right.
  Widget _metaLine(
    BuildContext context,
    List<Round> rounds,
    LeagueEventProvider lep,
  ) {
    final ({int? rating, int? delta}) movement = _ratingForTab(rounds);
    final int? delta = lep.finished ? movement.delta : null;
    // Without a flag or PDGA number the strip is the rating alone, and it
    // hides itself, border and all, when the player has no rating yet.
    if (!PlayerIdentityTokens.hasAny(player)) {
      return PlayerRatingLabel(
        uid: player.uid,
        rating: movement.rating,
        delta: delta,
        wrap: _strip,
      );
    }
    return _strip(
      context,
      Row(
        children: [
          PlayerRatingLabel(
            uid: player.uid,
            rating: movement.rating,
            delta: delta,
          ),
          const Spacer(),
          PlayerIdentityTokens(player: player),
        ],
      ),
    );
  }

  Widget _strip(BuildContext context, Widget child) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.fromLTRB(compact ? 8 : 12, 2, 12, 4),
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(color: context.appColors.surfaceMutedStrong),
        ),
      ),
      child: child,
    );
  }
}
