// lib/services/league/Cornhole_results_service.dart
import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:provider/provider.dart';

import 'package:dgputt/models/cornhole_models.dart';
import 'package:dgputt/models/match_rating_audit.dart';
import 'package:dgputt/models/round.dart';
import 'package:dgputt/providers/setting_provider.dart';
import 'package:dgputt/services/compete/rating/player_rating_config.dart';
import 'package:dgputt/services/compete/rating/player_rating_engine.dart';
import 'package:dgputt/services/compete/rating/player_rating_service.dart';
import 'package:dgputt/services/data/save_round.dart';

/// Use this service to persist Cornhole match results as player rounds.
/// It mirrors the logic previously embedded in LeagueEventProvider.
class CornholeResultsService {
  CornholeResultsService({
    required this.eventRef,
    required this.dstIndex,
    this.logger,
  });

  final DatabaseReference eventRef;

  /// Which distance index (0..11) the Cornhole league uses for this event.
  final int dstIndex;
  final void Function(String message)? logger;

  static const String kByeUid = 'BYE';

  /// Holds the key a round is being saved under, next to the round's
  /// `finished`. Two phones saving at once then use the same key.
  static const String _savingKeyField = 'savingKey';

  static const Duration _saveTimeout = Duration(seconds: 15);

  /// Saves the specified [matches] into player rounds for [roundIndex].
  ///
  /// Only players whose uid is in [targetUids] will be written.
  /// Calls [onProgress] with 0..100 as it advances.
  ///
  /// Returns the names of players whose round or rating couldn't be saved.
  /// Saving again is safe, and only adds what is missing.
  Future<List<String>> saveRound({
    required List<CornholeMatch> matches,
    required Set<String> targetUids,
    required int roundIndex, // 0-based
    required BuildContext context,
    required void Function(double progress) onProgress,
    bool ratingEnabled = false,
  }) async {
    if (matches.isEmpty || targetUids.isEmpty) {
      onProgress(100.0);
      return const <String>[];
    }

    final Set<String> notSaved = <String>{};
    final double step = 100.0 / targetUids.length;
    double progress = 0.0;

    bool resolveWin({
      required Map<String, dynamic> me,
      required Map<String, dynamic> opp,
      required int myScore,
      required int oppScore,
    }) {
      final bool hasWinnerFlag = me['winner'] == true || me['winner'] == false;
      bool? win = hasWinnerFlag ? (me['winner'] == true) : null;

      // Backward compatibility: BYE opponent should be treated as win.
      if ((opp['uid'] as String?) == kByeUid) {
        win = true;
      }

      // Fallback to score if no winner flag was set.
      if (win == null) {
        win = myScore > oppScore;
      } else {
        final bool scoreWin = myScore > oppScore;
        final bool scoreLoss = myScore < oppScore;
        if ((scoreWin && !win) || (scoreLoss && win)) {
          logMessage(
            'winner flag (${win ? 'win' : 'loss'}) disagrees with score $myScore-$oppScore (uid=${me['uid']})',
          );
        }
      }
      return win;
    }

    // A draw saves as a round that was not won, marked so stats can tell it
    // from a loss.
    Future<void> saveSide(
      Map<String, dynamic> me,
      Map<String, dynamic> opp, {
      bool draw = false,
    }) async {
      final String? uid = me['uid'] as String?;
      if (uid == null || !targetUids.contains(uid)) {
        return;
      }

      try {
        // Skip if already finished
        final bool alreadyFinished = await _isFinished(
          eventRef.child('_players/$uid/rounds/$roundIndex'),
        );

        if (alreadyFinished) {
          logMessage('skip save (already finished) uid=$uid round=$roundIndex');
          progress += step;
          onProgress(progress.clamp(0, 100));
          return;
        }
      } catch (_) {
        // continue
      }

      // Skip dummy players based on event _players/<uid>/isDummy (bool/string/num tolerant)
      try {
        final DatabaseEvent dEv = await eventRef
            .child('_players')
            .child(uid)
            .child('isDummy')
            .once();
        final dynamic isDummyRaw = dEv.snapshot.value;
        final bool isDummy =
            isDummyRaw == true ||
            (isDummyRaw is String &&
                (isDummyRaw.trim().toLowerCase() == 'true' ||
                    isDummyRaw.trim() == '1')) ||
            (isDummyRaw is num && isDummyRaw.toInt() == 1);
        if (isDummy) {
          logMessage('skip save (dummy) uid=$uid round=$roundIndex');
          progress += step;
          onProgress(progress.clamp(0, 100));
          return;
        }
      } catch (e) {
        // If the field is missing or error occurs, proceed (treat as non-dummy)
        logMessage('dummy check error uid=$uid: $e');
      }

      // Skip BYE write
      if ((opp['uid'] as String?) == kByeUid) {
        logMessage('skip save (BYE) uid=$uid round=$roundIndex');
        progress += step;
        onProgress(progress.clamp(0, 100));
        return;
      }

      // Extract sequences: list of 0..2
      final List<int> hitsPerSequence = ((me['sequences'] as List?) ?? const [])
          .map((e) => (e as num?)?.toInt() ?? 0)
          .toList();

      final int totalSets = hitsPerSequence.length;
      if (totalSets == 0) {
        // Nothing to save
        progress += step;
        onProgress(progress.clamp(0, 100));
        return;
      }

      if (hitsPerSequence.any((h) => h < 0 || h > 2)) {
        // Corrupt data; skip this side
        progress += step;
        onProgress(progress.clamp(0, 100));
        return;
      }

      final List<int> puttsPerSequence = List<int>.filled(totalSets, 2);
      final int totalHits = hitsPerSequence.fold<int>(0, (a, b) => a + b);
      final int totalPutts = totalSets * 2;

      if (totalPutts == 0) {
        progress += step;
        onProgress(progress.clamp(0, 100));
        return;
      }

      final double percent = totalPutts == 0
          ? 0.0
          : (totalHits / totalPutts) * 100.0;

      // Stormputt-style arrays (12 distances), but we only fill the active dstIndex
      final List<int> hitsPerDst = List<int>.filled(12, 0);
      final List<int> puttsPerDst = List<int>.filled(12, 0);
      final int idx = (dstIndex >= 0 && dstIndex < 12) ? dstIndex : 0;
      hitsPerDst[idx] = totalHits;
      puttsPerDst[idx] = totalPutts;

      final int myScore = (me['score'] as int?) ?? 0;
      final int oppScore = (opp['score'] as int?) ?? 0;
      final bool win = resolveWin(
        me: me,
        opp: opp,
        myScore: myScore,
        oppScore: oppScore,
      );

      logMessage(
        'finishRound call uid=$uid round=$roundIndex sets=$totalSets hits=$totalHits putts=$totalPutts',
      );

      final Round round = Round(
        date: DateTime.now(),
        score: myScore,
        opponentScore: oppScore,
        game: 'Cornhole9',
        dst: idx.toString(),
        putts: totalPutts,
        hits: totalHits,
        misses: totalPutts - totalHits,
        percentHits: percent,
        hitsPerDst: hitsPerDst,
        puttsPerDst: puttsPerDst,
        hitsPerSequence: hitsPerSequence,
        puttsPerSequence: puttsPerSequence,
        tags: const ['Cornhole league'],
        win: win,
        uid: uid,
      );
      try {
        await _saveStats(
          round,
          roundIndex: roundIndex,
          draw: draw,
        ).timeout(_saveTimeout);
      } catch (error) {
        logMessage('round not saved uid=$uid round=$roundIndex: $error');
        notSaved.add(me['displayName']?.toString() ?? uid);
      }

      progress += step;
      onProgress(progress.clamp(0, 100));
    }

    // Resolve distance meters once - before the async loop so we don't depend
    // on BuildContext still being mounted after awaiting Firebase writes.
    final double distanceMeters = ratingEnabled
        ? _distanceMeters(context)
        : 0.0;

    // Iterate matches and save both sides
    for (final m in matches) {
      final p1 = Map<String, dynamic>.from(m.player1);
      final p2 = Map<String, dynamic>.from(m.player2);

      List<Map<String, dynamic>> membersFor(Map<String, dynamic> team) {
        final raw = team['members'];
        if (raw is! List) return const [];
        return raw
            .whereType<Map>()
            .map((m) => Map<String, dynamic>.from(m))
            .toList();
      }

      // A singles bracket lists the player as the side's only member, but
      // stores the throws on the side itself.
      List<dynamic> sequencesFor(
        Map<String, dynamic> member,
        Map<String, dynamic> team,
      ) {
        final Object? own = member['sequences'];
        if (own is List && own.isNotEmpty) return own;
        final Object? shared = team['sequences'];
        if (membersFor(team).length == 1 && shared is List) return shared;
        return const <dynamic>[];
      }

      Future<void> saveMember(
        Map<String, dynamic> member,
        Map<String, dynamic> team,
        Map<String, dynamic> opp,
      ) async {
        final Map<String, dynamic> payload = {
          'uid': member['uid'],
          'displayName': member['displayName'],
          'sequences': sequencesFor(member, team),
          'score': team['score'] ?? 0,
          'winner': team['winner'] ?? false,
        };
        await saveSide(payload, opp, draw: m.isDraw);
      }

      final p1Members = membersFor(p1);
      final p2Members = membersFor(p2);

      if (p1Members.isNotEmpty) {
        for (final member in p1Members) {
          await saveMember(member, p1, p2);
        }
      } else {
        await saveSide(p1, p2, draw: m.isDraw);
      }

      if (p2Members.isNotEmpty) {
        for (final member in p2Members) {
          await saveMember(member, p2, p1);
        }
      } else {
        await saveSide(p2, p1, draw: m.isDraw);
      }

      if (ratingEnabled) {
        try {
          await _applyRatingForMatchIfNeeded(
            match: m,
            roundIndex: roundIndex,
            targetUids: targetUids,
            distanceMeters: distanceMeters,
          ).timeout(_saveTimeout);
        } catch (error) {
          logMessage('rating not saved id=${m.id}: $error');
          notSaved.addAll(<String>[
            for (final Map<String, dynamic> side in [p1, p2])
              side['displayName']?.toString() ?? '${side['uid']}',
          ]);
        }
      }
    }

    // Ensure we report 100% at the end
    onProgress(100.0);
    return notSaved.toList();
  }

  /// Stores [round] in the player's statistics and marks it finished in the
  /// event, in one write. The rules turn down a second round under the same
  /// key, so it can't be counted twice.
  Future<void> _saveStats(
    Round round, {
    required int roundIndex,
    required bool draw,
  }) async {
    final DatabaseReference root = eventRef.root;
    final DatabaseReference eventRound = eventRef.child(
      '_players/${round.uid}/rounds/$roundIndex',
    );
    final DatabaseReference savingKey = eventRound.child(_savingKeyField);
    final String newKey = root.child('_dgputt2/${round.uid}').push().key!;
    final TransactionResult claim = await savingKey.runTransaction(
      (Object? claimed) => Transaction.success(claimed ?? newKey),
      applyLocally: false,
    );
    // Another phone may have finished between the check and the claim.
    if (await _isFinished(eventRound)) {
      await savingKey.remove();
      return;
    }

    final String key = claim.snapshot.value.toString();
    final Map<String, Object?> data = <String, Object?>{
      ...ScoreService().buildRoundData(round, DateTime.now()),
      'eventPath': eventRef.path,
      if (draw) 'draw': true,
    };
    try {
      await root.update(<String, Object?>{
        '_dgputt2/${round.uid}/$key': data,
        '_dgputt2/_rounds/$key': <String, Object?>{...data, 'user': round.uid},
        '${eventRound.path}/finished': true,
        savingKey.path: null,
      });
    } catch (_) {
      // Turned down because another phone saved it first is fine.
      if (!await _isFinished(eventRound)) rethrow;
    }
  }

  Future<bool> _isFinished(DatabaseReference eventRound) async {
    final Object? value = (await eventRound.child('finished').get()).value;
    return value == true ||
        const <String>['true', '1'].contains('$value'.trim().toLowerCase());
  }

  void logMessage(String msg) {
    if (logger != null) {
      logger!('[CornholeResultsService] $msg');
    } else if (kDebugMode) {
      // ignore: avoid_print
      print('[CornholeResultsService] $msg');
    }
  }

  Future<void> _applyRatingForMatchIfNeeded({
    required CornholeMatch match,
    required int roundIndex,
    required Set<String> targetUids,
    required double distanceMeters,
  }) async {
    final Map<String, dynamic> player1 = Map<String, dynamic>.from(
      match.player1,
    );
    final Map<String, dynamic> player2 = Map<String, dynamic>.from(
      match.player2,
    );
    if (_isTeam(player1) || _isTeam(player2)) {
      logMessage('skip rating (team match) id=${match.id}');
      return;
    }

    final String player1Uid = player1['uid']?.toString() ?? '';
    final String player2Uid = player2['uid']?.toString() ?? '';
    if (!_isRealRatingPlayer(player1Uid) || !_isRealRatingPlayer(player2Uid)) {
      logMessage('skip rating (non-real player) id=${match.id}');
      return;
    }
    if (!targetUids.contains(player1Uid) || !targetUids.contains(player2Uid)) {
      logMessage('skip rating (partial target set) id=${match.id}');
      return;
    }

    final String matchId = _ratingMatchId(match: match, roundIndex: roundIndex);
    if (matchId.isEmpty) {
      logMessage('skip rating (empty match id)');
      return;
    }

    final DatabaseReference db = eventRef.root;

    // Re-fetch match from the event path so scores are authoritative,
    // avoiding races where the in-memory match data hasn't been updated yet.
    Map<String, dynamic> freshPlayer1 = player1;
    Map<String, dynamic> freshPlayer2 = player2;
    try {
      final DataSnapshot snap = await db
          .child('${eventRef.path}/matches/$roundIndex/${match.id}')
          .get();
      if (snap.value is Map) {
        final Map<String, dynamic> raw = Map<String, dynamic>.from(
          snap.value as Map,
        );
        if (raw['player1'] is Map) {
          freshPlayer1 = Map<String, dynamic>.from(raw['player1'] as Map);
        }
        if (raw['player2'] is Map) {
          freshPlayer2 = Map<String, dynamic>.from(raw['player2'] as Map);
        }
      }
    } catch (_) {
      // Fall back to in-memory data if fetch fails.
    }

    // Guard: match must have been played (sequences present on at least one side).
    // We do NOT check freshFinished - that flag may not have propagated yet when
    // this runs, and if it IS true the match was previously stored so
    // PlayerRatingService's idempotency will skip re-applying.
    final List<dynamic> p1Seq =
        (freshPlayer1['sequences'] as List?) ?? const [];
    final List<dynamic> p2Seq =
        (freshPlayer2['sequences'] as List?) ?? const [];
    if (p1Seq.isEmpty && p2Seq.isEmpty) {
      logMessage('skip rating (no sequences played) id=${match.id}');
      return;
    }

    final int score1 = (freshPlayer1['score'] as num?)?.toInt() ?? 0;
    final int score2 = (freshPlayer2['score'] as num?)?.toInt() ?? 0;
    final MatchOutcome outcomeForPlayer1 = score1 == score2
        ? MatchOutcome.draw
        : (score1 > score2 ? MatchOutcome.win : MatchOutcome.loss);

    await db.child('_competeMatches/matches/$matchId').update({
      'id': matchId,
      'type': 'cornhole',
      'context': 'event',
      'eventId': eventRef.key ?? eventRef.path,
      'eventPath': eventRef.path,
      'roundIndex': roundIndex,
      'status': 'finished',
      'finished': true,
      'started': true,
      'rated': true,
      'player1': freshPlayer1,
      'player2': freshPlayer2,
      'player1Score': score1,
      'player2Score': score2,
      'distanceIndex': dstIndex,
      'distanceMeters': distanceMeters,
      'updatedAt': ServerValue.timestamp,
    });

    final bool ratingCorrectionNeeded =
        await _markRatingCorrectionNeededIfAppliedChanged(
          db: db,
          matchId: matchId,
          player1Uid: player1Uid,
          player2Uid: player2Uid,
          outcomeForPlayer1: outcomeForPlayer1,
          eventMatchKey: match.id,
          roundIndex: roundIndex,
        );
    if (ratingCorrectionNeeded) {
      logMessage('rating correction needed after score edit id=${match.id}');
      return;
    }

    final MatchRatingAudit? audit = await PlayerRatingService.applyRatingUpdate(
      db: db,
      matchId: matchId,
      playerAId: player1Uid,
      playerBId: player2Uid,
      outcomeForA: outcomeForPlayer1,
      putts: PlayerRatingConfig.ratingPuttsCornhole,
      avgDistanceMeters: distanceMeters,
    );
    if (audit == null) {
      return;
    }

    final Map<String, Object?> summary = _ratingSummaryMap(audit);
    final String? eventMatchKey = match.id;
    await db.update({
      '_competeMatches/matches/$matchId/ratingSummary': summary,
      '_competeMatches/matches/$matchId/ratingCorrectionNeeded': null,
      '_competeMatches/matches/$matchId/ratingCorrectionReason': null,
      if (eventMatchKey != null && eventMatchKey.isNotEmpty)
        '${eventRef.path}/matches/$roundIndex/$eventMatchKey/rated': true,
      if (eventMatchKey != null && eventMatchKey.isNotEmpty)
        '${eventRef.path}/matches/$roundIndex/$eventMatchKey/ratingCorrectionNeeded':
            null,
      if (eventMatchKey != null && eventMatchKey.isNotEmpty)
        '${eventRef.path}/matches/$roundIndex/$eventMatchKey/ratingCorrectionReason':
            null,
      if (eventMatchKey != null && eventMatchKey.isNotEmpty)
        '${eventRef.path}/matches/$roundIndex/$eventMatchKey/ratingMatchId':
            matchId,
      if (eventMatchKey != null && eventMatchKey.isNotEmpty)
        '${eventRef.path}/matches/$roundIndex/$eventMatchKey/ratingSummary':
            summary,
    });
  }

  /// Whether [side] is a team. Singles brackets also list members: only the
  /// player, with the same uid as the side.
  bool _isTeam(Map<String, dynamic> side) {
    final Object? members = side['members'];
    if (members is! List) return false;
    if (members.length != 1) return true;
    final Object? only = members.first;
    return only is! Map || only['uid'] != side['uid'];
  }

  bool _isRealRatingPlayer(String uid) =>
      uid.isNotEmpty && uid != kByeUid && !uid.startsWith('dummy_');

  Future<bool> _markRatingCorrectionNeededIfAppliedChanged({
    required DatabaseReference db,
    required String matchId,
    required String player1Uid,
    required String player2Uid,
    required MatchOutcome outcomeForPlayer1,
    required String? eventMatchKey,
    required int roundIndex,
  }) async {
    final DataSnapshot matchSnapshot = await db
        .child('_competeMatches/matches/$matchId/ratingUpdate/status')
        .get();
    if (matchSnapshot.value?.toString() != 'applied') {
      return false;
    }

    final DataSnapshot auditSnapshot = await db
        .child('_competeMatches/ratingResults/$matchId')
        .get();
    if (auditSnapshot.value is! Map) {
      return false;
    }

    final MatchRatingAudit audit = MatchRatingAudit.fromJson(
      Map<dynamic, dynamic>.from(auditSnapshot.value! as Map),
    );
    final double newActualA = _actualScoreForOutcome(outcomeForPlayer1);
    final bool samePlayers =
        audit.playerAId == player1Uid && audit.playerBId == player2Uid;
    final bool sameOutcome = (audit.actualA - newActualA).abs() < 0.001;
    if (samePlayers && sameOutcome) {
      return false;
    }

    const String reason = 'score_changed_after_rating_applied';
    await db.update({
      '_competeMatches/matches/$matchId/ratingCorrectionNeeded': true,
      '_competeMatches/matches/$matchId/ratingCorrectionReason': reason,
      '_competeMatches/matches/$matchId/ratingCorrectionDetectedAt':
          ServerValue.timestamp,
      if (eventMatchKey != null && eventMatchKey.isNotEmpty)
        '${eventRef.path}/matches/$roundIndex/$eventMatchKey/ratingCorrectionNeeded':
            true,
      if (eventMatchKey != null && eventMatchKey.isNotEmpty)
        '${eventRef.path}/matches/$roundIndex/$eventMatchKey/ratingCorrectionReason':
            reason,
      if (eventMatchKey != null && eventMatchKey.isNotEmpty)
        '${eventRef.path}/matches/$roundIndex/$eventMatchKey/ratingCorrectionDetectedAt':
            ServerValue.timestamp,
    });
    return true;
  }

  double _actualScoreForOutcome(MatchOutcome outcome) {
    switch (outcome) {
      case MatchOutcome.win:
        return 1.0;
      case MatchOutcome.loss:
        return 0.0;
      case MatchOutcome.draw:
        return 0.5;
    }
  }

  String _ratingMatchId({
    required CornholeMatch match,
    required int roundIndex,
  }) {
    final String eventId = _sanitizeFirebaseKey(eventRef.key ?? eventRef.path);
    final String rawMatchId = match.id?.toString() ?? '';
    final String matchId = _sanitizeFirebaseKey(rawMatchId);
    if (eventId.isEmpty || matchId.isEmpty) return '';
    return 'event_${eventId}_r${roundIndex}_$matchId';
  }

  String _sanitizeFirebaseKey(String value) {
    return value.replaceAll(RegExp(r'[.#$\[\]/]'), '_');
  }

  double _distanceMeters(BuildContext context) {
    try {
      final SettingsProvider settings = Provider.of<SettingsProvider>(
        context,
        listen: false,
      );
      return settings.meterDistanceForFullIndex(dstIndex);
    } catch (_) {
      return (dstIndex + 4).toDouble().clamp(4.0, 15.0);
    }
  }

  Map<String, Object?> _ratingSummaryMap(MatchRatingAudit audit) {
    return <String, Object?>{
      'player1': <String, Object?>{
        'old': audit.ratingAOld,
        'new': audit.ratingANew,
        'delta': audit.ratingANew - audit.ratingAOld,
      },
      'player2': <String, Object?>{
        'old': audit.ratingBOld,
        'new': audit.ratingBNew,
        'delta': audit.ratingBNew - audit.ratingBOld,
      },
    };
  }
}
