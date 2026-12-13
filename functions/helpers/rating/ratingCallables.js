/**
 * Callable entry points for ratings. The app sends what it sends today; the
 * function checks who is asking and what may be rated, and then does the
 * rating itself, so clients no longer need to write to
 * /_competeMatches/ratings (closed to clients once older app versions are
 * gone, fase 4).
 */
const admin = require("../firebaseAdmin");
const functions = require("firebase-functions");
const { requireAuth } = require("../authGuards");
const { CONFIG, OUTCOME } = require("./ratingEngine");
const { asMap } = require("./ratingStore");
const { applyMatchRatingUpdate } = require("./matchRating");
const { applyFieldRatingUpdate } = require("./fieldRating");

const MAX_DISTANCE_METERS = 30;
const MAX_FIELD_ENTRANTS = 1000;

const fail = (code, message) => {
  throw new functions.https.HttpsError(code, message);
};

const isKey = (value) =>
  typeof value === "string" && value.length > 0 && !/[.#$[\]/]/.test(value);

function checkDistance(value) {
  if (typeof value !== "number" || !(value > 0) || value > MAX_DISTANCE_METERS) {
    fail("invalid-argument", "avgDistanceMeters is out of range.");
  }
  return value;
}

async function isAppAdmin(uid) {
  return (await admin.database().ref(`_users/${uid}/isAdmin`).get()).val() === true;
}

/**
 * Whether uid is an admin of the league or standalone event at eventPath
 * (`_leagues/{leagueId}/events/{eventId}` or `_single_events/{eventId}`).
 */
async function isEventAdmin(eventPath, uid) {
  if (typeof eventPath !== "string") return false;
  const parts = eventPath.split("/").filter(Boolean);
  let adminsPath = null;
  if (parts[0] === "_leagues" && isKey(parts[1])) {
    adminsPath = `_leagues/${parts[1]}/admins`;
  } else if (parts[0] === "_single_events" && isKey(parts[1])) {
    adminsPath = `_single_events/${parts[1]}/admins`;
  }
  if (!adminsPath) return false;
  const admins = (await admin.database().ref(adminsPath).get()).val();
  return Object.values(asMap(admins)).concat(Array.isArray(admins) ? admins : [])
    .includes(uid);
}

const PUTTS_BY_TYPE = {
  cornhole: CONFIG.ratingPuttsCornhole,
  sevens: CONFIG.ratingPuttsSevens,
  jyly: CONFIG.ratingPuttsJyly,
  jylylong: CONFIG.ratingPuttsJyly,
};

function scoreOf(match, side) {
  const player = asMap(match[side]);
  const value = player.score ?? match[`${side}Score`];
  return typeof value === "number" ? value : 0;
}

/**
 * Rates a finished two-player match (cornhole, sevens, JYLY).
 *
 * The players, putts and outcome are taken from the stored match, not from
 * the request. Only the players themselves or an admin of the event the
 * match belongs to may ask.
 */
async function applyMatchRating(data, context) {
  const uid = requireAuth(context);
  const { matchId, playerAId, playerBId, avgDistanceMeters } = data || {};
  if (!isKey(matchId)) fail("invalid-argument", "matchId is required.");
  const distance = checkDistance(avgDistanceMeters);

  const match = (await admin.database()
    .ref(`_competeMatches/matches/${matchId}`).get()).val();
  if (!match || typeof match !== "object") fail("not-found", "No such match.");
  if (match.rated !== true) return { audit: null };

  const p1 = String(asMap(match.player1).uid ?? "");
  const p2 = String(asMap(match.player2).uid ?? "");
  if (playerAId !== p1 || playerBId !== p2) {
    fail("invalid-argument", "The players do not match the stored match.");
  }
  const allowed =
    uid === p1 ||
    uid === p2 ||
    (await isEventAdmin(match.eventPath, uid)) ||
    (await isAppAdmin(uid));
  if (!allowed) fail("permission-denied", "Not a player in this match.");

  const type = String(match.type ?? "");
  const putts = PUTTS_BY_TYPE[type];
  if (!putts) fail("invalid-argument", `Unknown match type ${type}.`);

  const score1 = scoreOf(match, "player1");
  const score2 = scoreOf(match, "player2");
  // Sevens is scored like golf: the lower score wins.
  const p1Wins = type === "sevens" ? score1 < score2 : score1 > score2;
  const outcomeForA =
    score1 === score2 ? OUTCOME.draw : p1Wins ? OUTCOME.win : OUTCOME.loss;

  const audit = await applyMatchRatingUpdate({
    matchId,
    playerAId: p1,
    playerBId: p2,
    outcomeForA,
    putts,
    avgDistanceMeters: distance,
  });
  return { audit };
}

/**
 * Rates one round of a finished field event. Only an admin of the event (the
 * TD who finishes it) may ask.
 */
async function applyFieldRating(data, context) {
  const uid = requireAuth(context);
  const { ratingId, entrants, putts, avgDistanceMeters, meta } = data || {};
  if (!isKey(ratingId)) fail("invalid-argument", "ratingId is required.");
  const m = asMap(meta);
  if (typeof m.eventPath !== "string" || typeof m.eventId !== "string" ||
      !Number.isInteger(m.roundIndex) || typeof m.format !== "string") {
    fail("invalid-argument", "meta is incomplete.");
  }
  if (!Number.isInteger(putts) || putts < 1 || putts > 10000) {
    fail("invalid-argument", "putts is out of range.");
  }
  const distance = checkDistance(avgDistanceMeters);
  if (!Array.isArray(entrants) || entrants.length > MAX_FIELD_ENTRANTS) {
    fail("invalid-argument", "entrants must be a list.");
  }
  const cleaned = entrants.map((e) => {
    const entry = asMap(e);
    if (!isKey(entry.uid) || !Number.isInteger(entry.score)) {
      fail("invalid-argument", "Each entrant needs a uid and a whole score.");
    }
    return { uid: entry.uid, score: entry.score };
  });

  const allowed =
    (await isEventAdmin(m.eventPath, uid)) || (await isAppAdmin(uid));
  if (!allowed) fail("permission-denied", "Only the event's admins rate it.");

  return applyFieldRatingUpdate({
    ratingId,
    entrants: cleaned,
    putts,
    avgDistanceMeters: distance,
    meta: {
      eventId: m.eventId,
      eventPath: m.eventPath,
      roundIndex: m.roundIndex,
      format: m.format,
    },
  });
}

module.exports = { applyMatchRating, applyFieldRating };
