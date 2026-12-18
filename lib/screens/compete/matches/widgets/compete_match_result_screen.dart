import 'dart:ui';

import 'package:dgputt/components/games/share/share_card_data.dart';
import 'package:dgputt/components/games/share/share_sheet.dart';
import 'package:dgputt/design_system/app_button.dart';
import 'package:dgputt/design_system/app_icons.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/horizontal_gap.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/models/game.dart';
import 'package:dgputt/models/player_rating.dart';
import 'package:dgputt/providers/profile_provider.dart';
import 'package:dgputt/providers/setting_provider.dart';
import 'package:dgputt/screens/compete/matches/match_format_registry.dart';
import 'package:dgputt/services/compete/rating/player_rating_config.dart';
import 'package:dgputt/services/compete/rating/player_rating_engine.dart';
import 'package:dgputt/services/countries/countries.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:provider/provider.dart';

class CompeteMatchResultScreen extends StatefulWidget {
  const CompeteMatchResultScreen({
    super.key,
    required this.initialResult,
    this.onCompleteMatch,
  });

  final CompeteMatchResultData initialResult;
  final Future<CompeteMatchResultData?> Function()? onCompleteMatch;

  @override
  State<CompeteMatchResultScreen> createState() =>
      _CompeteMatchResultScreenState();
}

class _CompeteMatchResultScreenState extends State<CompeteMatchResultScreen> {
  /// The leaving action currently storing the match, which is the button
  /// carrying the spinner.
  CompeteMatchResultAction? _activeAction;

  /// Whether the match is being stored on its way to the share preview. Sharing
  /// is not a leaving action, so it has no button of the [_activeAction] kind,
  /// but it locks the screen the same way while the save runs.
  bool _savingToShare = false;

  /// The saved result, once this screen has stored it - the share card is
  /// built from this so it reflects what was actually recorded (ratings
  /// included), not the preview shown before saving.
  CompeteMatchResultData? _savedResult;

  CompeteMatchResultData get _result => _savedResult ?? widget.initialResult;

  bool get _canSave => widget.onCompleteMatch != null && !_result.isFinalized;
  bool get _isBusy => _activeAction != null || _savingToShare;

  /// Store the match if it isn't stored yet, then leave with [action].
  Future<void> _handleAction(CompeteMatchResultAction action) async {
    if (_isBusy) return;

    if (action != CompeteMatchResultAction.editScore && _canSave) {
      setState(() => _activeAction = action);
      final bool stored = await _store();
      if (!mounted) return;
      setState(() => _activeAction = null);
      if (!stored) return;
    }
    if (mounted) Navigator.of(context).pop(action);
  }

  /// Store the match if it isn't stored yet, then open the share preview over
  /// this screen.
  ///
  /// The one action that keeps the player here: they choose what to do with the
  /// match once the preview closes. Every other action is a way of leaving.
  Future<void> _saveAndShare() async {
    if (_isBusy) return;

    if (_canSave) {
      setState(() => _savingToShare = true);
      final bool stored = await _store();
      if (!mounted) return;
      setState(() => _savingToShare = false);
      if (!stored) return;
    }
    await _share();
  }

  /// Hand the match to the owning screen to store, keeping whatever it recorded
  /// (ratings included). Reports whether it landed.
  Future<bool> _store() async {
    final CompeteMatchResultData? savedResult = await widget.onCompleteMatch
        ?.call();
    if (savedResult != null) _savedResult = savedResult;
    return savedResult != null;
  }

  /// Open the same share preview the games use, built from this match.
  Future<void> _share() async {
    final String uid = FirebaseAuth.instance.currentUser?.uid ?? '';
    final String? country = context.read<ProfileProvider>().country;
    await ShareSheet.forData(
      context,
      data: buildCompeteMatchShareData(
        result: _result,
        viewerUid: uid,
        distanceLabel: _distanceLabel(uid),
        flag: getCountryFlag(country ?? ''),
      ),
    );
  }

  /// The "RANGE" the games put on their cards, in the viewer's own units.
  ///
  /// A format that fixes one distance names it. Jyly does not - it walks a
  /// six-step ladder - so it names the ladder's span instead, which is the
  /// honest answer to "how far were you putting from" and the one a reader
  /// expects to see on a jyly card.
  String? _distanceLabel(String uid) {
    final SettingsProvider settings = context.read<SettingsProvider>();
    final List<String> ladder = settings.dst;
    String? rung(int index) =>
        index >= 0 && index < ladder.length ? ladder[index] : null;

    // Jyly is asked first and never by its stored distanceIndex: that field
    // holds the handicap max or the challenge's setup distance, so reading it
    // as "where the match was played from" names a single rung of a ladder
    // the players walked all six of.
    final List<int>? steps = _result.ladderSteps(
      playerMaxIndex: _result.playerFor(uid)?.distanceIndex,
    );
    if (steps != null) {
      final String? from = rung(steps.first);
      final String? to = rung(steps.last);
      if (from != null && to != null) return '$from-$to';
      return null;
    }

    final int? index =
        _result.playerFor(uid)?.distanceIndex ?? _result.distanceIndex;
    return index == null ? null : rung(index);
  }

  @override
  Widget build(BuildContext context) {
    final double maxWidth = context.appView.logicalWidth > 640
        ? 560
        : context.appView.logicalWidth;

    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      backgroundColor: Colors.transparent,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: Container(
          padding: context.appDimensions.paddingCard,
          decoration: BoxDecoration(
            color: context.appColors.background,
            borderRadius: BorderRadius.circular(
              context.appDimensions.radiusSheet,
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _HeroCard(result: _result),
              const VerticalGap.small(),
              // Five actions is a lot for a dialog that also carries a hero
              // card, so the stack runs compact and tightly spaced - the
              // games' shape, at a height that still leaves the result
              // itself the biggest thing on screen.
              SizedBox(
                width: double.infinity,
                child: AppButton.primary(
                  label: 'Play Again',
                  size: AppButtonSize.compact,
                  onPressed: _isBusy
                      ? null
                      : () => _handleAction(CompeteMatchResultAction.playAgain),
                  isLoading:
                      _activeAction == CompeteMatchResultAction.playAgain,
                ),
              ),
              const VerticalGap.tiny(),
              SizedBox(
                width: double.infinity,
                child: AppButton.secondary(
                  label: 'New match',
                  size: AppButtonSize.compact,
                  onPressed: _isBusy
                      ? null
                      : () => _handleAction(CompeteMatchResultAction.newMatch),
                  isLoading: _activeAction == CompeteMatchResultAction.newMatch,
                ),
              ),
              const VerticalGap.tiny(),
              SizedBox(
                width: double.infinity,
                child: AppButton.outlined(
                  label: 'Done',
                  size: AppButtonSize.compact,
                  onPressed: _isBusy
                      ? null
                      : () => _handleAction(CompeteMatchResultAction.done),
                  isLoading: _activeAction == CompeteMatchResultAction.done,
                ),
              ),
              const VerticalGap.tiny(),
              SizedBox(
                width: double.infinity,
                child: AppButton.outlined(
                  // Labelled for what the player wants, not for the
                  // bookkeeping: pressing it still stores the match first if
                  // it isn't stored yet, and does nothing extra thereafter.
                  label: 'Share',
                  icon: Icons.share,
                  size: AppButtonSize.compact,
                  onPressed: _isBusy ? null : _saveAndShare,
                  disabled: _isBusy,
                ),
              ),
              if (_canSave) ...[
                const VerticalGap.tiny(),
                SizedBox(
                  width: double.infinity,
                  child: AppButton.text(
                    label: 'Edit Score',
                    onPressed: _isBusy
                        ? null
                        : () =>
                              _handleAction(CompeteMatchResultAction.editScore),
                    size: AppButtonSize.compact,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Whether [gameLabel] names a format the *lower* score wins.
///
/// Delegates to [MatchFormatRegistry.lowerScoreWinsFor], which reads the flag
/// off the format definition - the same one the matches list scores by, so the
/// two can never disagree about who won.
bool competeLowerScoreWins(String gameLabel) =>
    MatchFormatRegistry.lowerScoreWinsFor(gameLabel);

/// How the player left the match result.
///
/// Sharing is deliberately absent: it opens the preview over the result screen
/// and leaves it standing, so it never comes back to the owning screen as a
/// dismissal and has no business in the switch that handles one.
enum CompeteMatchResultAction { playAgain, newMatch, done, editScore }

/// The share card for a finished compete match.
///
/// Same card and same sheet the games share through, so a match posts in the
/// app's one visual language. What differs is what a match *is*: there is no
/// personal best to celebrate - the result is who beat whom - so the badge
/// carries the standing [_matchBadge] line instead of an achievement, and the
/// identity glyph is the crossed swords rather than the game's own icon.
ShareCardData buildCompeteMatchShareData({
  required CompeteMatchResultData result,
  required String viewerUid,
  String? distanceLabel,
  String? flag,
  DateTime? date,
}) {
  final CompeteMatchPlayerResult? viewer = result.playerFor(viewerUid);
  final CompeteMatchPlayerResult? opponent = result.opponentOf(viewerUid);
  // The viewer's score always comes first - the card is theirs to post, and
  // "0-8" has to mean what they'd say out loud. Only a match viewed by
  // someone who didn't play it keeps the stored order.
  final CompeteMatchPlayerResult first = viewer ?? result.player1;
  final CompeteMatchPlayerResult second = opponent ?? result.player2;
  final String score = '${first.score}-${second.score}';

  // Who won is read off the two scores the card is about to print, never off
  // a stored winner flag. A card claiming "I BEAT SAM" above a 0-8 is worse
  // than one merely out of step with the database: the scores are the thing
  // the player and everyone they show it to will read, so the words have to
  // follow them.
  final String other = second.displayName.toUpperCase();
  final String subtitle;
  if (first.score != second.score) {
    final bool firstWon = result.scoreBeats(first.score, second.score);
    if (viewer != null) {
      subtitle = firstWon ? 'I BEAT $other' : 'I LOST TO $other';
    } else {
      subtitle = '${(firstWon ? first : second).displayName.toUpperCase()} WON';
    }
  } else {
    // Level scores cannot settle themselves, so this is the one case that has
    // to trust what the match recorded - a forfeit or retirement can name a
    // winner the scoreline doesn't.
    final String recorded = result.winnerName.trim();
    if (!result.isDraw && recorded.isNotEmpty) {
      if (viewer != null) {
        subtitle = recorded == viewer.displayName
            ? 'I BEAT $other'
            : 'I LOST TO $other';
      } else {
        subtitle = '${recorded.toUpperCase()} WON';
      }
    } else {
      subtitle = viewer != null ? 'I DREW WITH $other' : 'DRAW';
    }
  }

  final CompeteMatchPlayerRatingChange? rating = viewer?.ratingChange;

  return ShareCardData(
    gameKey: result.shareGameKey,
    title: result.shareTitle,
    iconAsset: AppIcons.match,
    score: score,
    scoreLayout: ShareScoreLayout.scoreline,
    scoreSubtitle: subtitle,
    highlight: _matchBadge,
    // Where the games report what they made, a match reports what it moved:
    // the rating you now hold, with the swing that got you there.
    stat: rating == null
        ? null
        : ShareStat(
            'NEW RATING',
            '${rating.newRating}',
            valueSuffix: _ratingSwingLabel(rating.delta),
          ),
    secondaryStat: distanceLabel == null || distanceLabel.isEmpty
        ? null
        : ShareStat('RANGE', distanceLabel),
    flag: flag,
    date: date ?? DateTime.now(),
  );
}

/// What the card's badge says on a match. A match has no personal record to
/// beat, so the slot brands the mode rather than inventing an achievement.
const String _matchBadge = 'DGPUTT MATCHES';

/// "(+12)" - what this match did to the rating, trailing where it now stands.
String _ratingSwingLabel(int delta) => '(${delta > 0 ? '+' : ''}$delta)';

class CompeteMatchResultData {
  const CompeteMatchResultData({
    required this.gameLabel,
    required this.player1,
    required this.player2,
    required this.isRated,
    required this.isDraw,
    required this.winnerName,
    required this.isFinalized,
    this.distanceIndex,
    this.gameMode = '',
  });

  final String gameLabel;
  final CompeteMatchPlayerResult player1;
  final CompeteMatchPlayerResult player2;
  final bool isRated;
  final bool isDraw;
  final String winnerName;
  final bool isFinalized;

  /// The distance both players putted from, when the format has one and it is
  /// shared. A handicap match leaves this null and carries a distance per
  /// player instead; the ladder formats have none at all.
  ///
  /// Beware on jyly: the field is present there but means the handicap max or
  /// the challenge's setup distance, never "the distance the match was played
  /// from". See [ladderSteps].
  final int? distanceIndex;

  /// Raw `gameMode` off the match - `handicap`, `long`, or empty. Needed
  /// because jyly's variants share one label.
  final String gameMode;

  bool get isHandicap => gameMode.toLowerCase() == 'handicap';

  /// Whether this format walks a ladder of distances rather than fixing one.
  bool get isLadderFormat => shareGameKey.contains('jyly');

  /// The six rungs a jyly match moves between, as indices on the 0–11 ladder,
  /// or null for a format that fixes a single distance.
  ///
  /// Handicap jyly ends its six steps on the player's own max, so the span is
  /// personal; the standard modes are fixed at 5–10m and 10–15m.
  List<int>? ladderSteps({int? playerMaxIndex}) {
    if (!isLadderFormat) return null;
    if (isHandicap) {
      final int? max = playerMaxIndex ?? distanceIndex;
      if (max == null) return null;
      final int top = max.clamp(5, 11);
      return [top - 5, top];
    }
    // 4m is rung 0, so normal jyly (5–10m) is 1–6 and long (10–15m) is 6–11.
    return shareGameKey.contains('long') ? const [6, 11] : const [1, 6];
  }

  String get headline =>
      isDraw ? 'Match finished tied' : '$winnerName won the match';

  bool get hasAnyRatingData =>
      player1.ratingChange != null || player2.ratingChange != null;

  /// The side [uid] played, or null when the viewer wasn't in this match -
  /// a TD entering someone else's result, say.
  CompeteMatchPlayerResult? playerFor(String uid) {
    if (uid.isEmpty) return null;
    if (player1.uid == uid) return player1;
    if (player2.uid == uid) return player2;
    return null;
  }

  /// The other side from [uid]'s point of view; null on the same condition as
  /// [playerFor].
  CompeteMatchPlayerResult? opponentOf(String uid) {
    if (uid.isEmpty) return null;
    if (player1.uid == uid) return player2;
    if (player2.uid == uid) return player1;
    return null;
  }

  /// Whether this format is won by the lower score - see
  /// [competeLowerScoreWins].
  bool get lowerScoreWins => competeLowerScoreWins(gameLabel);

  /// Whether [a] beats [b] in this format, which is not always "scores more".
  bool scoreBeats(int a, int b) => lowerScoreWins ? a < b : a > b;

  /// Key the share card resolves its accent colour from - the game the match
  /// was played with, since that colour is what makes a jyly match look like
  /// jyly. The glyph is overridden separately.
  String get shareGameKey => gameLabel.toLowerCase().replaceAll(' ', '');

  /// "Cornhole Match", "Jyly Match", or plain "Match" when the mode is
  /// unnamed - the card's title line.
  String get shareTitle {
    final String label = gameLabel.trim();
    if (label.isEmpty || label.toLowerCase() == 'match') return 'Match';
    return '$label Match';
  }

  bool get shouldRetryForRatingSummary =>
      isRated &&
      !hasAnyRatingData &&
      player1.isRealPlayer &&
      player2.isRealPlayer;

  CompeteMatchResultData copyWith({
    CompeteMatchPlayerResult? player1,
    CompeteMatchPlayerResult? player2,
    bool? isFinalized,
  }) {
    return CompeteMatchResultData(
      gameLabel: gameLabel,
      player1: player1 ?? this.player1,
      player2: player2 ?? this.player2,
      isRated: isRated,
      isDraw: isDraw,
      winnerName: winnerName,
      isFinalized: isFinalized ?? this.isFinalized,
      distanceIndex: distanceIndex,
      gameMode: gameMode,
    );
  }

  factory CompeteMatchResultData.fromMatchMap({
    required Map<dynamic, dynamic> raw,
  }) {
    final Map<dynamic, dynamic> player1Raw = raw['player1'] is Map
        ? Map<dynamic, dynamic>.from(raw['player1'] as Map)
        : <dynamic, dynamic>{};
    final Map<dynamic, dynamic> player2Raw = raw['player2'] is Map
        ? Map<dynamic, dynamic>.from(raw['player2'] as Map)
        : <dynamic, dynamic>{};
    final Map<dynamic, dynamic> ratingSummary = raw['ratingSummary'] is Map
        ? Map<dynamic, dynamic>.from(raw['ratingSummary'] as Map)
        : <dynamic, dynamic>{};
    final Map<dynamic, dynamic> player1RatingRaw =
        ratingSummary['player1'] is Map
        ? Map<dynamic, dynamic>.from(ratingSummary['player1'] as Map)
        : <dynamic, dynamic>{};
    final Map<dynamic, dynamic> player2RatingRaw =
        ratingSummary['player2'] is Map
        ? Map<dynamic, dynamic>.from(ratingSummary['player2'] as Map)
        : <dynamic, dynamic>{};

    final bool isHandicapJyly =
        (raw['gameMode'] ?? '').toString().toLowerCase() == 'handicap' &&
        (raw['type'] ?? '').toString().toLowerCase().contains('jyly');

    int? distanceAt(Map<dynamic, dynamic> playerRaw, String sharedKey) {
      final dynamic own = isHandicapJyly
          ? raw[sharedKey] ??
                playerRaw['maxDistanceIndex'] ??
                playerRaw['distanceIndex']
          : playerRaw['distanceIndex'] ?? raw[sharedKey];
      return (own ?? raw['distanceIndex']) is num
          ? ((own ?? raw['distanceIndex']) as num).toInt()
          : null;
    }

    final String player1Name = (player1Raw['displayName'] ?? 'Player 1')
        .toString();
    final String player2Name = (player2Raw['displayName'] ?? 'Player 2')
        .toString();
    final int player1Score = (player1Raw['score'] as num?)?.toInt() ?? 0;
    final int player2Score = (player2Raw['score'] as num?)?.toInt() ?? 0;
    final String winnerKey = _resolveWinnerKey(
      raw: raw,
      player1Raw: player1Raw,
      player2Raw: player2Raw,
      player1Name: player1Name,
      player2Name: player2Name,
      player1Score: player1Score,
      player2Score: player2Score,
      lowerWins: competeLowerScoreWins(_gameLabelFromRaw(raw)),
    );
    final bool isDraw = winnerKey.isEmpty;
    final String winnerName = switch (winnerKey) {
      'player1' => player1Name,
      'player2' => player2Name,
      _ => '',
    };

    return CompeteMatchResultData(
      gameLabel: _gameLabelFromRaw(raw),
      distanceIndex: raw['distanceIndex'] is num
          ? (raw['distanceIndex'] as num).toInt()
          : null,
      gameMode: (raw['gameMode'] ?? '').toString(),
      isRated: raw['rated'] == true,
      isDraw: isDraw,
      winnerName: winnerName,
      isFinalized: raw['finished'] == true,
      player1: CompeteMatchPlayerResult(
        uid: (player1Raw['uid'] ?? '').toString(),
        displayName: player1Name,
        score: player1Score,
        isWinner: winnerKey == 'player1',
        ratingChange: CompeteMatchPlayerRatingChange.fromMap(player1RatingRaw),
        distanceIndex: distanceAt(player1Raw, 'player1DistanceIndex'),
      ),
      player2: CompeteMatchPlayerResult(
        uid: (player2Raw['uid'] ?? '').toString(),
        displayName: player2Name,
        score: player2Score,
        isWinner: winnerKey == 'player2',
        ratingChange: CompeteMatchPlayerRatingChange.fromMap(player2RatingRaw),
        distanceIndex: distanceAt(player2Raw, 'player2DistanceIndex'),
      ),
    );
  }

  static Future<CompeteMatchResultData?> loadFromMatchRef({
    required DatabaseReference matchRef,
    Duration initialDelay = const Duration(milliseconds: 150),
    int maxAttempts = 6,
    Duration retryDelay = const Duration(milliseconds: 250),
  }) async {
    if (initialDelay > Duration.zero) {
      await Future<void>.delayed(initialDelay);
    }

    for (int attempt = 0; attempt < maxAttempts; attempt++) {
      try {
        final DataSnapshot snapshot = await matchRef.get();
        if (snapshot.value is! Map) {
          return null;
        }

        final CompeteMatchResultData result =
            CompeteMatchResultData.fromMatchMap(
              raw: Map<dynamic, dynamic>.from(snapshot.value! as Map),
            );
        if (!result.shouldRetryForRatingSummary || attempt == maxAttempts - 1) {
          return result;
        }
      } on Object {
        if (attempt == maxAttempts - 1) {
          return null;
        }
      }
      await Future<void>.delayed(retryDelay);
    }

    return null;
  }

  static String _resolveWinnerKey({
    required Map<dynamic, dynamic> raw,
    required Map<dynamic, dynamic> player1Raw,
    required Map<dynamic, dynamic> player2Raw,
    required String player1Name,
    required String player2Name,
    required int player1Score,
    required int player2Score,
    required bool lowerWins,
  }) {
    final bool player1Winner = player1Raw['winner'] == true;
    final bool player2Winner = player2Raw['winner'] == true;
    if (player1Winner && !player2Winner) {
      return 'player1';
    }
    if (player2Winner && !player1Winner) {
      return 'player2';
    }
    if (player1Score != player2Score) {
      // Not simply the bigger number: sevens is won by the smaller one.
      final bool player1Ahead = lowerWins
          ? player1Score < player2Score
          : player1Score > player2Score;
      return player1Ahead ? 'player1' : 'player2';
    }

    final String storedWinner = (raw['winnerName'] ?? '').toString().trim();
    if (storedWinner.isEmpty || player1Name == player2Name) {
      return '';
    }
    if (storedWinner == player1Name) {
      return 'player1';
    }
    if (storedWinner == player2Name) {
      return 'player2';
    }
    return '';
  }

  /// The format's display name, spelled the way the live match screens and the
  /// format registry spell it - a match reloaded from the database has to title
  /// itself exactly as the one still on screen does.
  static String _gameLabelFromRaw(Map<dynamic, dynamic> raw) {
    final String type = (raw['type'] ?? '').toString().toLowerCase();
    final String gameMode = (raw['gameMode'] ?? '').toString().toLowerCase();
    if (type == 'cornhole') {
      return 'Cornhole';
    }
    if (type == 'jylylong' || gameMode == 'long') {
      return 'Jyly Long';
    }
    if (type == 'jyly') {
      return 'Jyly';
    }
    if (type == 'sevens') {
      return 'Sevens';
    }
    return 'Match';
  }
}

class CompeteMatchPlayerResult {
  const CompeteMatchPlayerResult({
    required this.uid,
    required this.displayName,
    required this.score,
    required this.isWinner,
    this.ratingChange,
    this.distanceIndex,
  });

  final String uid;
  final String displayName;
  final int score;
  final bool isWinner;
  final CompeteMatchPlayerRatingChange? ratingChange;

  /// Rung on the 0–11 distance ladder this player putted from, when the
  /// format records one. Per player because a handicap match gives each side
  /// its own distance; null for the ladder formats, which have no single
  /// distance to name.
  final int? distanceIndex;

  bool get isRealPlayer => isRealPlayerUid(uid);

  /// Whether [uid] is a dgputt account rather than a bye or a guest - the test
  /// a rating has to pass before it means anything.
  static bool isRealPlayerUid(String uid) =>
      uid.isNotEmpty && uid != 'BYE' && !uid.startsWith('dummy_');
}

class CompeteMatchPlayerRatingChange {
  const CompeteMatchPlayerRatingChange({
    required this.oldRating,
    required this.newRating,
    required this.delta,
  });

  final int oldRating;
  final int newRating;
  final int delta;

  static CompeteMatchPlayerRatingChange? fromMap(Map<dynamic, dynamic> raw) {
    final int? oldRating = (raw['old'] as num?)?.toInt();
    final int? newRating = (raw['new'] as num?)?.toInt();
    final int? delta = (raw['delta'] as num?)?.toInt();
    if (oldRating == null || newRating == null || delta == null) {
      return null;
    }
    return CompeteMatchPlayerRatingChange(
      oldRating: oldRating,
      newRating: newRating,
      delta: delta,
    );
  }
}

Future<CompeteMatchResultData> buildCompeteMatchPreviewResult({
  DatabaseReference? db,
  required String gameLabel,
  required String player1Uid,
  required String player1Name,
  required int player1Score,
  required String player2Uid,
  required String player2Name,
  required int player2Score,
  required bool isRated,
  required MatchOutcome outcomeForPlayer1,
  required int putts,
  required double avgDistanceMeters,

  /// Ladder rung both players putted from, for the formats that have one -
  /// carried onto the share card as its RANGE. Distinct from
  /// [avgDistanceMeters], which feeds the rating maths and is an average even
  /// where no single distance was played.
  int? distanceIndex,

  /// The match's `gameMode` (`handicap`, `long`, …) where it has one. Jyly's
  /// variants share a label, and the card's range depends on which it is.
  String gameMode = '',
  Future<CompeteMatchPreviewRatings?> Function()? previewRatingsLoader,
}) async {
  assert(db != null || previewRatingsLoader != null);
  final bool isDraw = player1Score == player2Score;
  final bool lowerWins = competeLowerScoreWins(gameLabel);
  final String winnerKey = isDraw
      ? ''
      : ((lowerWins ? player1Score < player2Score : player1Score > player2Score)
            ? 'player1'
            : 'player2');
  final String winnerName = switch (winnerKey) {
    'player1' => player1Name,
    'player2' => player2Name,
    _ => '',
  };
  CompeteMatchPreviewRatings? previewRatings;
  try {
    previewRatings =
        await (previewRatingsLoader?.call() ??
            _loadPreviewRatings(
              db: db!,
              isRated: isRated,
              player1Uid: player1Uid,
              player2Uid: player2Uid,
              outcomeForPlayer1: outcomeForPlayer1,
              putts: putts,
              avgDistanceMeters: avgDistanceMeters,
            ));
  } on Object {
    previewRatings = null;
  }

  return CompeteMatchResultData(
    gameLabel: gameLabel,
    isRated: isRated,
    isDraw: isDraw,
    winnerName: winnerName,
    isFinalized: false,
    distanceIndex: distanceIndex,
    gameMode: gameMode,
    player1: CompeteMatchPlayerResult(
      uid: player1Uid,
      displayName: player1Name,
      score: player1Score,
      isWinner: winnerKey == 'player1',
      ratingChange: previewRatings?.player1,
      distanceIndex: distanceIndex,
    ),
    player2: CompeteMatchPlayerResult(
      uid: player2Uid,
      displayName: player2Name,
      score: player2Score,
      isWinner: winnerKey == 'player2',
      ratingChange: previewRatings?.player2,
      distanceIndex: distanceIndex,
    ),
  );
}

Future<CompeteMatchResultAction?> openCompeteMatchResultScreen({
  required BuildContext context,
  required DatabaseReference matchRef,
  CompeteMatchResultData? fallbackResult,
}) async {
  final CompeteMatchResultData? result =
      await CompeteMatchResultData.loadFromMatchRef(matchRef: matchRef);
  final CompeteMatchResultData? resolvedResult = result ?? fallbackResult;
  if (!context.mounted || resolvedResult == null) {
    return null;
  }

  return showCompeteMatchResultDialog(context: context, result: resolvedResult);
}

Future<CompeteMatchResultAction?> showCompeteMatchResultDialog({
  required BuildContext context,
  required CompeteMatchResultData result,
  Future<CompeteMatchResultData?> Function()? onCompleteMatch,
}) {
  return showGeneralDialog<CompeteMatchResultAction>(
    context: context,
    barrierDismissible: false,
    barrierLabel: 'Match result',
    barrierColor: context.appColors.background.withValues(alpha: 0.04),
    transitionDuration: const Duration(milliseconds: 180),
    pageBuilder: (BuildContext dialogContext, _, _) {
      return Material(
        type: MaterialType.transparency,
        child: Stack(
          children: [
            Positioned.fill(
              child: ClipRect(
                child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
                  child: ColoredBox(
                    color: dialogContext.appColors.background.withValues(
                      alpha: 0.28,
                    ),
                  ),
                ),
              ),
            ),
            Center(
              child: CompeteMatchResultScreen(
                initialResult: result,
                onCompleteMatch: onCompleteMatch,
              ),
            ),
          ],
        ),
      );
    },
    transitionBuilder:
        (
          BuildContext dialogContext,
          Animation<double> animation,
          Animation<double> secondaryAnimation,
          Widget child,
        ) {
          final CurvedAnimation curved = CurvedAnimation(
            parent: animation,
            curve: Curves.easeOutCubic,
            reverseCurve: Curves.easeInCubic,
          );

          return FadeTransition(
            opacity: curved,
            child: ScaleTransition(
              scale: Tween<double>(begin: 0.96, end: 1).animate(curved),
              child: child,
            ),
          );
        },
  );
}

Future<CompeteMatchPreviewRatings?> _loadPreviewRatings({
  required DatabaseReference db,
  required bool isRated,
  required String player1Uid,
  required String player2Uid,
  required MatchOutcome outcomeForPlayer1,
  required int putts,
  required double avgDistanceMeters,
}) async {
  if (!isRated ||
      !CompeteMatchPlayerResult.isRealPlayerUid(player1Uid) ||
      !CompeteMatchPlayerResult.isRealPlayerUid(player2Uid)) {
    return null;
  }

  final DataSnapshot player1Snapshot = await db
      .child('_competeMatches/ratings/$player1Uid')
      .get();
  final DataSnapshot player2Snapshot = await db
      .child('_competeMatches/ratings/$player2Uid')
      .get();

  final Map<dynamic, dynamic> player1Raw = player1Snapshot.value is Map
      ? Map<dynamic, dynamic>.from(player1Snapshot.value! as Map)
      : <dynamic, dynamic>{};
  final Map<dynamic, dynamic> player2Raw = player2Snapshot.value is Map
      ? Map<dynamic, dynamic>.from(player2Snapshot.value! as Map)
      : <dynamic, dynamic>{};

  final PlayerRating player1 = player1Raw.isNotEmpty
      ? PlayerRating.fromJson(player1Uid, player1Raw)
      : _defaultPlayerRating(player1Uid);
  final PlayerRating player2 = player2Raw.isNotEmpty
      ? PlayerRating.fromJson(player2Uid, player2Raw)
      : _defaultPlayerRating(player2Uid);

  final RatingUpdateResult result = PlayerRatingEngine.computeRatingUpdate(
    ratingA: player1.rating,
    ratingB: player2.rating,
    ratedMatchesPlayedA: player1.ratedMatchesPlayed,
    ratedMatchesPlayedB: player2.ratedMatchesPlayed,
    outcomeForA: outcomeForPlayer1,
    putts: putts,
    avgDistanceMeters: avgDistanceMeters,
  );

  return CompeteMatchPreviewRatings(
    player1: CompeteMatchPlayerRatingChange(
      oldRating: result.ratingAOld,
      newRating: result.newRatingA,
      delta: result.newRatingA - result.ratingAOld,
    ),
    player2: CompeteMatchPlayerRatingChange(
      oldRating: result.ratingBOld,
      newRating: result.newRatingB,
      delta: result.newRatingB - result.ratingBOld,
    ),
  );
}

PlayerRating _defaultPlayerRating(String uid) {
  final DateTime now = DateTime.now();
  return PlayerRating(
    playerId: uid,
    rating: PlayerRatingConfig.initialRating,
    ratedMatchesPlayed: 0,
    provisionalConfidence: PlayerRatingEngine.computePlayerConfidence(0),
    createdAt: now,
    updatedAt: now,
  );
}

class CompeteMatchPreviewRatings {
  const CompeteMatchPreviewRatings({
    required this.player1,
    required this.player2,
  });

  final CompeteMatchPlayerRatingChange player1;
  final CompeteMatchPlayerRatingChange player2;
}

class _HeroCard extends StatelessWidget {
  const _HeroCard({required this.result});

  final CompeteMatchResultData result;

  @override
  Widget build(BuildContext context) {
    final Color accent = _matchColor(context);
    final Color foreground = context.appColors.onCtaPrimary;

    return Container(
      padding: context.appDimensions.paddingCard,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(context.appDimensions.radiusCard),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            accent,
            Color.lerp(accent, context.appColors.surface, 0.16) ?? accent,
          ],
        ),
        border: Border.all(color: accent.withValues(alpha: 0.82)),
      ),
      child: Column(
        children: [
          Container(
            padding: context.appDimensions.paddingMedium,
            decoration: BoxDecoration(
              color: foreground.withValues(alpha: 0.14),
              shape: BoxShape.circle,
            ),
            // Crossed swords whatever game was played: a compete match is a
            // head-to-head, and that is what the icon should say - the game it
            // was played with is already named beside it.
            child: SvgPicture.asset(
              AppIcons.match,
              width: 28,
              height: 28,
              colorFilter: ColorFilter.mode(foreground, BlendMode.srcIn),
            ),
          ),
          const VerticalGap.medium(),
          AppText.heading1(
            result.shareTitle,
            textAlign: TextAlign.center,
            color: foreground,
            fontWeight: FontWeight.bold,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          const VerticalGap.small(),
          Row(
            children: [
              Expanded(
                child: _PlayerScoreCard(
                  player: result.player1,
                  isDraw: result.isDraw,
                ),
              ),
              const HorizontalGap.small(),
              AppText.heading2('-', color: foreground.withValues(alpha: 0.72)),
              const HorizontalGap.small(),
              Expanded(
                child: _PlayerScoreCard(
                  player: result.player2,
                  isDraw: result.isDraw,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Color _matchColor(BuildContext context) {
    final GameType? gameType = gameTypeFromKey(result.shareGameKey);
    if (gameType != null) {
      return context.gameColors.colorFor(gameType);
    }
    return result.isDraw ? context.appColors.info : context.appColors.success;
  }
}

class _PlayerScoreCard extends StatelessWidget {
  const _PlayerScoreCard({required this.player, required this.isDraw});

  final CompeteMatchPlayerResult player;
  final bool isDraw;

  @override
  Widget build(BuildContext context) {
    final CompeteMatchPlayerRatingChange? rating = player.ratingChange;
    final Color cardColor = player.isWinner
        ? context.appColors.success
        : context.appColors.surface;
    final Color foregroundColor = player.isWinner
        ? context.appColors.onSuccess
        : context.appColors.textPrimary;
    final _PlayerStatusStyle statusStyle = _statusStyle(context);

    return Container(
      padding: context.appDimensions.paddingCard,
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(context.appDimensions.radiusCard),
        border: Border.all(
          color: player.isWinner
              ? context.appColors.success.withValues(alpha: 0.32)
              : context.appColors.textMuted.withValues(alpha: 0.16),
        ),
      ),
      child: Column(
        children: [
          AppText.body(
            player.displayName,
            textAlign: TextAlign.center,
            color: foregroundColor,
            fontWeight: FontWeight.bold,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          const VerticalGap.small(),
          AppText.heading1(
            '${player.score}',
            textAlign: TextAlign.center,
            color: foregroundColor,
          ),
          const VerticalGap.tiny(),
          Visibility(
            visible: statusStyle.label != null,
            maintainAnimation: true,
            maintainSize: true,
            maintainState: true,
            child: Container(
              padding: context.appDimensions.paddingMedium,
              decoration: BoxDecoration(
                color: statusStyle.background,
                borderRadius: BorderRadius.circular(999),
              ),
              child: AppText.bodySmall(
                statusStyle.label ?? 'Winner',
                fontWeight: FontWeight.bold,
                color: statusStyle.foreground,
              ),
            ),
          ),
          if (rating != null) ...[
            const VerticalGap.tiny(),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                AppText.bodySmall(
                  // Where the rating stands now, not where it stood before -
                  // the number a player quotes is the one they carry into the
                  // next match. The swing beside it says where it came from.
                  '${rating.newRating}',
                  fontWeight: FontWeight.bold,
                  color: foregroundColor,
                ),
                const HorizontalGap.tiny(),
                AppText.bodySmall(
                  _ratingDeltaLabel(rating.delta),
                  fontWeight: FontWeight.bold,
                  color: _ratingDeltaColor(context, rating.delta),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  _PlayerStatusStyle _statusStyle(BuildContext context) {
    if (isDraw) {
      return _PlayerStatusStyle(
        label: 'Tied',
        background: context.appColors.info.withValues(alpha: 0.14),
        foreground: context.appColors.info,
      );
    }
    if (player.isWinner) {
      return _PlayerStatusStyle(
        label: 'Winner',
        background: context.appColors.onSuccess,
        foreground: context.appColors.success,
      );
    }
    return const _PlayerStatusStyle(
      label: null,
      background: Colors.transparent,
      foreground: Colors.transparent,
    );
  }

  Color _ratingDeltaColor(BuildContext context, int delta) {
    if (player.isWinner) {
      return context.appColors.onSuccess;
    }
    if (delta > 0) {
      return context.appColors.success;
    }
    if (delta < 0) {
      return context.appColors.error;
    }
    return context.appColors.textPrimary;
  }

  String _ratingDeltaLabel(int delta) {
    if (delta == 0) {
      return '0';
    }
    return '${delta > 0 ? '+' : ''}$delta';
  }
}

class _PlayerStatusStyle {
  const _PlayerStatusStyle({
    required this.label,
    required this.background,
    required this.foreground,
  });

  final String? label;
  final Color background;
  final Color foreground;
}
