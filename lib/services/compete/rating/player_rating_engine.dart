import 'dart:math' as math;

import 'package:dgputt/services/compete/rating/player_rating_config.dart';

enum MatchOutcome { win, loss, draw }

class RatingUpdateResult {
  const RatingUpdateResult({
    required this.ratingAOld,
    required this.ratingBOld,
    required this.newRatingA,
    required this.newRatingB,
    required this.expectedA,
    required this.expectedB,
    required this.actualA,
    required this.actualB,
    required this.putts,
    required this.avgDistanceMeters,
    required this.puttFactor,
    required this.distanceFactor,
    required this.effectiveK,
    required this.confidenceA,
    required this.confidenceB,
    required this.rawDeltaA,
    required this.rawDeltaB,
    required this.roundedDeltaA,
    required this.roundedDeltaB,
  });

  final int ratingAOld;
  final int ratingBOld;
  final int newRatingA;
  final int newRatingB;
  final double expectedA;
  final double expectedB;
  final double actualA;
  final double actualB;
  final int putts;
  final double avgDistanceMeters;
  final double puttFactor;
  final double distanceFactor;
  final double effectiveK;
  final double confidenceA;
  final double confidenceB;
  final double rawDeltaA;
  final double rawDeltaB;
  final int roundedDeltaA;
  final int roundedDeltaB;
}

class PlayerRatingEngine {
  const PlayerRatingEngine._();

  static double computePlayerConfidence(int ratedMatchesPlayed) {
    if (ratedMatchesPlayed < 0) {
      throw ArgumentError.value(
        ratedMatchesPlayed,
        'ratedMatchesPlayed',
        'must be >= 0',
      );
    }
    return math.max(
      PlayerRatingConfig.provisionalImpactFloor,
      math.min(1.0, ratedMatchesPlayed / PlayerRatingConfig.provisionalMatches),
    );
  }

  static double computePuttFactor(int putts) {
    if (putts < 1) {
      throw ArgumentError.value(putts, 'putts', 'must be >= 1');
    }
    final double value = math.sqrt(putts / PlayerRatingConfig.puttReference);
    return value.clamp(
      PlayerRatingConfig.puttFactorMin,
      PlayerRatingConfig.puttFactorMax,
    );
  }

  static double computeDistanceFactor(double avgDistanceMeters) {
    if (avgDistanceMeters <= 0) {
      throw ArgumentError.value(
        avgDistanceMeters,
        'avgDistanceMeters',
        'must be > 0',
      );
    }
    if (avgDistanceMeters <= 6.0) {
      return PlayerRatingConfig.distanceFactorClose;
    }
    if (avgDistanceMeters <= 8.0) {
      return PlayerRatingConfig.distanceFactorMedium;
    }
    if (avgDistanceMeters <= 10.0) {
      return PlayerRatingConfig.distanceFactorLong;
    }
    return PlayerRatingConfig.distanceFactorVeryLong;
  }

  static double computeExpectedScore(int ratingSelf, int ratingOpponent) {
    return 1.0 / (1.0 + math.pow(10.0, (ratingOpponent - ratingSelf) / 400.0));
  }

  static RatingUpdateResult computeRatingUpdate({
    required int ratingA,
    required int ratingB,
    required int ratedMatchesPlayedA,
    required int ratedMatchesPlayedB,
    required MatchOutcome outcomeForA,
    required int putts,
    required double avgDistanceMeters,
  }) {
    _validateInputs(
      ratingA: ratingA,
      ratingB: ratingB,
      ratedMatchesPlayedA: ratedMatchesPlayedA,
      ratedMatchesPlayedB: ratedMatchesPlayedB,
      putts: putts,
      avgDistanceMeters: avgDistanceMeters,
    );

    final double expectedA = computeExpectedScore(ratingA, ratingB);
    final double expectedB = 1.0 - expectedA;
    final double actualA = _actualScore(outcomeForA);
    final double actualB = 1.0 - actualA;
    final double puttFactor = computePuttFactor(putts);
    final double distanceFactor = computeDistanceFactor(avgDistanceMeters);
    final double effectiveK =
        PlayerRatingConfig.kBase * puttFactor * distanceFactor;
    final double confidenceA = computePlayerConfidence(ratedMatchesPlayedA);
    final double confidenceB = computePlayerConfidence(ratedMatchesPlayedB);
    final double ratioA = (confidenceB / confidenceA).clamp(0.0, 1.0);
    final double ratioB = (confidenceA / confidenceB).clamp(0.0, 1.0);
    final double rawDeltaA = effectiveK * ratioA * (actualA - expectedA);
    final double rawDeltaB = effectiveK * ratioB * (actualB - expectedB);
    final int roundedDeltaA = rawDeltaA.round();
    final int roundedDeltaB = rawDeltaB.round();

    return RatingUpdateResult(
      ratingAOld: ratingA,
      ratingBOld: ratingB,
      newRatingA: ratingA + roundedDeltaA,
      newRatingB: ratingB + roundedDeltaB,
      expectedA: expectedA,
      expectedB: expectedB,
      actualA: actualA,
      actualB: actualB,
      putts: putts,
      avgDistanceMeters: avgDistanceMeters,
      puttFactor: puttFactor,
      distanceFactor: distanceFactor,
      effectiveK: effectiveK,
      confidenceA: confidenceA,
      confidenceB: confidenceB,
      rawDeltaA: rawDeltaA,
      rawDeltaB: rawDeltaB,
      roundedDeltaA: roundedDeltaA,
      roundedDeltaB: roundedDeltaB,
    );
  }

  static void _validateInputs({
    required int ratingA,
    required int ratingB,
    required int ratedMatchesPlayedA,
    required int ratedMatchesPlayedB,
    required int putts,
    required double avgDistanceMeters,
  }) {
    if (ratedMatchesPlayedA < 0 || ratedMatchesPlayedB < 0) {
      throw ArgumentError('ratedMatchesPlayed must be >= 0');
    }
    if (putts < 1) {
      throw ArgumentError.value(putts, 'putts', 'must be >= 1');
    }
    if (avgDistanceMeters <= 0) {
      throw ArgumentError.value(
        avgDistanceMeters,
        'avgDistanceMeters',
        'must be > 0',
      );
    }
  }

  static double _actualScore(MatchOutcome outcome) {
    switch (outcome) {
      case MatchOutcome.win:
        return 1.0;
      case MatchOutcome.loss:
        return 0.0;
      case MatchOutcome.draw:
        return 0.5;
    }
  }
}
