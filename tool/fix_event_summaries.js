/**
 * Fills the gaps in the short event summaries the Events list is drawn from.
 *
 * Each single event is stored twice: the full event under `_single_events`,
 * and a short summary under `_singleEventsData` holding what a list row needs.
 * Today the app downloads both and merges them, with the summary taking
 * precedence, so the full event only supplies fields the summary is missing.
 *
 * We want to stop downloading full events. The only thing that has to be true
 * first is that no row loses information by it. So this does not "correct"
 * summaries against events: the summary already wins, and overwriting it would
 * change what people see. It fills only the gaps, and only where leaving the
 * gap would actually change the row.
 *
 * Put plainly: the corrections it produces are exactly what is needed so that
 * dropping the full-event read changes nothing on screen.
 *
 * Where a summary and its event disagree on a field the summary already has,
 * that disagreement is reported and left alone. It is pre-existing, it is
 * already what the list shows, and resolving it is a separate decision.
 *
 * Runs on files you download first, so it has no credentials and cannot touch
 * the database.
 *
 * Usage:
 *   firebase database:get /_single_events -o events.json
 *   firebase database:get /_singleEventsData -o summaries.json
 *   node tool/fix_event_summaries.js events.json summaries.json
 *
 * Apply the result with:
 *   firebase database:update /_singleEventsData corrections.json
 */

const fs = require("fs");
const path = require("path");

/**
 * What the app shows for a field when no copy provides one.
 *
 * Taken from `SingleEventInstance.fromJson`: booleans are `x == true` checks
 * so a missing field reads as false, a missing format parses to stormputt,
 * and a missing player mode to singles. Everything else reads as nothing.
 */
const READER_DEFAULTS = {
  title: null,
  date: null,
  description: null,
  location: null,
  locationData: null,
  type: null,
  format: "stormputt",
  started: false,
  finished: false,
  archived: false,
  isFeatured: false,
  limit: null,
  dstIndex: null,
  divisionsEnabled: false,
  divisions: null,
  playerMode: "singles",
  createdBy: null,
  playerCount: null,
};

/**
 * Registered players on a full event.
 *
 * Counts every roster entry including dummies, matching the fallback the app
 * uses today when a summary has no count.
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
 * Divisions as a summary stores them, or null when the event has none.
 * @param {object} event Full event record.
 * @returns {Array<string>|null} Divisions, or null.
 */
function divisions(event) {
  const raw = event.divisions;
  const list = Array.isArray(raw)
    ? raw
    : raw && typeof raw === "object"
      ? Object.values(raw)
      : [];
  const cleaned = list.filter((d) => typeof d === "string" && d.trim() !== "");
  return cleaned.length > 0 ? cleaned : null;
}

/**
 * What the full event contributes to a row, for fields the summary lacks.
 * @param {object} event Full event record.
 * @returns {object} Summary-shaped fields.
 */
function eventContribution(event) {
  return {
    title: event.title ?? null,
    date: event.date ?? null,
    description: event.description ?? null,
    location: event.location ?? null,
    locationData: event.locationData ?? null,
    type: event.type ?? null,
    format: event.format ?? null,
    started: event.started === true,
    finished: event.finished === true,
    archived: event.archived === true,
    isFeatured: event.isFeatured === true,
    limit: event.limit ?? null,
    dstIndex: event.dstIndex ?? null,
    divisionsEnabled: event.divisionsEnabled === true,
    divisions: divisions(event),
    playerMode: event.playerMode ?? "singles",
    createdBy: event.createdBy ?? null,
    playerCount: playerCount(event),
  };
}

/**
 * What the app actually displays for a raw stored value.
 * @param {*} value Raw value, possibly missing.
 * @param {string} field Field name, for its default.
 * @returns {*} The displayed value.
 */
function rendered(value, field) {
  const fallback = READER_DEFAULTS[field];
  if (value === undefined || value === null) return fallback;
  if (typeof fallback === "boolean") return value === true;
  return value;
}

/** @param {*} a @param {*} b @returns {boolean} Deep equality. */
function same(a, b) {
  if (a === b) return true;
  if (typeof a === "object" && typeof b === "object") {
    return JSON.stringify(a) === JSON.stringify(b);
  }
  return false;
}

/**
 * Works out what one event needs, if anything.
 *
 * Compares what the row shows today, with both copies merged, against what it
 * would show from the summary alone. Any field where those differ is a gap
 * that has to be filled before the full-event read can go.
 * @param {object} event Full event record.
 * @param {object|undefined} summary Its summary, if any.
 * @returns {{gaps: object, conflicts: Array<object>}} Fields to write, and
 *   fields where the two copies disagree but the summary already wins.
 */
function assess(event, summary) {
  const contribution = eventContribution(event);
  const stored = summary || {};
  const gaps = {};
  const conflicts = [];

  for (const field of Object.keys(READER_DEFAULTS)) {
    const hasOwn = stored[field] !== undefined && stored[field] !== null;
    const today = rendered(hasOwn ? stored[field] : contribution[field], field);
    const afterwards = rendered(hasOwn ? stored[field] : undefined, field);

    if (!same(today, afterwards)) {
      gaps[field] = contribution[field];
      continue;
    }

    // The summary already provides this field and the app already shows it,
    // but the full event says something else. Pre-existing, and not this
    // script's to resolve.
    if (hasOwn && !same(rendered(stored[field], field), rendered(contribution[field], field))) {
      conflicts.push({
        field,
        summary: stored[field],
        event: contribution[field],
      });
    }
  }

  return { gaps, conflicts };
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
 * Checks every event and collects what needs writing.
 *
 * [fixPlayerCounts] additionally resets any player count that disagrees with
 * the roster. Off by default, and deliberately so: everything else here only
 * fills gaps, and overwriting a value the list already shows is a different
 * kind of act that should be asked for rather than assumed.
 * @param {object} events Full events keyed by id.
 * @param {object} summaries Summaries keyed by id.
 * @param {boolean} fixPlayerCounts Whether to correct stale counts too.
 * @returns {object} Corrections, plus what was found.
 */
function compare(events, summaries, fixPlayerCounts = false) {
  const corrections = {};
  const needFilling = [];
  const disagreements = [];
  const countsFixed = [];
  let ready = 0;

  for (const [eventId, event] of Object.entries(events)) {
    if (!event || typeof event !== "object") continue;

    const { gaps, conflicts } = assess(event, summaries[eventId]);
    const fields = Object.keys(gaps);

    if (fields.length === 0) {
      ready++;
    } else {
      needFilling.push({
        eventId,
        title: event.title,
        fields,
        noSummaryAtAll: !summaries[eventId],
      });
      for (const field of fields) {
        corrections[`${eventId}/${field}`] = gaps[field];
      }
    }

    if (conflicts.length > 0) {
      disagreements.push({ eventId, title: event.title, conflicts });

      if (fixPlayerCounts) {
        const stale = conflicts.find((c) => c.field === "playerCount");
        if (stale) {
          corrections[`${eventId}/playerCount`] = stale.event;
          countsFixed.push({
            title: event.title,
            from: stale.summary,
            to: stale.event,
          });
        }
      }
    }
  }

  const orphaned = Object.keys(summaries).filter((id) => !events[id]);
  return { corrections, needFilling, disagreements, countsFixed, ready, orphaned };
}

/**
 * Prints the report in plain language.
 * @param {object} result Output of {@link compare}.
 * @param {number} eventCount How many events were examined.
 */
function report(
  { needFilling, disagreements, countsFixed, ready, orphaned },
  eventCount,
) {
  const line = (s) => console.log(s);

  line("");
  line(`Looked at ${eventCount} events.`);
  line("");
  line(`  ${ready} rows would look exactly the same with no change.`);
  line(`  ${needFilling.length} rows would lose something, and need filling in.`);
  line(`  ${orphaned.length} summaries have no event left (left alone).`);

  if (needFilling.length > 0) {
    line("");
    line("Would lose something. These are what the corrections fix:");
    for (const item of needFilling.slice(0, 20)) {
      const note = item.noSummaryAtAll ? "  (no summary at all)" : "";
      line(`  ${item.title || "(untitled)"}${note}`);
      line(`    missing: ${item.fields.join(", ")}`);
    }
    if (needFilling.length > 20) {
      line(`  ...and ${needFilling.length - 20} more`);
    }
  }

  if (countsFixed.length > 0) {
    line("");
    line(`Player counts being corrected (${countsFixed.length}):`);
    for (const c of countsFixed) {
      line(`  ${c.title || "(untitled)"}: ${c.from} -> ${c.to}`);
    }
  }

  if (disagreements.length > 0) {
    line("");
    line(
      `Separately: ${disagreements.length} events where the two copies disagree.`,
    );
    line("The list already shows the summary's version, and still will.");
    line("Nothing below is changed. Shown so you know it exists:");
    for (const item of disagreements.slice(0, 10)) {
      line(`  ${item.title || "(untitled)"}`);
      for (const c of item.conflicts) {
        line(`    ${c.field}`);
        line(`      list shows:  ${JSON.stringify(c.summary)}`);
        line(`      event says:  ${JSON.stringify(c.event)}`);
      }
    }
    if (disagreements.length > 10) {
      line(`  ...and ${disagreements.length - 10} more`);
    }
  }
}

/** Reads the arguments, compares the two files, and writes corrections. */
function main() {
  const [eventsFile, summariesFile, ...rest] = process.argv.slice(2);
  if (!eventsFile || !summariesFile) {
    console.error(
      "Usage: node tool/fix_event_summaries.js <events.json> <summaries.json>\n         [--out corrections.json] [--fix-player-counts]",
    );
    process.exit(1);
  }

  const outIndex = rest.indexOf("--out");
  const outFile =
    outIndex !== -1 && rest[outIndex + 1]
      ? rest[outIndex + 1]
      : path.join(process.cwd(), "corrections.json");

  const fixPlayerCounts = rest.includes("--fix-player-counts");

  const events = load(eventsFile, "full events");
  const summaries = load(summariesFile, "summaries");

  const result = compare(events, summaries, fixPlayerCounts);
  report(result, Object.keys(events).length);

  const count = Object.keys(result.corrections).length;
  if (count === 0) {
    console.log("");
    console.log("Nothing needs filling in. Safe to stop reading full events.");
    return;
  }

  fs.writeFileSync(outFile, JSON.stringify(result.corrections, null, 2));
  console.log("");
  console.log(`Wrote ${count} field corrections to ${outFile}`);
  console.log("");
  console.log("Nothing has changed yet. To apply them:");
  console.log(`  firebase database:update /_singleEventsData ${outFile}`);
}

if (require.main === module) main();

module.exports = { assess, eventContribution, playerCount, divisions, compare };
