/**
 * Rating maths, ported from the app:
 *   lib/services/compete/rating/player_rating_config.dart
 *   lib/services/compete/rating/player_rating_engine.dart
 *   lib/services/compete/rating/field_rating_engine.dart
 *
 * Must give the same numbers as the Dart code: older app versions still rate
 * with it, and both write the same ratings. Dart rounds halves away from zero
 * (Math.round in JS does not), hence roundHalfAwayFromZero.
 */

const CONFIG = Object.freeze({
  initialRating: 1500,
  kBase: 20.0,
  puttReference: 40.0,
  puttFactorMin: 0.5,
  puttFactorMax: 1.5,
  provisionalMatches: 15.0,
  provisionalImpactFloor: 0.1,
  ratingPuttsCornhole: 20,
  ratingPuttsJyly: 100,
  ratingPuttsSevens: 10,
  fieldMinEntrants: 2,
  distanceFactorClose: 0.8,
  distanceFactorMedium: 1.0,
  distanceFactorLong: 1.2,
  distanceFactorVeryLong: 1.4,
});

const OUTCOME = Object.freeze({ win: "win", loss: "loss", draw: "draw" });

function roundHalfAwayFromZero(value) {
  return Math.sign(value) * Math.round(Math.abs(value));
}

function clamp(value, min, max) {
  return Math.min(Math.max(value, min), max);
}

function computePlayerConfidence(ratedMatchesPlayed) {
  if (ratedMatchesPlayed < 0) throw new Error("ratedMatchesPlayed must be >= 0");
  return Math.max(
    CONFIG.provisionalImpactFloor,
    Math.min(1.0, ratedMatchesPlayed / CONFIG.provisionalMatches),
  );
}

function computePuttFactor(putts) {
  if (putts < 1) throw new Error("putts must be >= 1");
  return clamp(
    Math.sqrt(putts / CONFIG.puttReference),
    CONFIG.puttFactorMin,
    CONFIG.puttFactorMax,
  );
}

function computeDistanceFactor(avgDistanceMeters) {
  if (!(avgDistanceMeters > 0)) throw new Error("avgDistanceMeters must be > 0");
  if (avgDistanceMeters <= 6.0) return CONFIG.distanceFactorClose;
  if (avgDistanceMeters <= 8.0) return CONFIG.distanceFactorMedium;
  if (avgDistanceMeters <= 10.0) return CONFIG.distanceFactorLong;
  return CONFIG.distanceFactorVeryLong;
}

function computeExpectedScore(ratingSelf, ratingOpponent) {
  return 1.0 / (1.0 + Math.pow(10.0, (ratingOpponent - ratingSelf) / 400.0));
}

function actualScore(outcome) {
  if (outcome === OUTCOME.win) return 1.0;
  if (outcome === OUTCOME.loss) return 0.0;
  if (outcome === OUTCOME.draw) return 0.5;
  throw new Error(`unknown outcome ${outcome}`);
}

/** Two-player Elo, as PlayerRatingEngine.computeRatingUpdate. */
function computeRatingUpdate({
  ratingA,
  ratingB,
  ratedMatchesPlayedA,
  ratedMatchesPlayedB,
  outcomeForA,
  putts,
  avgDistanceMeters,
}) {
  if (ratedMatchesPlayedA < 0 || ratedMatchesPlayedB < 0) {
    throw new Error("ratedMatchesPlayed must be >= 0");
  }
  const expectedA = computeExpectedScore(ratingA, ratingB);
  const expectedB = 1.0 - expectedA;
  const actualA = actualScore(outcomeForA);
  const actualB = 1.0 - actualA;
  const puttFactor = computePuttFactor(putts);
  const distanceFactor = computeDistanceFactor(avgDistanceMeters);
  const effectiveK = CONFIG.kBase * puttFactor * distanceFactor;
  const confidenceA = computePlayerConfidence(ratedMatchesPlayedA);
  const confidenceB = computePlayerConfidence(ratedMatchesPlayedB);
  const ratioA = clamp(confidenceB / confidenceA, 0.0, 1.0);
  const ratioB = clamp(confidenceA / confidenceB, 0.0, 1.0);
  const rawDeltaA = effectiveK * ratioA * (actualA - expectedA);
  const rawDeltaB = effectiveK * ratioB * (actualB - expectedB);
  const roundedDeltaA = roundHalfAwayFromZero(rawDeltaA);
  const roundedDeltaB = roundHalfAwayFromZero(rawDeltaB);
  return {
    ratingAOld: ratingA,
    ratingBOld: ratingB,
    newRatingA: ratingA + roundedDeltaA,
    newRatingB: ratingB + roundedDeltaB,
    expectedA,
    expectedB,
    actualA,
    actualB,
    putts,
    avgDistanceMeters,
    puttFactor,
    distanceFactor,
    effectiveK,
    confidenceA,
    confidenceB,
    rawDeltaA,
    rawDeltaB,
    roundedDeltaA,
    roundedDeltaB,
  };
}

/** Competition ranking (1, 2, 2, 4) on score descending, in entrant order. */
function competitionPlaces(entrants) {
  const scores = entrants
    .map((e, i) => ({ i, score: e.score }))
    .sort((a, b) => b.score - a.score);
  const places = new Array(entrants.length).fill(0);
  for (let k = 0; k < scores.length; k++) {
    places[scores[k].i] =
      k > 0 && scores[k].score === scores[k - 1].score
        ? places[scores[k - 1].i]
        : k + 1;
  }
  return places;
}

function compareStrings(a, b) {
  return a < b ? -1 : a > b ? 1 : 0;
}

/**
 * Normalised pairwise Elo for field events, as
 * FieldRatingEngine.computeFieldRatingUpdate.
 * @param {{entrants: {uid: string, rating: number,
 *   ratedMatchesPlayed: number, score: number}[], putts: number,
 *   avgDistanceMeters: number}} input
 */
function computeFieldRatingUpdate({ entrants, putts, avgDistanceMeters }) {
  if (entrants.length < CONFIG.fieldMinEntrants) {
    throw new Error(`entrants must be >= ${CONFIG.fieldMinEntrants}`);
  }
  const seen = new Set();
  for (const e of entrants) {
    if (!e.uid || !e.uid.trim()) throw new Error("uid must not be empty");
    if (seen.has(e.uid)) throw new Error(`duplicate entrant ${e.uid}`);
    seen.add(e.uid);
    if (e.ratedMatchesPlayed < 0) throw new Error("ratedMatchesPlayed must be >= 0");
  }

  const puttFactor = computePuttFactor(putts);
  const distanceFactor = computeDistanceFactor(avgDistanceMeters);
  const effectiveK = CONFIG.kBase * puttFactor * distanceFactor;
  const n = entrants.length;
  const confidences = entrants.map((e) =>
    computePlayerConfidence(e.ratedMatchesPlayed),
  );
  const places = competitionPlaces(entrants);
  const opponents = n - 1;

  const players = [];
  for (let i = 0; i < n; i++) {
    const self = entrants[i];
    let weightedSum = 0.0;
    let expectedSum = 0.0;
    let actualSum = 0.0;
    for (let j = 0; j < n; j++) {
      if (i === j) continue;
      const other = entrants[j];
      const expected = computeExpectedScore(self.rating, other.rating);
      const actual =
        self.score === other.score ? 0.5 : self.score > other.score ? 1.0 : 0.0;
      const ratio = clamp(confidences[j] / confidences[i], 0.0, 1.0);
      weightedSum += ratio * (actual - expected);
      expectedSum += expected;
      actualSum += actual;
    }
    const rawDelta = (effectiveK / opponents) * weightedSum;
    const roundedDelta = roundHalfAwayFromZero(rawDelta);
    players.push({
      uid: self.uid,
      place: places[i],
      score: self.score,
      ratingOld: self.rating,
      ratingNew: self.rating + roundedDelta,
      expected: expectedSum / opponents,
      actual: actualSum / opponents,
      confidence: confidences[i],
      rawDelta,
      roundedDelta,
    });
  }
  players.sort((a, b) =>
    a.place !== b.place ? a.place - b.place : compareStrings(a.uid, b.uid),
  );

  return {
    fieldSize: n,
    putts,
    avgDistanceMeters,
    puttFactor,
    distanceFactor,
    effectiveK,
    players,
  };
}

module.exports = {
  CONFIG,
  OUTCOME,
  roundHalfAwayFromZero,
  computePlayerConfidence,
  computePuttFactor,
  computeDistanceFactor,
  computeExpectedScore,
  computeRatingUpdate,
  computeFieldRatingUpdate,
};
