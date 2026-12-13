/**
 * Checks for fix_event_summaries.js.
 *
 * Plain node, no test runner and no dependency:
 *   node tool/fix_event_summaries.check.js
 *
 * The cases here are the ones real data turned up. The first version of this
 * script assumed the full event was authoritative and overwrote summaries from
 * it. That was backwards: the app spreads the summary last, so the summary
 * already wins. Overwriting would have changed what people see, and would have
 * deleted a location from an event whose summary had one and whose event did
 * not. Those two cases are pinned below.
 */

const assert = require("assert");
const { assess, playerCount, divisions } = require("./fix_event_summaries");

let count = 0;
const check = (name, fn) => {
  fn();
  count++;
  console.log("  ok -", name);
};

console.log("counting players");
check("counts every roster entry including dummies", () =>
  assert.strictEqual(playerCount({ _players: { a: {}, b: { isDummy: true } } }), 2),
);
check("no roster is zero", () => assert.strictEqual(playerCount({}), 0));

console.log("reading divisions");
check("a list passes through", () =>
  assert.deepStrictEqual(divisions({ divisions: ["MPO", "FPO"] }), ["MPO", "FPO"]),
);
check("a map becomes a list", () =>
  assert.deepStrictEqual(divisions({ divisions: { 0: "MPO" } }), ["MPO"]),
);
check("none means none", () => assert.strictEqual(divisions({}), null));

console.log("filling gaps");
check("a missing field the event has is filled", () => {
  const { gaps } = assess({ title: "Night putts" }, { date: "2026-01-01" });
  assert.strictEqual(gaps.title, "Night putts");
});

check("a missing field the app already defaults to is left alone", () => {
  // The event says false and the summary has no such field. The app reads a
  // missing field as false, so the row is identical either way. This was 11 of
  // 12 apparent problems on the first real run.
  const { gaps } = assess({ divisionsEnabled: false }, { title: "x" });
  assert.ok(!("divisionsEnabled" in gaps));
});

check("a missing field the app would default differently is filled", () => {
  const { gaps } = assess({ divisionsEnabled: true }, { title: "x" });
  assert.strictEqual(gaps.divisionsEnabled, true);
});

check("a missing format is filled when it is not the default", () => {
  // A missing format reads as stormputt, so a cornhole event would change.
  const { gaps } = assess({ format: "cornhole" }, { title: "x" });
  assert.strictEqual(gaps.format, "cornhole");
});

check("a missing player count is filled from the roster", () => {
  const { gaps } = assess({ _players: { a: {}, b: {}, c: {} } }, { title: "x" });
  assert.strictEqual(gaps.playerCount, 3);
});

check("an event with no summary at all gets its meaningful fields", () => {
  const { gaps } = assess({ title: "Brand new", date: "2026-05-05" }, undefined);
  assert.strictEqual(gaps.title, "Brand new");
  assert.strictEqual(gaps.date, "2026-05-05");
});

console.log("never taking anything away");
check("a summary keeps a location its event does not have", () => {
  // Real case: one event's summary held Bergen and the event held nothing.
  // Overwriting from the event would have erased it.
  const summary = { locationData: { address: "Bergen, Norway" } };
  const { gaps } = assess({ title: "x" }, summary);
  assert.ok(!("locationData" in gaps));
});

check("a summary keeps its own value when the event disagrees", () => {
  const summary = { locationData: { address: "Cupertino" } };
  const event = { locationData: { address: "Mountain View" } };
  const { gaps, conflicts } = assess(event, summary);
  assert.ok(!("locationData" in gaps), "must not overwrite what the list shows");
  assert.strictEqual(conflicts.length, 1);
  assert.strictEqual(conflicts[0].field, "locationData");
});

check("a disagreement is reported rather than silently accepted", () => {
  const { conflicts } = assess({ started: true }, { started: false });
  assert.strictEqual(conflicts.length, 1);
  assert.strictEqual(conflicts[0].field, "started");
});

check("a stale player count is reported, not overwritten", () => {
  // Real case: a summary said 31 players, the roster held 3.
  const { gaps, conflicts } = assess(
    { _players: { a: {}, b: {}, c: {} } },
    { playerCount: 31 },
  );
  assert.ok(!("playerCount" in gaps));
  assert.strictEqual(conflicts[0].field, "playerCount");
});

console.log("leaving correct summaries alone");
check("a summary that already holds everything needs nothing", () => {
  const event = {
    title: "Done", date: "2026-02-02", format: "cornhole",
    playerMode: "doubles", _players: { a: {} },
  };
  const summary = {
    title: "Done", date: "2026-02-02", format: "cornhole",
    playerMode: "doubles", playerCount: 1,
  };
  const { gaps, conflicts } = assess(event, summary);
  assert.deepStrictEqual(gaps, {});
  assert.deepStrictEqual(conflicts, []);
});

check("fields the summary owns but the format does not define are untouched", () => {
  const { gaps } = assess({ title: "x" }, { title: "x", ratingEnabled: true });
  assert.ok(!("ratingEnabled" in gaps));
});

console.log(`\n${count} checks passed`);
