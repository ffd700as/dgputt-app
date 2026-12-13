/**
 * Checks for build_league_next_events.js.
 *
 * Plain node, no test runner and no dependency:
 *   node tool/build_league_next_events.check.js
 *
 * The first check is the one that matters. This script writes records the app
 * then maintains and reads, so the two have to agree on which event wins and
 * what the record holds. Rather than trusting a copied field list, it reads
 * the real one out of `SingleEventInstance.toDataJson`.
 */

const assert = require("assert");
const fs = require("fs");
const path = require("path");
const {
  DEFAULT_WINDOW_DAYS,
  isUpcoming,
  pickCachedEvent,
  nextEventFor,
  formatValue,
  divisions,
  build,
} = require("./build_league_next_events");

let count = 0;
const check = (name, fn) => {
  fn();
  count++;
  console.log("  ok -", name);
};

const now = new Date("2026-09-21T12:00:00");
const day = (offset) => {
  const date = new Date(now);
  date.setDate(date.getDate() + offset);
  return date.toISOString();
};

console.log("agreeing with the app");
check("the payload carries every field toDataJson writes", () => {
  const dart = fs.readFileSync(
    path.join(__dirname, "../lib/models/single_event_models.dart"),
    "utf8",
  );
  const block = dart.match(
    /Map<String, dynamic> toDataJson\(\) \{\s*return \{([\s\S]*?)\n {4}\};/,
  );
  assert.ok(block, "could not find toDataJson in single_event_models.dart");
  const dartKeys = [...block[1].matchAll(/'([a-zA-Z]+)':/g)].map((m) => m[1]);
  assert.ok(dartKeys.length > 10, `only found ${dartKeys.length} Dart fields`);

  // Everything the event has, so the optional fields appear too.
  const payload = nextEventFor("e1", {
    title: "Round 1",
    date: day(3),
    locationData: { displayName: "Ekeberg", lat: 59.9, lng: 10.7 },
    divisions: ["MPO"],
  });
  for (const key of dartKeys) {
    assert.ok(key in payload, `payload is missing ${key}`);
  }
  // Plus the two the leagues page needs that a summary does not carry.
  assert.ok(
    "id" in payload && "checkIn" in payload && "registration" in payload,
  );
});

console.log("picking which event to cache");
check("prefers the soonest upcoming event", () => {
  const best = pickCachedEvent(
    {
      later: { date: day(30) },
      soonest: { date: day(2) },
      past: { date: day(-5) },
    },
    now,
  );
  assert.strictEqual(best.id, "soonest");
});

check("falls back to the most recent past event", () => {
  const best = pickCachedEvent(
    { old: { date: day(-400) }, recent: { date: day(-12) } },
    now,
  );
  assert.strictEqual(best.id, "recent");
});

check("an event earlier today still counts as upcoming", () => {
  assert.strictEqual(isUpcoming(new Date("2026-09-21T09:00:00"), now), true);
  assert.strictEqual(isUpcoming(new Date("2026-09-20T23:59:00"), now), false);
});

check("a league with no usable dates gives nothing", () => {
  assert.strictEqual(pickCachedEvent({}, now), null);
  assert.strictEqual(
    pickCachedEvent({ a: { title: "No date" }, b: { date: "rubbish" } }, now),
    null,
  );
});

console.log("building the payload");
check("splits stormputt on its putt count, as the app does", () => {
  assert.strictEqual(formatValue({ format: "stormputt" }), "stormputt");
  assert.strictEqual(formatValue({ format: "stormputt18" }), "stormputt18");
  assert.strictEqual(
    formatValue({ format: "stormputt", stormPuttPutts: 18 }),
    "stormputt18",
  );
  assert.strictEqual(formatValue({ format: "cornhole" }), "cornhole");
  assert.strictEqual(formatValue({}), "stormputt");
});

check("normalises divisions the way _parseDivisions does", () => {
  assert.deepStrictEqual(divisions([" mpo ", "FPO", "mpo", "TOOLONG"]), [
    "MPO",
    "FPO",
    "TOOL",
  ]);
  assert.deepStrictEqual(divisions(null), []);
});

check("counts the roster when the event stores no count", () => {
  const payload = nextEventFor("e1", {
    date: day(1),
    _players: { a: {}, b: {} },
  });
  assert.strictEqual(payload.playerCount, 2);
});

check("leaves locationData out when the event has none", () => {
  const payload = nextEventFor("e1", { date: day(1) });
  assert.ok(!("locationData" in payload));
  assert.ok(!("divisions" in payload));
});

console.log("building the update file");
check("writes only the nextEvent child, never the whole league", () => {
  const { updates } = build(
    { l1: { title: "Bergen", events: { e1: { date: day(4) } } } },
    {},
    now,
  );
  assert.deepStrictEqual(Object.keys(updates), ["l1/nextEvent"]);
});

check("leaves a league the app has already cached alone", () => {
  const leagues = { l1: { title: "Bergen", events: { e1: { date: day(4) } } } };
  const stored = { l1: { nextEvent: { id: "e9" } } };

  const gaps = build(leagues, stored, now);
  assert.strictEqual(Object.keys(gaps.updates).length, 0);
  assert.strictEqual(gaps.skipped.length, 1);

  const forced = build(leagues, stored, now, { rebuild: true });
  assert.strictEqual(Object.keys(forced.updates).length, 1);
});

check(
  "separates upcoming leagues from ones living off their last event",
  () => {
    const { upcoming, historic, eventless } = build(
      {
        live: { title: "Live", events: { e1: { date: day(7) } } },
        dormant: { title: "Dormant", events: { e1: { date: day(-30) } } },
        empty: { title: "Empty", events: {} },
      },
      {},
      now,
    );
    assert.strictEqual(upcoming.length, 1);
    assert.strictEqual(historic.length, 1);
    assert.strictEqual(eventless, 1);
  },
);

check(
  "leaves a long-dead league uncached, since absent already means dormant",
  () => {
    const leagues = {
      dead: { title: "Dead", events: { e1: { date: day(-400) } } },
    };

    const scoped = build(leagues, {}, now);
    assert.strictEqual(Object.keys(scoped.updates).length, 0);
    assert.strictEqual(scoped.tooOld.length, 1);

    const everything = build(leagues, {}, now, { windowDays: null });
    assert.strictEqual(Object.keys(everything.updates).length, 1);
  },
);

check("the window matches LeagueActivityService.activeWindow in Dart", () => {
  const dart = fs.readFileSync(
    path.join(__dirname, "../lib/services/league/league_activity_service.dart"),
    "utf8",
  );
  const match = dart.match(
    /static const Duration activeWindow = Duration\(days: (\d+)\)/,
  );
  assert.ok(
    match,
    "could not find activeWindow in league_activity_service.dart",
  );
  assert.strictEqual(Number(match[1]), DEFAULT_WINDOW_DAYS);
});

console.log("");
console.log(`${count} checks passed`);
