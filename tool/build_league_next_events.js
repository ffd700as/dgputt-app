/**
 * Fills in `_leaguesData/{leagueId}/nextEvent` for leagues that have never
 * had one written.
 *
 * The app maintains this cache going forward: it is written when an event is
 * created and refreshed when one changes. Nothing ever wrote it for the
 * leagues that already existed, so production has 318 leagues and not one
 * cached event. Anything reading the cache, such as the search page deciding
 * which leagues are still running, sees an empty database and shows nothing.
 *
 * The cached record is the league's soonest upcoming event, or, when it has
 * none, the last one it held. The second half is what tells a league between
 * seasons apart from one nobody has touched since 2023.
 *
 * Only for leagues that could plausibly still be running: anything whose last
 * event is older than [DEFAULT_WINDOW_DAYS] is left uncached, because a
 * missing record already reads as dormant and 300 records nothing draws would
 * be 170KB added to a node every app start downloads. `--all` overrides that.
 *
 * **Fills gaps; never overwrites.** A record already in place was written by
 * the app from a live event and is at least as current as this. Pass
 * `--rebuild` to replace them anyway, which is for repairing a cache the app
 * is known to have written wrongly, not for routine use.
 *
 * Mirrors `LeagueNextEventService.buildNextEventData` and
 * `pickCachedEventId`. If the two drift, the app renders rows from fields
 * this wrote under names it does not read.
 *
 * Runs on files you download first, so it has no credentials and cannot touch
 * the database.
 *
 * Usage:
 *   firebase database:get /_leagues -o leagues.json
 *   firebase database:get /_leaguesData -o leaguesData.json
 *   node tool/build_league_next_events.js leagues.json leaguesData.json
 *
 * Apply the result with:
 *   firebase database:update /_leaguesData nextEvents.json
 */

const fs = require("fs");
const path = require("path");

/** Leagues per update file, so no single request is megabytes. */
const CHUNK_SIZE = 200;

/**
 * How stale a league's last event may be and still be worth caching.
 *
 * Must match `LeagueActivityService.activeWindow` in the app.
 *
 * A cached record is about 540 bytes, and `_leaguesData` is downloaded whole
 * every time the leagues page loads. Writing one for all 318 production
 * leagues would add ~170KB to a 35KB node to describe events from 2023 that
 * no screen will ever draw. A league with no cached record already reads as
 * dormant, which is the right answer for those, and the moment one schedules
 * an event again the app writes the record itself.
 */
const DEFAULT_WINDOW_DAYS = 60;

/**
 * An event counts as upcoming until the end of the day it is held on.
 *
 * Mirrors `LeagueNextEventService.isUpcoming`, including the part that makes
 * an event earlier today still count, so the cache and the app agree on
 * which day an event stops being next.
 * @param {Date} date Event date.
 * @param {Date} now Reference time.
 * @returns {boolean} Whether the event is still to come.
 */
function isUpcoming(date, now) {
  const startOfToday = new Date(
    now.getFullYear(),
    now.getMonth(),
    now.getDate(),
  );
  return date.getTime() >= startOfToday.getTime();
}

/** @param {*} raw @returns {Date|null} Parsed date, or null if unusable. */
function parseDate(raw) {
  if (typeof raw !== "string" || raw.trim() === "") return null;
  const date = new Date(raw);
  return Number.isNaN(date.getTime()) ? null : date;
}

/**
 * The event a league's cache should point at.
 *
 * Mirrors `LeagueNextEventService.pickCachedEventId`: the soonest upcoming
 * event, falling back to the most recent past one.
 * @param {object} events The league's `events` node.
 * @param {Date} now Reference time.
 * @returns {{id: string, event: object, date: Date}|null} The winner.
 */
function pickCachedEvent(events, now) {
  let best = null;
  let bestUpcoming = false;

  for (const [id, event] of Object.entries(events || {})) {
    if (!event || typeof event !== "object") continue;
    const date = parseDate(event.date);
    if (date === null) continue;

    const upcoming = isUpcoming(date, now);
    if (best === null) {
      best = { id, event, date };
      bestUpcoming = upcoming;
      continue;
    }

    // An upcoming event always beats a past one. Among two upcoming the
    // sooner wins; among two past the later one is the more recent sign of
    // life.
    const wins =
      upcoming !== bestUpcoming
        ? upcoming
        : upcoming
          ? date < best.date
          : date > best.date;
    if (wins) {
      best = { id, event, date };
      bestUpcoming = upcoming;
    }
  }

  return best;
}

/** @param {object} event @returns {number} Roster size. */
function playerCount(event) {
  if (typeof event.playerCount === "number") return event.playerCount;
  const players = event._players;
  return players && typeof players === "object"
    ? Object.keys(players).length
    : 0;
}

/**
 * The format string as the app stores it in a summary.
 *
 * StormPutt splits on its putt count, because an 18-putt round is its own
 * value rather than a field on the 36-putt one. Mirrors the closure in
 * `SingleEventInstance.toDataJson`.
 * @param {object} event Full event record.
 * @returns {string} Stored format value.
 */
function formatValue(event) {
  const raw = (event.format || "stormputt").toLowerCase();
  if (raw === "cornhole" || raw === "stations") return raw;
  const putts =
    typeof event.stormPuttPutts === "number"
      ? event.stormPuttPutts
      : raw === "stormputt18"
        ? 18
        : 36;
  return putts === 18 ? "stormputt18" : "stormputt";
}

/** @param {*} raw @returns {Array<string>} Divisions, normalised as the app does. */
function divisions(raw) {
  const entries = Array.isArray(raw)
    ? raw
    : raw && typeof raw === "object"
      ? Object.values(raw)
      : [];
  const normalized = [];
  for (const entry of entries) {
    if (typeof entry !== "string") continue;
    const trimmed = entry.trim().toUpperCase();
    if (trimmed === "") continue;
    const limited = trimmed.length > 4 ? trimmed.slice(0, 4) : trimmed;
    if (!normalized.includes(limited)) normalized.push(limited);
  }
  return normalized;
}

/** @param {*} raw @returns {object|null} locationData as stored, or null. */
function locationData(raw) {
  if (!raw || typeof raw !== "object") return null;
  const displayName = (raw.displayName || "").trim();
  const payload = {
    displayName,
    address: (raw.address || "").trim() || displayName,
  };
  if (typeof raw.lat === "number") payload.lat = raw.lat;
  if (typeof raw.lng === "number") payload.lng = raw.lng;
  return payload;
}

/**
 * The cached record for one event.
 *
 * Mirrors `LeagueNextEventService.buildNextEventData`: the
 * `_singleEventsData` field set, plus the event id and the two flags the
 * leagues page needs to pick a row's shortcut button.
 * @param {string} eventId Event key.
 * @param {object} event Full event record.
 * @returns {object} The `nextEvent` payload.
 */
function nextEventFor(eventId, event) {
  const location = locationData(event.locationData);
  const eventDivisions = divisions(event.divisions);

  return {
    id: eventId,
    title: event.title ?? null,
    date: event.date ?? null,
    description: event.description ?? null,
    location: event.location ?? null,
    ...(location === null ? {} : { locationData: location }),
    type: event.type ?? "classic",
    format: formatValue(event),
    started: event.started === true,
    finished: event.finished === true,
    archived: event.archived === true,
    isFeatured: event.isFeatured === true,
    limit: event.limit ?? null,
    dstIndex: event.dstIndex ?? null,
    divisionsEnabled: event.divisionsEnabled === true,
    ...(eventDivisions.length === 0 ? {} : { divisions: eventDivisions }),
    playerMode: event.playerMode === "doubles" ? "doubles" : "singles",
    createdBy: event.createdBy ?? null,
    playerCount: playerCount(event),
    checkIn: event.checkIn === true,
    registration: event.registration === true,
  };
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
 * Works out the cached event every league should have.
 * @param {object} leagues Full `_leagues` node.
 * @param {object} stored Existing `_leaguesData` node.
 * @param {Date} now Reference time.
 * @param {boolean} rebuild Replace records the app already wrote.
 * @returns {object} Updates, plus what was found.
 */
function build(leagues, stored, now, options = {}) {
  const { rebuild = false, windowDays = DEFAULT_WINDOW_DAYS } = options;
  const updates = {};
  const upcoming = [];
  const historic = [];
  const skipped = [];
  const tooOld = [];
  let eventless = 0;

  for (const [leagueId, league] of Object.entries(leagues)) {
    if (!league || typeof league !== "object") continue;

    const existing = stored[leagueId] && stored[leagueId].nextEvent;
    if (existing && !rebuild) {
      skipped.push(league.title || leagueId);
      continue;
    }

    const best = pickCachedEvent(league.events, now);
    if (best === null) {
      eventless++;
      continue;
    }

    const ahead = isUpcoming(best.date, now);
    const ageDays = (now.getTime() - best.date.getTime()) / 86400000;
    if (!ahead && windowDays !== null && ageDays > windowDays) {
      tooOld.push({ league: league.title || leagueId, date: best.date });
      continue;
    }

    (ahead ? upcoming : historic).push({
      league: league.title || leagueId,
      title: best.event.title,
      date: best.date,
    });
    // Keyed by league, writing only the nextEvent child, so applying this
    // cannot disturb a league's title, country or any other summary field.
    updates[`${leagueId}/nextEvent`] = nextEventFor(best.id, best.event);
  }

  return { updates, upcoming, historic, skipped, tooOld, eventless };
}

/** @param {Date} date @param {Date} now @returns {string} "in 4 days" / "58 days ago". */
function relative(date, now) {
  const days = Math.round((date.getTime() - now.getTime()) / 86400000);
  if (days === 0) return "today";
  return days > 0 ? `in ${days} days` : `${-days} days ago`;
}

/**
 * Prints the report in plain language.
 * @param {object} result Output of {@link build}.
 * @param {number} leagueCount How many leagues were examined.
 * @param {Date} now Reference time.
 */
function report(result, leagueCount, now, windowDays) {
  const { upcoming, historic, skipped, tooOld, eventless } = result;
  const line = (s) => console.log(s);

  line("");
  line(`Looked at ${leagueCount} leagues.`);
  line("");
  line(`  ${upcoming.length} would cache an event that is still to come.`);
  line(
    `  ${historic.length} would cache the last event they held, inside ` +
      `${windowDays} days.`,
  );
  line(`  ${skipped.length} already have one (left alone).`);
  line(
    `  ${tooOld.length} last played longer than ${windowDays} days ago ` +
      `(left uncached, which already reads as dormant).`,
  );
  line(`  ${eventless} have no event with a usable date (nothing to cache).`);

  if (upcoming.length > 0) {
    line("");
    line("Upcoming, first 15:");
    for (const item of upcoming.slice(0, 15)) {
      line(
        `  ${item.league} / ${item.title || "(untitled)"} ` +
          `(${relative(item.date, now)})`,
      );
    }
  }

  if (historic.length > 0) {
    line("");
    line("Recently played, first 10:");
    for (const item of historic.slice(0, 10)) {
      line(`  ${item.league} (${relative(item.date, now)})`);
    }
  }
}

/** Reads the arguments, builds every cached event, and writes the updates. */
function main() {
  const [leaguesFile, leaguesDataFile, ...rest] = process.argv.slice(2);
  if (!leaguesFile || !leaguesDataFile) {
    console.error(
      "Usage: node tool/build_league_next_events.js <leagues.json> <leaguesData.json> " +
        "[--window 60 | --all] [--rebuild] [--out nextEvents.json]",
    );
    process.exit(1);
  }

  const rebuild = rest.includes("--rebuild");
  const windowIndex = rest.indexOf("--window");
  const windowDays = rest.includes("--all")
    ? null
    : windowIndex !== -1 && rest[windowIndex + 1]
      ? Number(rest[windowIndex + 1])
      : DEFAULT_WINDOW_DAYS;
  if (windowDays !== null && !Number.isFinite(windowDays)) {
    console.error("--window takes a number of days.");
    process.exit(1);
  }

  const outIndex = rest.indexOf("--out");
  const outFile =
    outIndex !== -1 && rest[outIndex + 1]
      ? rest[outIndex + 1]
      : path.join(process.cwd(), "nextEvents.json");

  const leagues = load(leaguesFile, "leagues");
  const stored = load(leaguesDataFile, "league summaries");
  const now = new Date();

  const result = build(leagues, stored, now, { rebuild, windowDays });
  report(result, Object.keys(leagues).length, now, windowDays ?? "any");

  const count = Object.keys(result.updates).length;
  if (count === 0) {
    console.log("");
    console.log("Nothing to cache that is not already there.");
    return;
  }

  const entries = Object.entries(result.updates);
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
    `Wrote ${count} cached events (${(total / 1024).toFixed(0)}KB) ` +
      `across ${files.length} file${files.length === 1 ? "" : "s"}`,
  );
  console.log("");
  console.log("Nothing has changed yet. To apply them, in order:");
  for (const file of files) {
    console.log(`  firebase database:update /_leaguesData ${file}`);
  }
}

if (require.main === module) main();

module.exports = {
  DEFAULT_WINDOW_DAYS,
  isUpcoming,
  pickCachedEvent,
  nextEventFor,
  formatValue,
  divisions,
  build,
};
