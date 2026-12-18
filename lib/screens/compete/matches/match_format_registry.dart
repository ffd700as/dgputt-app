import 'package:dgputt/models/cornhole_models.dart';
import 'package:dgputt/models/game.dart';
import 'package:dgputt/screens/compete/matches/jyly_match_screen.dart';
import 'package:dgputt/screens/compete/matches/sevens_match_screen.dart';
import 'package:dgputt/screens/league/views/event/cornhole/cornhole_register_score.dart';
import 'package:dgputt/services/compete/compete_match_service.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:material_ui/material_ui.dart';

class MatchFormatRegistry {
  const MatchFormatRegistry._();

  static const String cornhole = 'cornhole';
  static const String jyly = 'jyly';
  static const String jylyLong = 'jylylong';
  static const String sevens = 'sevens';
  static const List<String> standardHandicapSetupLabels = <String>[
    'Standard',
    'Handicap',
  ];
  static const List<String> jylySetupModeLabels = <String>[
    'Normal',
    'Long',
    'Handicap',
  ];

  static const String standardHandicapInfoText =
      'Each player putts from their own distance. Handicap matches are always unrated.';
  static const String jylyHandicapInfoText =
      'Handicap Jyly lets each player use a custom max distance. Handicap matches are always unrated.';
  static const String cornholeRatingInfoText =
      'A rated match will affect your cornhole match rating.\n\n'
      'Choose Unrated if you want to play without affecting your rating.';
  static const String sevensRatingInfoText =
      'A rated match will affect your Sevens rating.\n\n'
      'Choose Unrated to play without affecting your rating.';
  static const String jylyRatingInfoText =
      'A rated match affects only your Jyly match rating.\n\n'
      'Saved putting rounds from matches are always unrated for live JYLY rating.';

  static const String aboutGameFormatsText =
      'Cornhole: Two putts per set. One hit - one point, two hits - three points. '
      'First to 11 points wins, no ties.\n\n'
      'Sevens: Take turns putting until one player reaches 7 points. '
      'A hit adds a point to the board, miss and collect all points on the board.\n\n'
      'JYLY: Head-to-head playing the JYLY for the highest score. '
      'Normal and Long modes are available.';

  static final List<MatchFormatDefinition> all = <MatchFormatDefinition>[
    const MatchFormatDefinition(
      type: cornhole,
      title: 'Cornhole',
      subtitle: 'Single match',
      short: 'cornhole-match',
      icon: Icons.sports_esports,
      time: 2,
      canCreate: true,
      supportsDistanceLabel: true,
      supportsHandicapDistanceSummary: true,
      ratingInfoText: cornholeRatingInfoText,
      handicapInfoText: standardHandicapInfoText,
      challengeExtraDataBuilder: _buildCornholeChallengeExtraData,
      activeMatchBuilder: _buildCornholeMatch,
    ),
    const MatchFormatDefinition(
      type: jyly,
      title: 'Jyly',
      createTitle: 'JYLY',
      subtitle: 'Head-to-head Jyly',
      short: 'jyly-match',
      icon: Icons.diamond,
      time: 3,
      canCreate: true,
      supportsDistanceLabel: true,
      supportsHandicapDistanceSummary: true,
      ratingInfoText: jylyRatingInfoText,
      handicapInfoText: jylyHandicapInfoText,
      challengeExtraDataBuilder: _buildJylyChallengeExtraData,
      activeMatchBuilder: _buildJylyMatch,
    ),
    const MatchFormatDefinition(
      type: jylyLong,
      title: 'Jyly Long',
      subtitle: 'Head-to-head Jyly Long',
      short: 'jyly-long-match',
      icon: Icons.diamond,
      time: 3,
      supportsHandicapDistanceSummary: true,
      ratingInfoText: jylyRatingInfoText,
      handicapInfoText: jylyHandicapInfoText,
      challengeExtraDataBuilder: _buildJylyChallengeExtraData,
      activeMatchBuilder: _buildJylyMatch,
    ),
    const MatchFormatDefinition(
      type: sevens,
      title: 'Sevens',
      subtitle: 'Head-to-head Sevens',
      short: 'sevens-match',
      icon: Icons.filter_7,
      time: 2,
      canCreate: true,
      lowerScoreWins: true,
      supportsDistanceLabel: true,
      supportsHandicapDistanceSummary: true,
      ratingInfoText: sevensRatingInfoText,
      handicapInfoText: standardHandicapInfoText,
      challengeExtraDataBuilder: _buildSevensChallengeExtraData,
      activeMatchBuilder: _buildSevensMatch,
    ),
  ];

  static List<MatchFormatDefinition> get creatableFormats =>
      all.where((format) => format.canCreate).toList(growable: false);

  static List<Game> get createGames => creatableFormats
      .map((format) => format.toCreateGame())
      .toList(growable: false);

  static MatchFormatDefinition? byType(String type) {
    for (final MatchFormatDefinition format in all) {
      if (format.type == type) return format;
    }
    return null;
  }

  /// Whether the *lower* score wins the format named by [typeOrLabel].
  ///
  /// Sevens is a race to avoid points: reaching the losing score ends the match
  /// and hands it to the other player, so its scoreline reads backwards from
  /// every other format. Anything that compares two compete scores has to ask
  /// this first - a straight `a > b` is wrong once sevens is in the mix.
  ///
  /// Answered from [all] rather than by testing for sevens by name, so the
  /// flag on the format definition stays the one place the direction is
  /// stated and a renamed format cannot silently flip a winner.
  static bool lowerScoreWinsFor(String typeOrLabel) =>
      byTypeOrLabel(typeOrLabel)?.lowerScoreWins ?? false;

  /// The format named by a stored match type (`jylylong`) or by a display
  /// label ("Jyly Long"). Matched without case or spacing, since a match
  /// reloaded from the database is identified by one and a match still on
  /// screen by the other.
  static MatchFormatDefinition? byTypeOrLabel(String typeOrLabel) {
    final String normalized = _normalizeFormatName(typeOrLabel);
    if (normalized.isEmpty) return null;
    for (final MatchFormatDefinition format in all) {
      if (_normalizeFormatName(format.type) == normalized ||
          _normalizeFormatName(format.title) == normalized) {
        return format;
      }
    }
    return null;
  }

  static String _normalizeFormatName(String value) =>
      value.toLowerCase().replaceAll(' ', '');

  static String labelFor(String type) {
    return byType(type)?.title ?? type.toUpperCase();
  }

  static IconData iconFor(String type) {
    return byType(type)?.icon ?? Icons.emoji_events_outlined;
  }

  static String handicapDistanceSummary({
    required String matchType,
    required bool isHandicap,
    required String role,
    required String challengerName,
    required String opponentName,
    required int? challengerDistanceIndex,
    required int? opponentDistanceIndex,
    required String? Function(int? index) distanceLabel,
  }) {
    final MatchFormatDefinition? format = byType(matchType);
    if (!isHandicap || format?.supportsHandicapDistanceSummary != true) {
      return '';
    }

    final String? challengerDistance = distanceLabel(challengerDistanceIndex);
    final String? opponentDistance = distanceLabel(opponentDistanceIndex);
    if (challengerDistance == null || opponentDistance == null) return '';

    if (role == 'opponent') {
      return 'You: $opponentDistance • $challengerName: $challengerDistance';
    }
    return 'You: $challengerDistance • $opponentName: $opponentDistance';
  }

  static Map<String, dynamic> _buildCornholeChallengeExtraData(
    MatchChallengeSetupData setup,
  ) {
    final int sharedDistance = setup.distanceIndex ?? 0;
    final int player1Distance = setup.player1DistanceIndex ?? sharedDistance;
    final int player2Distance = setup.player2DistanceIndex ?? sharedDistance;
    return <String, dynamic>{
      if (setup.isHandicap) ...<String, dynamic>{
        'handicap': true,
        'player1DistanceIndex': player1Distance,
        'player2DistanceIndex': player2Distance,
        'distanceIndex': player1Distance,
      } else ...<String, dynamic>{'distanceIndex': sharedDistance},
      'pointsToWin': setup.pointsToWin ?? 11,
      'rated': setup.effectiveRated,
      'starterUid': setup.starterUid,
    };
  }

  static Map<String, dynamic> _buildSevensChallengeExtraData(
    MatchChallengeSetupData setup,
  ) {
    final int sharedDistance = setup.distanceIndex ?? 0;
    final int player1Distance = setup.player1DistanceIndex ?? sharedDistance;
    final int player2Distance = setup.player2DistanceIndex ?? sharedDistance;
    return <String, dynamic>{
      if (setup.isHandicap) ...<String, dynamic>{
        'handicap': true,
        'distanceIndex': player1Distance,
        'player1DistanceIndex': player1Distance,
        'player2DistanceIndex': player2Distance,
      } else ...<String, dynamic>{'distanceIndex': sharedDistance},
      'losingScore': setup.losingScore ?? 7,
      'rated': setup.effectiveRated,
      'starterUid': setup.starterUid,
    };
  }

  static Map<String, dynamic> _buildJylyChallengeExtraData(
    MatchChallengeSetupData setup,
  ) {
    final int player1Distance =
        setup.player1DistanceIndex ?? setup.distanceIndex ?? 0;
    final int player2Distance =
        setup.player2DistanceIndex ?? setup.distanceIndex ?? 0;
    return <String, dynamic>{
      if (setup.gameMode != null) 'gameMode': setup.gameMode,
      'rated': setup.effectiveRated,
      'starterUid': setup.starterUid,
      if (setup.isHandicap) ...<String, dynamic>{
        'handicap': true,
        'distanceIndex': player1Distance,
        'player1DistanceIndex': player1Distance,
        'player2DistanceIndex': player2Distance,
      },
    };
  }

  static Widget _buildCornholeMatch(MatchFormatRouteContext context) {
    final Map<dynamic, dynamic> raw = context.raw;
    raw['id'] ??= context.matchId;
    raw['shortId'] ??= context.matchId;
    final bool isHandicap = raw['handicap'] == true;
    final int sharedIdx =
        CompeteMatchService.intFromRaw(raw['distanceIndex']) ?? 0;

    return CornholeRegisterScore(
      match: CornholeMatch.fromJson(raw),
      roundIndex: 0,
      standaloneMode: true,
      standaloneMatchRef: context.matchRef,
      standaloneChallengeId: context.challengeId,
      standaloneDistanceIndex: sharedIdx,
      standalonePointsToWin:
          CompeteMatchService.intFromRaw(raw['pointsToWin']) ?? 11,
      standaloneHandicap: isHandicap,
      standalonePlayer1DistanceIndex:
          CompeteMatchService.intFromRaw(raw['player1DistanceIndex']) ??
          sharedIdx,
      standalonePlayer2DistanceIndex:
          CompeteMatchService.intFromRaw(raw['player2DistanceIndex']) ??
          sharedIdx,
    );
  }

  static Widget _buildSevensMatch(MatchFormatRouteContext context) {
    final Map<dynamic, dynamic> raw = context.raw;
    final bool isHandicap = raw['handicap'] == true;
    final int sharedIdx =
        CompeteMatchService.intFromRaw(raw['distanceIndex']) ?? 0;

    return SevensMatchScreen(
      existingMatchId: context.matchId,
      existingChallengeId: context.challengeId,
      standaloneDistanceIndex: sharedIdx,
      standaloneHandicap: isHandicap,
      standalonePlayer1DistanceIndex:
          CompeteMatchService.intFromRaw(raw['player1DistanceIndex']) ??
          sharedIdx,
      standalonePlayer2DistanceIndex:
          CompeteMatchService.intFromRaw(raw['player2DistanceIndex']) ??
          sharedIdx,
    );
  }

  static Widget _buildJylyMatch(MatchFormatRouteContext context) {
    return JylyMatchScreen(
      existingMatchId: context.matchId,
      existingChallengeId: context.challengeId,
    );
  }
}

class MatchFormatDefinition {
  const MatchFormatDefinition({
    required this.type,
    required this.title,
    required this.subtitle,
    required this.short,
    required this.icon,
    required this.time,
    required this.activeMatchBuilder,
    required this.challengeExtraDataBuilder,
    this.createTitle,
    this.canCreate = false,
    this.ratingInfoText,
    this.handicapInfoText,
    this.lowerScoreWins = false,
    this.supportsDistanceLabel = false,
    this.supportsHandicapDistanceSummary = false,
  });

  final String type;
  final String title;
  final String? createTitle;
  final String subtitle;
  final String short;
  final IconData icon;
  final int time;

  /// Whether a player can start this format from the new-match screen. Jyly
  /// Long is not its own choice there - it's a mode of Jyly.
  final bool canCreate;
  final String? ratingInfoText;
  final String? handicapInfoText;
  final bool lowerScoreWins;
  final bool supportsDistanceLabel;
  final bool supportsHandicapDistanceSummary;
  final Map<String, dynamic> Function(MatchChallengeSetupData setup)
  challengeExtraDataBuilder;
  final Widget Function(MatchFormatRouteContext context) activeMatchBuilder;

  /// This format as a tile for the new-match format picker.
  ///
  /// [Game.game] is the screen a putting drill opens on tap; a match format has
  /// no such screen, because picking one here selects it rather than opening it
  /// - the match is started by the new-match screen once the opponent and
  /// settings are set too.
  Game toCreateGame() {
    return Game(
      title: createTitle ?? title,
      subtitle: subtitle,
      dbString: type,
      short: short,
      description: const <String>[],
      putters: '2',
      icon: icon,
      time: time,
      game: const SizedBox.shrink(),
      free: false,
    );
  }

  Widget buildActiveMatchPage(MatchFormatRouteContext context) {
    return activeMatchBuilder(context);
  }

  Map<String, dynamic> buildChallengeExtraData(MatchChallengeSetupData setup) {
    return challengeExtraDataBuilder(setup);
  }
}

class MatchChallengeSetupData {
  const MatchChallengeSetupData({
    required this.isHandicap,
    required this.isRated,
    required this.starterUid,
    this.distanceIndex,
    this.player1DistanceIndex,
    this.player2DistanceIndex,
    this.pointsToWin,
    this.losingScore,
    this.gameMode,
  });

  final bool isHandicap;
  final bool isRated;
  final String starterUid;
  final int? distanceIndex;
  final int? player1DistanceIndex;
  final int? player2DistanceIndex;
  final int? pointsToWin;
  final int? losingScore;
  final String? gameMode;

  bool get effectiveRated => isHandicap ? false : isRated;
}

class MatchFormatRouteContext {
  const MatchFormatRouteContext({
    required this.db,
    required this.matchId,
    required this.challengeId,
    required this.raw,
  });

  final DatabaseReference db;
  final String matchId;
  final String challengeId;
  final Map<dynamic, dynamic> raw;

  DatabaseReference get matchRef => CompeteMatchService.matchRef(db, matchId);
}
