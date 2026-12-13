/**
 * Writes test/fixtures/rating_vectors.json: inputs and the results of the JS
 * rating code. test/services/compete/rating_parity_test.dart checks that the
 * app's Dart code gives the same results.
 *
 *   node functions/helpers/rating/generateVectors.js
 */
const fs = require("node:fs");
const path = require("node:path");
const { computeRatingUpdate, computeFieldRatingUpdate } = require("./ratingEngine");
const { resultsHash } = require("./fieldRating");

// Small seeded generator, so the file only changes when the code does.
let seed = 20261212;
const rand = () => {
  seed = (Math.imul(seed, 1103515245) + 12345) >>> 0;
  return seed / 0x100000000;
};
const pick = (list) => list[Math.floor(rand() * list.length)];
const int = (min, max) => min + Math.floor(rand() * (max - min + 1));

const outcomes = ["win", "loss", "draw"];
const puttsList = [10, 18, 20, 36, 40, 100, 150];
const distances = [4.5, 5.0, 6.0, 7.0, 7.5, 8.0, 9.25, 10.0, 11.0, 12.5];

const matches = [];
for (let i = 0; i < 200; i++) {
  const input = {
    ratingA: int(1100, 1900),
    ratingB: int(1100, 1900),
    ratedMatchesPlayedA: int(0, 40),
    ratedMatchesPlayedB: int(0, 40),
    outcomeForA: pick(outcomes),
    putts: pick(puttsList),
    avgDistanceMeters: pick(distances),
  };
  const r = computeRatingUpdate(input);
  matches.push({
    input,
    expected: {
      newRatingA: r.newRatingA,
      newRatingB: r.newRatingB,
      roundedDeltaA: r.roundedDeltaA,
      roundedDeltaB: r.roundedDeltaB,
      rawDeltaA: r.rawDeltaA,
      rawDeltaB: r.rawDeltaB,
      effectiveK: r.effectiveK,
    },
  });
}

const fields = [];
for (let i = 0; i < 80; i++) {
  const n = int(2, 12);
  const entrants = [];
  for (let j = 0; j < n; j++) {
    entrants.push({
      uid: `u${String.fromCharCode(97 + ((j * 7 + i) % 26))}${j}`,
      rating: int(1100, 1900),
      ratedMatchesPlayed: int(0, 40),
      // Few distinct scores, so ties are common.
      score: int(0, 6) * 3,
    });
  }
  const putts = pick(puttsList);
  const avgDistanceMeters = pick(distances);
  const format = pick(["stormputt", "stations"]);
  const r = computeFieldRatingUpdate({ entrants, putts, avgDistanceMeters });
  fields.push({
    input: { entrants, putts, avgDistanceMeters, format },
    expected: {
      resultsHash: resultsHash({ entrants, putts, avgDistanceMeters, format }),
      effectiveK: r.effectiveK,
      players: r.players.map((p) => ({
        uid: p.uid,
        place: p.place,
        ratingNew: p.ratingNew,
        roundedDelta: p.roundedDelta,
        rawDelta: p.rawDelta,
      })),
    },
  });
}

const out = path.join(__dirname, "../../../test/fixtures/rating_vectors.json");
fs.mkdirSync(path.dirname(out), { recursive: true });
fs.writeFileSync(out, JSON.stringify({ matches, fields }) + "\n");
console.log(`Wrote ${matches.length} matches and ${fields.length} fields to ${out}`);
