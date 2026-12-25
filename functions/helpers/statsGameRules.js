/**
 * What the statistics need to know about a game from its stored name.
 *
 * Stations rounds are stored as `stations_<win condition>` plus an id for the
 * rules and stations played (`stations_target0a1b2c3d4e5`). Names are made in
 * the app: lib/models/station_variant.dart.
 */

/** Games where the lowest score is the best one. */
const LOWEST_IS_BEST = Object.freeze([
  "hundred",
  "runsjo",
  "madslien",
  "stations_target",
  "stations_time",
  "stations_gauntlet",
]);

const isLowestBest = (game) =>
  typeof game === "string" &&
  LOWEST_IS_BEST.some((prefix) => game.startsWith(prefix));

/**
 * The name a round counts under in the global statistics. Anyone can make a
 * Stations format, so there they are added up per win condition. Otherwise
 * the global node, read for every saved round, would grow with each format.
 */
const globalGameKey = (game) => {
  if (typeof game !== "string") return game;
  const match = /^stations_[a-z]+/.exec(game);
  return match ? match[0] : game;
};

/** Incomplete rounds count in the totals, never under their game. */
const countsForGame = (round) =>
  !(Array.isArray(round?.tags) && round.tags.includes("Incomplete"));

/**
 * Players choose whether their own games count in their totals. A round of one
 * that doesn't is kept, but never reaches any statistics.
 */
const countsInTotals = (round) => round?.countInTotals !== false;

module.exports = {
  isLowestBest,
  globalGameKey,
  countsForGame,
  countsInTotals,
};
