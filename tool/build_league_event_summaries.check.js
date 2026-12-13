/**
 * Checks for build_league_event_summaries.js.
 *
 * Plain node, no test runner and no dependency:
 *   node tool/build_league_event_summaries.check.js
 *
 * The first check is the one that matters. This script writes summaries that
 * the app then maintains, so the two have to agree on what a summary holds. If
 * they drift, this writes records the app partly overwrites, or leaves out a
 * field the app expects and a league page renders wrong. Rather than trusting
 * a copied list, it reads the real one out of the Dart source.
 */

const assert = require("assert");
const fs = require("fs");
const path = require("path");
const {
  summaryFor,
  differingFields,
  playerCount,
  build,
  SUMMARY_KEYS,
} = require("./build_league_event_summaries");

let count = 0;
const check = (name, fn) => {
  fn();
  count++;
  console.log("  ok -", name);
};

console.log("agreeing with the app");
check("the key list matches EventSummaryMirror.summaryKeys in Dart", () => {
  const dart = fs.readFileSync(
    path.join(__dirname, "../lib/services/league/event_summary_mirror.dart"),
    "utf8",
  );
  const block = dart.match(
    /static const Set<String> summaryKeys = <String>\{([\s\S]*?)\};/,
  );
  assert.ok(block, "could not find summaryKeys in the Dart source");
  const dartKeys = [...block[1].matchAll(/'([^']+)'/g)].map((m) => m[1]);
  assert.deepStrictEqual(
    [...SUMMARY_KEYS].sort(),
    [...dartKeys].sort(),
    "this script and EventSummaryMirror disagree on what a summary holds",
  );
});

console.log("building a summary");
const event = {
  title: "StormPutt #4",
  date: "2026-10-01T18:00:00.000",
  location: "Oslo",
  format: "cornhole",
  type: "classic",
  playerMode: "doubles",
  finished: true,
  currentRound: 3,
  seasonId: "s1",
  limit: 32,
  _players: { a: {}, b: {}, c: {} },
  matches: { 0: { m: {} } },
  bracket: {},
  _messages: { x: {} },
  rr: { epochSize: 4 },
};

check("copies the fields a card and its section need", () => {
  const s = summaryFor(event);
  assert.strictEqual(s.title, "StormPutt #4");
  assert.strictEqual(s.format, "cornhole");
  assert.strictEqual(s.finished, true);
  assert.strictEqual(s.currentRound, 3);
  assert.strictEqual(s.seasonId, "s1");
});

check("derives the player count from the roster", () =>
  assert.strictEqual(summaryFor(event).playerCount, 3),
);

check("leaves out everything that makes an event big", () => {
  const s = summaryFor(event);
  for (const key of ["_players", "matches", "bracket", "_messages", "rr"]) {
    assert.ok(!(key in s), `${key} leaked into the summary`);
  }
});

check("holds exactly the agreed keys, no more and no fewer", () =>
  assert.deepStrictEqual(Object.keys(summaryFor(event)).sort(), [...SUMMARY_KEYS].sort()),
);

const bare = summaryFor({});
check("a bare event defaults its booleans to false", () =>
  assert.deepStrictEqual(
    [bare.started, bare.finished, bare.archived, bare.divisionsEnabled],
    [false, false, false, false],
  ),
);
check("a bare event starts at round zero, not null", () =>
  assert.strictEqual(bare.currentRound, 0),
);
check("a bare event counts nobody", () =>
  assert.strictEqual(bare.playerCount, 0),
);
check("counting an empty roster", () =>
  assert.strictEqual(playerCount({ _players: null }), 0),
);

console.log("deciding what to write");
check("an event with no summary needs every field", () =>
  assert.deepStrictEqual(
    differingFields(undefined, summaryFor(event)).sort(),
    [...SUMMARY_KEYS].sort(),
  ),
);
check("an identical summary needs nothing", () =>
  assert.deepStrictEqual(differingFields(summaryFor(event), summaryFor(event)), []),
);
check("absent and null are the same thing", () => {
  const expected = summaryFor({ title: "x" });
  const stored = { ...expected };
  delete stored.description;
  assert.deepStrictEqual(differingFields(stored, expected), []);
});
check("a stale player count is rebuilt, unlike the single events tool", () => {
  // Nothing reads a league summary yet and the event is the source, so here
  // the event wins. For single events the summary is what the app shows, so
  // there the summary wins. The difference is deliberate.
  const expected = summaryFor(event);
  const stored = { ...expected, playerCount: 99 };
  assert.deepStrictEqual(differingFields(stored, expected), ["playerCount"]);
});

console.log("walking the leagues");
check("reports created, unchanged and orphaned separately", () => {
  const leagues = {
    lg1: { title: "League One", events: { e1: event, e2: { title: "Second" } } },
  };
  const stored = { lg1: { e2: summaryFor({ title: "Second" }), gone: { title: "?" } } };
  const result = build(leagues, stored);
  assert.strictEqual(result.events, 2);
  assert.strictEqual(result.created.length, 1);
  assert.strictEqual(result.unchanged, 1);
  assert.deepStrictEqual(result.orphaned, ["lg1/gone"]);
  assert.ok("lg1/e1" in result.corrections);
  assert.ok(!("lg1/e2" in result.corrections));
  assert.strictEqual(result.corrections["lg1/e1"].title, "StormPutt #4");
});

check("a league with no events contributes nothing", () =>
  assert.strictEqual(build({ lg1: { title: "Empty" } }, {}).events, 0),
);

// The Cloud Function keeps the same summaries current after this has built
// them. If the two disagreed, every event the function touched would flip
// between two shapes.
const trigger = require("../functions/helpers/syncLeagueEventSummary");

console.log("agreeing with the Cloud Function");
check("the function carries the same keys", () =>
  assert.deepStrictEqual([...trigger.SUMMARY_KEYS].sort(), [...SUMMARY_KEYS].sort()),
);

check("the function builds the same summary", () => {
  const sample = {
    title: "StormPutt #4",
    date: "2026-10-01T19:00:00.000",
    started: true,
    currentRound: 2,
    _players: { a: {}, b: {}, c: {} },
    matches: { m1: {} },
  };
  assert.deepStrictEqual(trigger.summaryFor(sample), summaryFor(sample));
  assert.deepStrictEqual(trigger.summaryFor({}), summaryFor({}));
});

check("a created event gets a summary", () =>
  assert.strictEqual(trigger.decide(null, { title: "New" }).action, "set"),
);

check("a deleted event loses its summary", () =>
  assert.strictEqual(trigger.decide({ title: "Old" }, null).action, "remove"),
);

check("a score write leaves the summary alone", () => {
  const before = { title: "E", currentRound: 1, _players: { a: {} } };
  const after = { ...before, matches: { m1: { score: 11 } } };
  assert.strictEqual(trigger.decide(before, after).action, "skip");
});

check("a player joining updates the count", () => {
  const before = { title: "E", _players: { a: {} } };
  const after = { title: "E", _players: { a: {}, b: {} } };
  const result = trigger.decide(before, after);
  assert.strictEqual(result.action, "set");
  assert.strictEqual(result.summary.playerCount, 2);
});

check("finishing an event is written", () => {
  const result = trigger.decide({ title: "E" }, { title: "E", finished: true });
  assert.strictEqual(result.action, "set");
  assert.strictEqual(result.summary.finished, true);
});

console.log(`\n${count} checks passed`);
