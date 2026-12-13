/**
 * Keeps a league event's summary in step with the event, whoever wrote it.
 *
 * The app's league pages are drawn from `_leagueEventsData/{leagueId}/{eventId}`,
 * a small copy of each event, rather than from the event itself. App builds
 * from before that change write only the event, so without this an event they
 * create never appears in a newer app, and one they start, advance or finish
 * keeps showing its old state there.
 *
 * Flow:
 * 1. Trigger on any write at or below _leagues/{leagueId}/events/{eventId},
 *    which includes a player joining or a score being saved.
 * 2. Event gone: remove its summary.
 * 3. Build the summary from the event before and after the write.
 * 4. Nothing a summary shows changed: stop. Most score writes end here.
 * 5. Otherwise write the whole summary, replacing what was there.
 *
 * The player count is recomputed from the roster every time rather than
 * incremented, so a count that has drifted repairs itself on the next write.
 *
 * Must stay in step with `EventSummaryMirror.summaryKeys` in the app and with
 * `tool/build_league_event_summaries.js`, which builds the same summary in
 * bulk. `tool/build_league_event_summaries.check.js` checks all three agree.
 */

/** The fields a summary carries. */
const SUMMARY_KEYS = [
  "title",
  "date",
  "endDate",
  "description",
  "location",
  "locationData",
  "type",
  "format",
  "playerMode",
  "started",
  "finished",
  "archived",
  "isFeatured",
  "limit",
  "dstIndex",
  "divisionsEnabled",
  "divisions",
  "ratingEnabled",
  "playerCount",
  "currentRound",
  "seasonId",
];

/** Fields the app stores as booleans, so absent has to read as false. */
const BOOLEAN_KEYS = new Set([
  "started",
  "finished",
  "archived",
  "isFeatured",
  "divisionsEnabled",
]);

/**
 * Registered players on an event, dummies included, as the league page counts.
 * @param {object} event Full event record.
 * @returns {number} Roster size.
 */
function playerCount(event) {
  const players = event && event._players;
  return players && typeof players === "object"
    ? Object.keys(players).length
    : 0;
}

/**
 * The summary an event should have. Same rules as the bulk tool.
 * @param {object} event Full event record.
 * @returns {object} Summary fields keyed as stored.
 */
function summaryFor(event) {
  const summary = {};
  for (const key of SUMMARY_KEYS) {
    if (key === "playerCount") {
      summary[key] = playerCount(event);
    } else if (BOOLEAN_KEYS.has(key)) {
      summary[key] = event[key] === true;
    } else {
      summary[key] = event[key] ?? null;
    }
  }
  summary.currentRound = event.currentRound ?? 0;
  return summary;
}

/**
 * Whether two summaries would render the same.
 * @param {object} a Summary.
 * @param {object} b Summary.
 * @returns {boolean} True when every field matches.
 */
function sameSummary(a, b) {
  return SUMMARY_KEYS.every(
    (key) => JSON.stringify(a[key]) === JSON.stringify(b[key]),
  );
}

/**
 * What the trigger should do for one write, as a pure decision so it can be
 * checked without a database.
 * @param {object|null} before Event before the write, or null if created.
 * @param {object|null} after Event after the write, or null if deleted.
 * @returns {{action: "remove"}|{action: "skip"}|{action: "set", summary: object}}
 */
function decide(before, after) {
  if (!after || typeof after !== "object") return { action: "remove" };

  const next = summaryFor(after);
  if (before && typeof before === "object" && sameSummary(summaryFor(before), next)) {
    return { action: "skip" };
  }
  return { action: "set", summary: next };
}

/**
 * Cloud Function body for the onWrite trigger.
 * @param {Object} change Firebase database change object (before/after).
 * @param {Object} context Firebase functions context with path parameters.
 * @returns {Promise<void>|null}
 */
async function syncLeagueEventSummary(change, context) {
  const { leagueId, eventId } = context.params;
  const result = decide(
    change.before.exists() ? change.before.val() : null,
    change.after.exists() ? change.after.val() : null,
  );
  if (result.action === "skip") return null;

  // Required here rather than at the top so the checks can load this file
  // without initialising Firebase.
  const admin = require("./firebaseAdmin");
  const summaryRef = admin
    .database()
    .ref(`_leagueEventsData/${leagueId}/${eventId}`);

  if (result.action === "remove") {
    await summaryRef.remove();
    return;
  }
  await summaryRef.set(result.summary);
}

module.exports = syncLeagueEventSummary;
module.exports.summaryFor = summaryFor;
module.exports.decide = decide;
module.exports.SUMMARY_KEYS = SUMMARY_KEYS;
