import 'dart:math' as math;

import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/models/cornhole_models.dart';
import 'package:dgputt/screens/compete/matches/match_format_registry.dart';
import 'package:dgputt/screens/compete/matches/match_guest_setup.dart';
import 'package:dgputt/screens/compete/matches/widgets/match_start_failure.dart';
import 'package:dgputt/screens/league/views/event/cornhole/cornhole_register_score.dart';
import 'package:dgputt/services/compete/compete_match_service.dart';
import 'package:dgputt/services/compete/match_distances.dart';
import 'package:dgputt/services/compete/match_setup_service.dart';
import 'package:dgputt/services/compete/standalone_match_creator.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/material.dart';

/// Creates a guest cornhole match and hands straight over to the scorecard.
///
/// It carries no setup of its own: format, settings and opponent are all chosen
/// on the new-match screen, which is the only way in. What is left is the step
/// between - create the match, then replace this route with the scorecard - and
/// the spinner over it.
class CornholeMatchScreen extends StatefulWidget {
  const CornholeMatchScreen({super.key, required this.guestSetup});

  /// The guest opponent and distances chosen on the new-match screen.
  final MatchGuestSetup guestSetup;

  @override
  State<CornholeMatchScreen> createState() => _CornholeMatchScreenState();
}

class _CornholeMatchScreenState extends State<CornholeMatchScreen> {
  static const int _pointsToWin = 11;

  final DatabaseReference _db = FirebaseDatabase.instance.ref();

  @override
  void initState() {
    super.initState();
    _start();
  }

  int get _player1DistanceIndex =>
      widget.guestSetup.player1DistanceIndex ??
      widget.guestSetup.distanceIndex ??
      MatchDistances.defaultIndex;

  int get _player2DistanceIndex =>
      widget.guestSetup.player2DistanceIndex ??
      widget.guestSetup.distanceIndex ??
      MatchDistances.defaultIndex;

  Future<void> _start() async {
    try {
      final CurrentMatchPlayer? player =
          await MatchSetupService.resolveCurrentPlayer(
            db: _db,
            currentUser: FirebaseAuth.instance.currentUser,
          );
      if (player == null) throw StateError('No signed-in player');

      final String guestName = widget.guestSetup.guestName.trim();
      final String guestUid = MatchGuestSetup.uidFor(guestName);
      // Decided here rather than left to the creator, because the scorecard is
      // handed the match object directly and has to be told who starts.
      final String starterUid = math.Random().nextBool()
          ? player.uid
          : guestUid;

      final String matchId = await StandaloneMatchCreator.createActiveMatch(
        db: _db,
        type: MatchFormatRegistry.cornhole,
        challengerUid: player.uid,
        challengerName: player.name,
        opponentUid: guestUid,
        opponentName: guestName,
        isHandicap: widget.guestSetup.isHandicap,
        isRated: false,
        distanceIndex: _player1DistanceIndex,
        player1DistanceIndex: _player1DistanceIndex,
        player2DistanceIndex: _player2DistanceIndex,
        pointsToWin: _pointsToWin,
        starterUid: starterUid,
      );

      if (!mounted) return;
      _openScorecard(
        match: CornholeMatch(
          id: matchId,
          shortId: matchId,
          player1: <String, dynamic>{
            'uid': player.uid,
            'displayName': player.name,
            'sequences': <dynamic>[],
            'score': 0,
            'winner': false,
          },
          player2: <String, dynamic>{
            'uid': guestUid,
            'displayName': guestName,
            'sequences': <dynamic>[],
            'score': 0,
            'winner': false,
          },
          started: true,
          finished: false,
          suddenDeath: false,
          number: 1,
          starterUid: starterUid,
        ),
        matchId: matchId,
      );
    } catch (_) {
      if (mounted) showMatchStartFailure(context);
    }
  }

  void _openScorecard({required CornholeMatch match, required String matchId}) {
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => CornholeRegisterScore(
          match: match,
          roundIndex: 0,
          standaloneMode: true,
          standaloneMatchRef: CompeteMatchService.matchesRef(
            _db,
          ).child(matchId),
          standaloneDistanceIndex: _player1DistanceIndex,
          standalonePointsToWin: _pointsToWin,
          standaloneHandicap: widget.guestSetup.isHandicap,
          standalonePlayer1DistanceIndex: _player1DistanceIndex,
          standalonePlayer2DistanceIndex: _player2DistanceIndex,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: AppText.heading2('Cornhole match')),
      body: const Center(child: CircularProgressIndicator.adaptive()),
    );
  }
}
