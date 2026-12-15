import 'package:dgputt/models/match_rating_audit.dart';
import 'package:dgputt/services/compete/compete_match_service.dart';
import 'package:dgputt/services/compete/match_challenge_service.dart';
import 'package:dgputt/services/compete/rating/player_rating_engine.dart';
import 'package:dgputt/services/compete/rating/player_rating_service.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';

typedef StandaloneMatchPersistCurrentState =
    Future<bool> Function({
      String? standaloneStatusOverride,
      bool syncLocalState,
    });

typedef StandaloneMatchBuildRoundSaveUpdates =
    Future<Map<String, Object?>> Function({
      required Map<dynamic, dynamic> raw,
      required String matchId,
      required DateTime playedAt,
    });

typedef StandaloneMatchBuildRatingRequest =
    Future<StandaloneMatchRatingRequest?> Function({
      required Map<dynamic, dynamic> raw,
      required String matchId,
    });

typedef StandaloneMatchBuildIndexData =
    StandaloneMatchFinalizationIndexData Function({
      required Map<dynamic, dynamic> raw,
      required MatchRatingAudit? audit,
    });

typedef StandaloneMatchBuildCompletionUpdates =
    Map<String, Object?> Function({
      required Map<dynamic, dynamic> raw,
      required StandaloneMatchFinalizationIndexData indexData,
      required MatchRatingAudit? audit,
    });

typedef StandaloneMatchHasDefinedTerminalOutcome =
    bool Function({Map<dynamic, dynamic>? raw});

typedef StandaloneMatchRoundsSavedForAllPlayers =
    bool Function(Map<dynamic, dynamic> raw);

typedef StandaloneMatchResolveChallengeId =
    String Function(Map<dynamic, dynamic> raw);

class StandaloneMatchRatingRequest {
  const StandaloneMatchRatingRequest({
    required this.playerAId,
    required this.playerBId,
    required this.outcomeForA,
    required this.putts,
    required this.avgDistanceMeters,
  });

  final String playerAId;
  final String playerBId;
  final MatchOutcome outcomeForA;
  final int putts;
  final double avgDistanceMeters;
}

class StandaloneMatchFinalizationIndexData {
  const StandaloneMatchFinalizationIndexData({
    required this.type,
    required this.challengerUid,
    required this.challengerName,
    required this.opponentUid,
    required this.opponentName,
    required this.started,
    required this.finished,
    this.player1Score,
    this.player2Score,
    this.winnerName,
    this.distanceIndex,
    this.player1DistanceIndex,
    this.player2DistanceIndex,
    this.rated,
    this.handicap,
  });

  final String type;
  final String challengerUid;
  final String challengerName;
  final String opponentUid;
  final String opponentName;
  final bool started;
  final bool finished;
  final int? player1Score;
  final int? player2Score;
  final String? winnerName;
  final int? distanceIndex;
  final int? player1DistanceIndex;
  final int? player2DistanceIndex;
  final bool? rated;
  final bool? handicap;
}

class StandaloneMatchFinalizationDelegate {
  const StandaloneMatchFinalizationDelegate({
    required this.persistCurrentState,
    required this.buildRoundSaveUpdates,
    required this.buildRatingRequest,
    required this.buildIndexData,
    required this.buildCompletionUpdates,
    required this.hasDefinedTerminalOutcome,
    required this.roundsSavedForAllPlayers,
    required this.resolveChallengeId,
  });

  final StandaloneMatchPersistCurrentState persistCurrentState;
  final StandaloneMatchBuildRoundSaveUpdates buildRoundSaveUpdates;
  final StandaloneMatchBuildRatingRequest buildRatingRequest;
  final StandaloneMatchBuildIndexData buildIndexData;
  final StandaloneMatchBuildCompletionUpdates buildCompletionUpdates;
  final StandaloneMatchHasDefinedTerminalOutcome hasDefinedTerminalOutcome;
  final StandaloneMatchRoundsSavedForAllPlayers roundsSavedForAllPlayers;
  final StandaloneMatchResolveChallengeId resolveChallengeId;
}

enum _StandaloneFinalizationClaimResult { claimed, completed, waiting }

class StandaloneMatchFinalizer {
  StandaloneMatchFinalizer({
    required this.db,
    required this.matchRef,
    required this.delegate,
  });

  static const Duration _finalizationClaimTtl = Duration(seconds: 15);
  static const Duration _finalizationWaitTimeout = Duration(seconds: 18);
  static const Duration _finalizationPollInterval = Duration(milliseconds: 300);

  final DatabaseReference db;
  final DatabaseReference matchRef;
  final StandaloneMatchFinalizationDelegate delegate;

  Future<Map<dynamic, dynamic>> loadMatchRaw() async {
    final DataSnapshot snapshot = await matchRef.get();
    if (snapshot.value is! Map) {
      return <dynamic, dynamic>{};
    }
    return Map<dynamic, dynamic>.from(snapshot.value! as Map);
  }

  String matchId({Map<dynamic, dynamic>? raw}) {
    final String rawId = raw?['id']?.toString() ?? '';
    if (rawId.isNotEmpty) {
      return rawId;
    }
    return matchRef.key ?? '';
  }

  String finalizationStatus(Map<dynamic, dynamic> raw) {
    if (raw['finalization'] is! Map) {
      return '';
    }
    return (((raw['finalization'] as Map)['status']) ?? '').toString();
  }

  bool hasRatingSummary(Map<dynamic, dynamic> raw) {
    final Map<dynamic, dynamic> ratingSummary = raw['ratingSummary'] is Map
        ? Map<dynamic, dynamic>.from(raw['ratingSummary'] as Map)
        : <dynamic, dynamic>{};
    return ratingSummary['player1'] is Map && ratingSummary['player2'] is Map;
  }

  bool hasDefinedTerminalOutcome({Map<dynamic, dynamic>? raw}) {
    return delegate.hasDefinedTerminalOutcome(raw: raw);
  }

  bool finalizationComplete(Map<dynamic, dynamic> raw) {
    final bool ratingComplete = raw['rated'] != true || hasRatingSummary(raw);
    return raw['finished'] == true &&
        delegate.roundsSavedForAllPlayers(raw) &&
        ratingComplete;
  }

  Future<Map<dynamic, dynamic>?> ensureFinalized({
    required bool persistCurrentState,
  }) async {
    final String resolvedMatchId = matchId();
    if (resolvedMatchId.isEmpty) {
      return loadResolvedRaw();
    }

    final Map<dynamic, dynamic> initialRaw = await loadMatchRaw();
    if (finalizationComplete(initialRaw) ||
        finalizationStatus(initialRaw) == 'completed') {
      return loadOrRepairResolvedRaw(raw: initialRaw);
    }
    if (!hasDefinedTerminalOutcome(raw: initialRaw)) {
      return null;
    }

    for (int attempt = 0; attempt < 3; attempt++) {
      final _StandaloneFinalizationClaimResult claim = await _claimFinalization(
        matchId: resolvedMatchId,
      );
      switch (claim) {
        case _StandaloneFinalizationClaimResult.claimed:
          if (persistCurrentState) {
            final bool persisted = await delegate.persistCurrentState(
              standaloneStatusOverride: 'active',
              syncLocalState: false,
            );
            if (!persisted) {
              await _markFinalizationFailed(
                error: 'Unable to sync the latest match state.',
              );
              throw StateError('Unable to sync the latest match state.');
            }
          }
          final Map<dynamic, dynamic> latestRaw = await loadMatchRaw();
          if (!hasDefinedTerminalOutcome(raw: latestRaw)) {
            await _markFinalizationFailed(
              error: 'Match is no longer complete.',
            );
            return null;
          }
          return _completeFinalization(matchId: resolvedMatchId);
        case _StandaloneFinalizationClaimResult.completed:
          return loadOrRepairResolvedRaw(raw: await loadMatchRaw());
        case _StandaloneFinalizationClaimResult.waiting:
          final Map<dynamic, dynamic>? waitedRaw =
              await _waitForFinalizationRaw();
          if (waitedRaw != null) {
            return waitedRaw;
          }
          break;
      }
    }

    return loadOrRepairResolvedRaw(raw: await loadMatchRaw());
  }

  Future<Map<dynamic, dynamic>?> loadResolvedRaw({
    Map<dynamic, dynamic>? fallbackRaw,
  }) async {
    final Map<dynamic, dynamic> raw = await loadMatchRaw();
    if (raw.isNotEmpty) {
      return raw;
    }
    if (fallbackRaw != null && fallbackRaw.isNotEmpty) {
      return fallbackRaw;
    }
    return null;
  }

  Future<Map<dynamic, dynamic>?> loadOrRepairResolvedRaw({
    Map<dynamic, dynamic>? raw,
  }) async {
    final Map<dynamic, dynamic> resolvedRaw = raw ?? await loadMatchRaw();
    final String resolvedMatchId = matchId(raw: resolvedRaw);
    final bool needsTerminalRepair =
        resolvedRaw['finished'] != true ||
        (resolvedRaw['status'] ?? '').toString() != 'finished';

    if (needsTerminalRepair && resolvedMatchId.isNotEmpty) {
      return _completeFinalization(matchId: resolvedMatchId);
    }

    return loadResolvedRaw(fallbackRaw: resolvedRaw);
  }

  Future<_StandaloneFinalizationClaimResult> _claimFinalization({
    required String matchId,
  }) async {
    if (matchId.isEmpty) {
      return _StandaloneFinalizationClaimResult.waiting;
    }

    final String currentUid = FirebaseAuth.instance.currentUser?.uid ?? '';
    if (currentUid.isEmpty) {
      return _StandaloneFinalizationClaimResult.waiting;
    }

    final int nowMs = await _serverNowMs();
    final TransactionResult tx = await matchRef
        .child('finalization')
        .runTransaction((value) {
          final Map<dynamic, dynamic> raw = value is Map
              ? Map<dynamic, dynamic>.from(value)
              : <dynamic, dynamic>{};
          final String status = (raw['status'] ?? '').toString();
          if (status == 'completed') {
            return Transaction.abort();
          }
          if (status == 'in_progress') {
            final String claimedBy = (raw['claimedBy'] ?? '').toString();
            final int claimedAtMs = (raw['claimedAtMs'] as num?)?.toInt() ?? 0;
            final bool isStale =
                nowMs - claimedAtMs > _finalizationClaimTtl.inMilliseconds;
            if (!isStale && claimedBy != currentUid) {
              return Transaction.abort();
            }
          }
          return Transaction.success(<String, Object?>{
            'status': 'in_progress',
            'matchId': matchId,
            'claimedBy': currentUid,
            'claimedAtMs': nowMs,
          });
        }, applyLocally: false);
    if (tx.committed) {
      return _StandaloneFinalizationClaimResult.claimed;
    }

    final Map<dynamic, dynamic> raw = await loadMatchRaw();
    if (finalizationComplete(raw) || finalizationStatus(raw) == 'completed') {
      return _StandaloneFinalizationClaimResult.completed;
    }
    return _StandaloneFinalizationClaimResult.waiting;
  }

  Future<Map<dynamic, dynamic>?> _waitForFinalizationRaw() async {
    final DateTime deadline = DateTime.now().add(_finalizationWaitTimeout);
    while (DateTime.now().isBefore(deadline)) {
      final Map<dynamic, dynamic> raw = await loadMatchRaw();
      if (finalizationComplete(raw) || finalizationStatus(raw) == 'completed') {
        return loadOrRepairResolvedRaw(raw: raw);
      }
      if (finalizationStatus(raw) == 'failed') {
        return null;
      }
      await Future<void>.delayed(_finalizationPollInterval);
    }
    return null;
  }

  Future<Map<dynamic, dynamic>?> _completeFinalization({
    required String matchId,
  }) async {
    final String currentUid = FirebaseAuth.instance.currentUser?.uid ?? '';
    final Map<dynamic, dynamic> raw = await loadMatchRaw();
    if (!hasDefinedTerminalOutcome(raw: raw)) {
      await _markFinalizationFailed(error: 'Match is no longer complete.');
      return null;
    }
    final Map<dynamic, dynamic> finalization = raw['finalization'] is Map
        ? Map<dynamic, dynamic>.from(raw['finalization'] as Map)
        : <dynamic, dynamic>{};
    final int claimedAtMs =
        (finalization['claimedAtMs'] as num?)?.toInt() ?? await _serverNowMs();
    final DateTime playedAt = DateTime.fromMillisecondsSinceEpoch(claimedAtMs);

    try {
      final Map<String, Object?> roundSaveUpdates = await delegate
          .buildRoundSaveUpdates(
            raw: raw,
            matchId: matchId,
            playedAt: playedAt,
          );
      if (roundSaveUpdates.isNotEmpty) {
        await db.update(roundSaveUpdates);
      }

      final MatchRatingAudit? audit = await _applyRatingIfNeeded(
        raw: await loadMatchRaw(),
        matchId: matchId,
      );

      final Map<dynamic, dynamic> latestRaw = await loadMatchRaw();
      final StandaloneMatchFinalizationIndexData indexData = delegate
          .buildIndexData(raw: latestRaw, audit: audit);
      final String challengeId = delegate.resolveChallengeId(latestRaw);

      final Map<String, Object?> updates = <String, Object?>{
        '${matchRef.path}/finalization/status': 'completed',
        '${matchRef.path}/finalization/completedAt': ServerValue.timestamp,
        '${matchRef.path}/finalization/completedBy': currentUid,
        '${matchRef.path}/finalization/failedAt': null,
        '${matchRef.path}/finalization/failedBy': null,
        '${matchRef.path}/finalization/error': null,
        ...delegate.buildCompletionUpdates(
          raw: latestRaw,
          indexData: indexData,
          audit: audit,
        ),
        ...CompeteMatchService.buildUpsertMatchesDataUpdates(
          matchId: matchId,
          challengeId: challengeId,
          type: indexData.type,
          status: 'finished',
          challengerUid: indexData.challengerUid,
          challengerName: indexData.challengerName,
          opponentUid: indexData.opponentUid,
          opponentName: indexData.opponentName,
          started: indexData.started,
          finished: indexData.finished,
          player1Score: indexData.player1Score,
          player2Score: indexData.player2Score,
          winnerName: indexData.winnerName,
          distanceIndex: indexData.distanceIndex,
          player1DistanceIndex: indexData.player1DistanceIndex,
          player2DistanceIndex: indexData.player2DistanceIndex,
          rated: indexData.rated,
          handicap: indexData.handicap,
          challengerRatingOld: audit?.ratingAOld,
          challengerRatingNew: audit?.ratingANew,
          challengerRatingDelta: audit == null
              ? null
              : audit.ratingANew - audit.ratingAOld,
          opponentRatingOld: audit?.ratingBOld,
          opponentRatingNew: audit?.ratingBNew,
          opponentRatingDelta: audit == null
              ? null
              : audit.ratingBNew - audit.ratingBOld,
        ),
      };
      if (audit != null) {
        updates['${matchRef.path}/ratingSummary'] = _ratingSummaryMap(audit);
      }
      if (challengeId.isNotEmpty) {
        updates['_matchChallenges/$challengeId'] = null;
      }
      updates.addAll(
        MatchChallengeService.buildRemoveOpenChallengeUpdates(
          challengerUid: indexData.challengerUid,
          opponentUid: indexData.opponentUid,
        ),
      );

      await db.update(updates);
      return await loadResolvedRaw(fallbackRaw: await loadMatchRaw());
    } catch (error) {
      await _markFinalizationFailed(
        error: error.toString(),
        failedBy: currentUid,
      );
      rethrow;
    }
  }

  Future<void> _markFinalizationFailed({
    required String error,
    String? failedBy,
  }) async {
    await matchRef.child('finalization').update({
      'status': 'failed',
      'failedAt': ServerValue.timestamp,
      'failedBy': failedBy ?? FirebaseAuth.instance.currentUser?.uid ?? '',
      'error': error,
    });
  }

  Future<MatchRatingAudit?> _applyRatingIfNeeded({
    required Map<dynamic, dynamic> raw,
    required String matchId,
  }) async {
    final StandaloneMatchRatingRequest? request = await delegate
        .buildRatingRequest(raw: raw, matchId: matchId);
    if (request == null) {
      return null;
    }

    final MatchRatingAudit? audit = await PlayerRatingService.applyRatingUpdate(
      db: db,
      matchId: matchId,
      playerAId: request.playerAId,
      playerBId: request.playerBId,
      outcomeForA: request.outcomeForA,
      putts: request.putts,
      avgDistanceMeters: request.avgDistanceMeters,
    );
    if (audit == null) {
      throw StateError(
        'Rated match finalization did not produce a rating audit.',
      );
    }
    return audit;
  }

  Future<int> _serverNowMs() async {
    try {
      final DataSnapshot snapshot = await db
          .child('.info/serverTimeOffset')
          .get();
      final int offsetMs = (snapshot.value as num?)?.toInt() ?? 0;
      return DateTime.now().millisecondsSinceEpoch + offsetMs;
    } catch (_) {
      return DateTime.now().millisecondsSinceEpoch;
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
