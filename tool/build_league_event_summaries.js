/**
 * Builds the compact summary of every league event.
 *
 * The league page downloads every event a league has ever run, with all its
 * rosters, matches and scores, to draw a list of cards and three collapsed
 * headings. Measured across production that is 13.5MB, of which the league
 * records themselves are 60KB. The page needs each event's date, finished
 * state, current round and season to decide which section it belongs in, and
 * one number from each roster. It never needs the rosters.
 *
 * `_leagueEventsData/{leagueId}/{eventId}` holds that, at about a fortieth of
 * the size. The app writes it going forward; this creates it for every event
 * that already exists.
 *
 * **This overwrites, where the single events tool fills gaps.** That is not an
 * inconsistency. A single event's summary is what the app already displays, so
 * overwriting it changed what people saw. Nothing reads a league event's
 * summary yet, and the event is unambiguously the source it is derived from,
 * so rebuilding from the event is the only correct answer.
 *
 * Runs on files you download first, so it has no credentials and cannot touch
 * the database.
 *
 * Usage:
 *   firebase database:get /_leagues -o leagues.json
 *   firebase database:get /_leagueEventsData -o summaries.json
 *   node tool/build_league_event_summaries.js leagues.json summaries.json
 *
 * Apply the result with:
 *   firebase database:update /_leagueEventsData corrections.json
 */

const fs = require("fs");
const path = require("path");

/** Events per update file. Keeps each request well under any size limit. */
const CHUNK_SIZE = 400;

/**
 * The fields a summary carries.
 *
 * Must stay in step with `EventSummaryMirror.summaryKeys` in the app. If the
 * two drift, this writes records the app then partially overwrites, or leaves
 * fields the app expects missing.
 */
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
 * Registered players on an event.
 *
 * Counts every roster entry including dummies, matching what the league page
 * shows today via `players.length`.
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
 * The summary an event should have.
 *
 * Mirrors `EventSummaryMirror.writeSummary`: summary fields copied across,
 * booleans defaulted to false, and the count derived from the roster since the
 * event does not store one.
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

/** @param {*} a @param {*} b @returns {boolean} Deep equality. */
function same(a, b) {
  if (a === b) return true;
  if (a && b && typeof a === "object" && typeof b === "object") {
    return JSON.stringify(a) === JSON.stringify(b);
  }
  return false;
}

/**
 * Fields where a stored summary differs from what it should be.
 *
 * Absent and null are the same thing in the database, so they count as equal.
 * @param {object|undefined} stored Current summary, if any.
 * @param {object} expected Output of {@link summaryFor}.
 * @returns {Array<string>} Names of the fields that differ.
 */
function differingFields(stored, expected) {
  if (!stored || typeof stored !== "object") return Object.keys(expected);
  return Object.keys(expected).filter((key) => {
    const current = stored[key] === undefined ? null : stored[key];
    return !same(current, expected[key]);
  });
}

/**
 * Loads a file downloaded with `firebase database:get`.
 * @param {string} file Path to the JSON file.
 * @param {string} label What it should hold, for error messages.
 * @returns {object} Records keyed by id.
 */
function load(file, label) {
  if (!fs.existsSync(file)) {
    throw new Error(`Cannot find ${label} file: ${file}`);
  }
  const parsed = JSON.parse(fs.readFileSync(file, "utf8"));
  if (parsed === null) return {};
  if (typeof parsed !== "object" || Array.isArray(parsed)) {
    throw new Error(`${file} does not look like ${label}.`);
  }
  return parsed;
}

/**
 * Works out what every league event's summary should be.
 * @param {object} leagues Full `_leagues` node.
 * @param {object} stored Existing `_leagueEventsData` node.
 * @returns {object} Corrections, plus what was found.
 */
function build(leagues, stored) {
  const corrections = {};
  const created = [];
  const updated = [];
  const orphaned = [];
  let unchanged = 0;
  let events = 0;

  for (const [leagueId, league] of Object.entries(leagues)) {
    if (!league || typeof league !== "object" || !league.events) continue;
    const leagueSummaries = stored[leagueId] || {};

    for (const [eventId, event] of Object.entries(league.events)) {
      if (!event || typeof event !== "object") continue;
      events++;

      const expected = summaryFor(event);
      const current = leagueSummaries[eventId];
      const differing = differingFields(current, expected);

      if (differing.length === 0) {
        unchanged++;
        continue;
      }
      (current ? updated : created).push({
        league: league.title,
        title: event.title,
        fields: differing,
      });
      // Keyed by event, not by field. A path-keyed update replaces what is
      // at that path, which is what rebuilding a summary means, and it is a
      // quarter of the size of spelling out every field path.
      corrections[`${leagueId}/${eventId}`] = expected;
    }
  }

  // Summaries whose event is gone. Reported, never removed: deciding those are
  // rubbish is not this script's call.
  for (const [leagueId, summaries] of Object.entries(stored)) {
    const league = leagues[leagueId];
    const events = (league && league.events) || {};
    for (const eventId of Object.keys(summaries || {})) {
      if (!events[eventId]) orphaned.push(`${leagueId}/${eventId}`);
    }
  }

  return { corrections, created, updated, unchanged, orphaned, events };
}

/**
 * Prints the report in plain language.
 * @param {object} result Output of {@link build}.
 * @param {number} leagues How many leagues were examined.
 */
function report({ created, updated, unchanged, orphaned, events }, leagues) {
  const line = (s) => console.log(s);

  line("");
  line(`Looked at ${events} events across ${leagues} leagues.`);
  line("");
  line(`  ${created.length} events have no summary and would get one.`);
  line(`  ${updated.length} summaries are out of date and would be rebuilt.`);
  line(`  ${unchanged} summaries are already correct.`);
  line(`  ${orphaned.length} summaries have no event left (left alone).`);

  if (updated.length > 0) {
    line("");
    line("Out of date, first 15. These were written by the app, so a long");
    line("list here means the app and this script disagree on the shape:");
    for (const item of updated.slice(0, 15)) {
      line(`  ${item.league || "?"} / ${item.title || "(untitled)"}`);
      line(`    ${item.fields.join(", ")}`);
    }
  }

  if (orphaned.length > 0) {
    line("");
    line(`Orphaned, first 10: ${orphaned.slice(0, 10).join(", ")}`);
  }
}

/** Reads the arguments, builds every summary, and writes the corrections. */
function main() {
  const [leaguesFile, summariesFile, ...rest] = process.argv.slice(2);
  if (!leaguesFile || !summariesFile) {
    console.error(
      "Usage: node tool/build_league_event_summaries.js <leagues.json> <summaries.json> [--out corrections.json]",
    );
    process.exit(1);
  }

  const outIndex = rest.indexOf("--out");
  const outFile =
    outIndex !== -1 && rest[outIndex + 1]
      ? rest[outIndex + 1]
      : path.join(process.cwd(), "corrections.json");

  const leagues = load(leaguesFile, "leagues");
  const stored = load(summariesFile, "league event summaries");

  const result = build(leagues, stored);
  report(result, Object.keys(leagues).length);

  const count = Object.keys(result.corrections).length;
  if (count === 0) {
    console.log("");
    console.log("Every summary is already correct. Nothing to apply.");
    return;
  }

  // Split across files. A single update holding every event is megabytes in
  // one request, which is the kind of thing that times out half applied.
  const entries = Object.entries(result.corrections);
  const files = [];
  for (let i = 0; i < entries.length; i += CHUNK_SIZE) {
    const chunk = Object.fromEntries(entries.slice(i, i + CHUNK_SIZE));
    const file =
      entries.length <= CHUNK_SIZE
        ? outFile
        : outFile.replace(/(\.json)?$/, `.${files.length + 1}.json`);
    fs.writeFileSync(file, JSON.stringify(chunk, null, 2));
    files.push(file);
  }

  const total = files.reduce((a, f) => a + fs.statSync(f).size, 0);
  console.log("");
  console.log(
    `Wrote ${count} event summaries (${(total / 1024).toFixed(0)}KB) ` +
      `across ${files.length} file${files.length === 1 ? "" : "s"}`,
  );
  console.log("");
  console.log("Nothing has changed yet. To apply them, in order:");
  for (const file of files) {
    console.log(`  firebase database:update /_leagueEventsData ${file}`);
  }
}

if (require.main === module) main();

module.exports = { summaryFor, differingFields, playerCount, build, SUMMARY_KEYS };
