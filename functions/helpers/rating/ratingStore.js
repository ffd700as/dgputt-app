/**
 * Shape of /_competeMatches/ratings/{uid} and its field-event ledger, ported
 * from the app:
 *   lib/services/compete/rating/player_rating_store.dart
 *   lib/services/compete/rating/field_rating_ledger.dart
 */
const { CONFIG, computePlayerConfidence } = require("./ratingEngine");

const LEDGER_KEY = "fieldEvents";
const LEDGER_MAX_ENTRIES = 60;
const TOKEN_KEY = "h";
const AT_KEY = "t";

const asMap = (value) =>
  value && typeof value === "object" && !Array.isArray(value) ? value : {};

const toInt = (value) =>
  typeof value === "number" && Number.isFinite(value) ? Math.trunc(value) : null;

/** Dummies, BYEs and blank uids never carry a rating. */
function isRealPlayer(uid) {
  if (typeof uid !== "string" || !uid.trim()) return false;
  if (uid === "BYE") return false;
  if (uid.startsWith("dummy_")) return false;
  return true;
}

/** Rating and rated-match count of a raw rating node (fresh player if empty). */
function playerFromRaw(raw) {
  const node = asMap(raw);
  if (Object.keys(node).length === 0) {
    return { rating: CONFIG.initialRating, ratedMatchesPlayed: 0 };
  }
  return {
    rating: toInt(node.rating) ?? 1500,
    ratedMatchesPlayed: toInt(node.ratedMatchesPlayed) ?? 0,
  };
}

/**
 * The node to write for a player whose rating just moved. The whole node is
 * replaced, so the field-event ledger is carried through.
 */
function updatedPlayerRatingMap({
  existing,
  playerId,
  resultRating,
  ratedMatchesPlayed,
  nowMs,
  fieldEvents,
}) {
  const node = asMap(existing);
  const createdAt = toInt(node.createdAt) ?? nowMs;
  const ledger = fieldEvents ?? node[LEDGER_KEY];
  const out = {
    playerId,
    rating: resultRating,
    ratedMatchesPlayed,
    provisionalConfidence: computePlayerConfidence(ratedMatchesPlayed),
    lastRatedAt: nowMs,
    createdAt,
    updatedAt: nowMs,
  };
  if (ledger != null) out[LEDGER_KEY] = ledger;
  return out;
}

function readLedger(raw) {
  return { ...asMap(asMap(raw)[LEDGER_KEY]) };
}

function ledgerHolds(raw, ratingId, token) {
  const entry = readLedger(raw)[ratingId];
  if (!entry || typeof entry !== "object") return false;
  return String(entry[TOKEN_KEY] ?? "") === token;
}

function ledgerHasEntry(raw, ratingId) {
  return Object.prototype.hasOwnProperty.call(readLedger(raw), ratingId);
}

function atOf(entry) {
  if (!entry || typeof entry !== "object") return 0;
  return toInt(entry[AT_KEY]) ?? 0;
}

function pruned(entries) {
  const keys = Object.keys(entries);
  if (keys.length <= LEDGER_MAX_ENTRIES) return entries;
  keys.sort((a, b) => {
    const byAge = atOf(entries[a]) - atOf(entries[b]);
    return byAge !== 0 ? byAge : a < b ? -1 : a > b ? 1 : 0;
  });
  for (const key of keys.slice(0, keys.length - LEDGER_MAX_ENTRIES)) {
    delete entries[key];
  }
  return entries;
}

function ledgerWithApplied(raw, ratingId, token, nowMs) {
  const next = readLedger(raw);
  next[ratingId] = { [TOKEN_KEY]: token, [AT_KEY]: nowMs };
  return pruned(next);
}

function ledgerWithReversed(raw, ratingId, nowMs) {
  const next = readLedger(raw);
  next[ratingId] = { [TOKEN_KEY]: "", [AT_KEY]: nowMs };
  return pruned(next);
}

module.exports = {
  asMap,
  toInt,
  isRealPlayer,
  playerFromRaw,
  updatedPlayerRatingMap,
  ledgerHolds,
  ledgerHasEntry,
  ledgerWithApplied,
  ledgerWithReversed,
};
