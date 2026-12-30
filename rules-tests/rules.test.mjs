import { readFileSync } from "node:fs";
import { after, before, beforeEach, describe, it } from "node:test";
import {
  assertFails,
  assertSucceeds,
  initializeTestEnvironment,
} from "@firebase/rules-unit-testing";

const root = new URL("../", import.meta.url);
const read = (file) => readFileSync(new URL(file, root), "utf8");

let env;

before(async () => {
  env = await initializeTestEnvironment({
    projectId: "demo-dgputt",
    database: { rules: read("database.rules.json"), host: "127.0.0.1", port: 9000 },
    firestore: { rules: read("firestore.rules"), host: "127.0.0.1", port: 8080 },
    storage: { rules: read("storage.rules"), host: "127.0.0.1", port: 9199 },
  });
});

after(async () => {
  await env?.cleanup();
});

// Users in the tests:
//   admin        app admin (isAdmin in _users, admins/{uid} in Firestore)
//   leagueAdmin  admin of league L1
//   eventAdmin   admin of single event S1
//   alice        registered in event E1 and S1
//   bob          another player, not registered
//   mallory      any signed-in user with no role
const rtdbSeed = {
  _usersPrivate: {
    alice: { email: "alice@example.com" },
  },
  _displayNames: {
    alice: "alice",
  },
  _users: {
    admin: { displayName: "Admin", isAdmin: true },
    alice: { displayName: "Alice", isAdmin: false },
    bob: { displayName: "Bob" },
  },
  _leagues: {
    L1: {
      title: "League 1",
      admins: ["leagueAdmin"],
      events: {
        E1: {
          title: "Event 1",
          _players: {
            alice: { name: "Alice" },
            bob2: { name: "Group mate" },
          },
        },
      },
    },
  },
  _leaguesData: { L1: { title: "League 1" } },
  _leagueEventsData: { L1: { E1: { title: "Event 1" } } },
  _single_events: {
    S1: { title: "Single 1", admins: ["eventAdmin"], _players: { alice: { name: "Alice" } } },
  },
  _singleEventsData: { S1: { title: "Single 1" } },
  _competeMatches: {
    ratings: { alice: { rating: 1000 } },
    matches: { M1: { player1: "alice", player2: "bob" } },
  },
  _matchChallenges: {
    C1: { challengerUid: "alice", opponentUid: "bob", status: "pending" },
  },
};

beforeEach(async () => {
  await env.clearDatabase();
  await env.clearFirestore();
  await env.withSecurityRulesDisabled(async (ctx) => {
    await ctx.database().ref().set(rtdbSeed);
    const fs = ctx.firestore();
    await fs.doc("admins/admin").set({ note: "app admin" });
    await fs.doc("courses/C1").set({ name: "Course" });
    await fs.doc("ShopClicks/aceshop").set({ clicks: 3 });
    await fs.doc("DeleteRequests/bob").set({ uid: "bob", handled: false });
    await fs.doc("users/alice/fcm_tokens/tokA").set({ token: "tokA" });
    await fs.doc("fcm_tokens/tokA").set({ userId: "alice" });
    await fs.doc("leagueAdmins/L1").set({ uids: { leagueAdmin: true } });
  });
});

const db = (uid) => env.authenticatedContext(uid).database();
const fsFor = (uid) => env.authenticatedContext(uid).firestore();

// ─────────────────────────── Realtime Database ───────────────────────────

describe("RTDB _appConfig", () => {
  it("is readable without signing in and writable by no client", async () => {
    await assertSucceeds(env.unauthenticatedContext().database().ref("_appConfig").get());
    await assertFails(db("admin").ref("_appConfig/minVersion/ios").set("9.9.9"));
  });
});

describe("RTDB _puttChecks", () => {
  it("a user can save and read their own putt checks", async () => {
    await assertSucceeds(db("alice").ref("_puttChecks/alice/P1").set({ distanceIndex: 3, date: 1 }));
    await assertSucceeds(db("alice").ref("_puttChecks/alice").get());
  });
  it("nobody else can read or write them", async () => {
    await assertFails(db("bob").ref("_puttChecks/alice").get());
    await assertFails(db("bob").ref("_puttChecks/alice/P1").set({ distanceIndex: 3, date: 1 }));
    await assertFails(env.unauthenticatedContext().database().ref("_puttChecks/alice").get());
    await assertFails(db("alice").ref("_puttChecks").get());
  });
});

describe("RTDB _users", () => {
  it("a user can update their own profile", async () => {
    await assertSucceeds(db("alice").ref("_users/alice/displayName").set("Alice B"));
  });
  it("a user cannot write another user's profile", async () => {
    await assertFails(db("bob").ref("_users/alice/displayName").set("hacked"));
  });
  it("a user cannot make themselves admin by writing isAdmin directly", async () => {
    await assertFails(db("alice").ref("_users/alice/isAdmin").set(true));
  });
  it("a user cannot make themselves admin by updating their node", async () => {
    await assertFails(db("alice").ref("_users/alice").update({ isAdmin: true }));
  });
  it("a user cannot make themselves tester", async () => {
    await assertFails(db("alice").ref("_users/alice/isTester").set(true));
  });
  it("a new user can create their node with isAdmin false", async () => {
    await assertSucceeds(db("newbie").ref("_users/newbie").set({ displayName: "N", isAdmin: false }));
  });
  it("a new user cannot create their node with isAdmin true", async () => {
    await assertFails(db("newbie").ref("_users/newbie").set({ displayName: "N", isAdmin: true }));
  });
  it("isAdmin is only set from the console, not from the app", async () => {
    await assertFails(db("admin").ref("_users/alice/isAdmin").set(true));
  });
});

describe("RTDB _usersPrivate (e-mail)", () => {
  it("a user can read and write their own private data", async () => {
    await assertSucceeds(db("alice").ref("_usersPrivate/alice").get());
    await assertSucceeds(db("alice").ref("_usersPrivate/alice/email").set("new@example.com"));
  });
  it("other users cannot read anyone's e-mail", async () => {
    await assertFails(db("bob").ref("_usersPrivate/alice").get());
    await assertFails(db("bob").ref("_usersPrivate").get());
  });
  it("admins can read e-mails", async () => {
    await assertSucceeds(db("admin").ref("_usersPrivate/alice").get());
    await assertSucceeds(db("admin").ref("_usersPrivate").get());
  });
  it("nobody can write another user's private data", async () => {
    await assertFails(db("bob").ref("_usersPrivate/alice/email").set("x@example.com"));
    await assertFails(db("admin").ref("_usersPrivate/alice/email").set("x@example.com"));
  });
});

describe("RTDB _displayNames", () => {
  it("anyone signed in can look up one name", async () => {
    await assertSucceeds(db("bob").ref("_displayNames/alice").get());
  });
  it("nobody can list all names", async () => {
    await assertFails(db("bob").ref("_displayNames").get());
  });
  it("a free name can be claimed in your own name", async () => {
    await assertSucceeds(db("bob").ref("_displayNames/bobby").set("bob"));
    await assertFails(db("bob").ref("_displayNames/someone").set("alice"));
  });
  it("a taken name cannot be claimed or released by someone else", async () => {
    await assertFails(db("bob").ref("_displayNames/alice").set("bob"));
    await assertFails(db("bob").ref("_displayNames/alice").remove());
  });
  it("a user can rename: release the old name, claim the new and update the profile in one write", async () => {
    await assertSucceeds(
      db("alice").ref().update({
        "_displayNames/alice": null,
        "_displayNames/alice b": "alice",
        "_users/alice/displayName": "Alice B",
      }),
    );
  });
  it("a rename to a taken name fails as a whole", async () => {
    await env.withSecurityRulesDisabled((ctx) => ctx.database().ref("_displayNames/bob").set("bob"));
    await assertFails(
      db("alice").ref().update({
        "_displayNames/alice": null,
        "_displayNames/bob": "alice",
        "_users/alice/displayName": "Bob",
      }),
    );
  });
  it("a new user can create profile, private data and name claim in one write", async () => {
    await assertSucceeds(
      db("newbie").ref().update({
        "_users/newbie": { uid: "newbie", displayName: "Newbie", isAdmin: false, isTester: false },
        "_usersPrivate/newbie/email": "newbie@example.com",
        "_displayNames/newbie": "newbie",
      }),
    );
  });
});

describe("RTDB _leagues", () => {
  it("nobody can wipe all leagues", async () => {
    await assertFails(db("mallory").ref("_leagues").remove());
    await assertFails(db("leagueAdmin").ref("_leagues").remove());
  });
  it("anyone signed in can read leagues", async () => {
    await assertSucceeds(db("mallory").ref("_leagues/L1").get());
  });
  it("a user can create a league with themselves as admin", async () => {
    await assertSucceeds(
      db("mallory").ref("_leagues/L2").set({ title: "Mine", admins: ["mallory"] }),
    );
  });
  it("a user cannot create a league owned by someone else", async () => {
    await assertFails(db("mallory").ref("_leagues/L2").set({ title: "X", admins: ["alice"] }));
  });
  it("a non-admin cannot edit or delete a league", async () => {
    await assertFails(db("mallory").ref("_leagues/L1/title").set("hacked"));
    await assertFails(db("alice").ref("_leagues/L1").remove());
    await assertFails(db("mallory").ref("_leagues/L1/admins/1").set("mallory"));
  });
  it("the league admin can edit and delete the league", async () => {
    await assertSucceeds(db("leagueAdmin").ref("_leagues/L1/title").set("New title"));
    await assertSucceeds(db("leagueAdmin").ref("_leagues/L1").remove());
  });
  it("the league admin can create an event with its summary in one update", async () => {
    await assertSucceeds(
      db("leagueAdmin").ref().update({
        "_leagues/L1/events/E2": { title: "Event 2" },
        "_leagueEventsData/L1/E2": { title: "Event 2" },
      }),
    );
  });
  it("a non-admin cannot create an event", async () => {
    await assertFails(db("mallory").ref("_leagues/L1/events/E2").set({ title: "Spam" }));
  });
});

describe("RTDB league events", () => {
  const e1 = "_leagues/L1/events/E1";
  it("a registered player can enter scores for a group mate", async () => {
    await assertSucceeds(db("alice").ref(`${e1}/_players/bob2/rounds/0/score`).set(12));
  });
  it("a registered player can update event fields (groups, pairing)", async () => {
    await assertSucceeds(db("alice").ref(e1).update({ "_groups/g1/members/alice": true }));
  });
  it("a registered player cannot delete the event", async () => {
    await assertFails(db("alice").ref(e1).remove());
  });
  it("an outsider can register themselves", async () => {
    await assertSucceeds(db("mallory").ref(`${e1}/_players/mallory`).set({ name: "M" }));
  });
  it("a player can unregister themselves", async () => {
    await assertSucceeds(db("alice").ref(`${e1}/_players/alice`).remove());
  });
  it("an outsider cannot register or change others", async () => {
    await assertFails(db("mallory").ref(`${e1}/_players/alice`).remove());
    await assertFails(db("mallory").ref(`${e1}/_players/bob2/rounds/0/score`).set(0));
  });
  it("an outsider cannot change event fields", async () => {
    await assertFails(db("mallory").ref(`${e1}/title`).set("hacked"));
  });
  it("a registered player cannot change the event's settings", async () => {
    await assertFails(db("alice").ref(`${e1}/title`).set("hacked"));
    await assertFails(db("alice").ref(e1).update({ registration: false }));
    await assertFails(db("alice").ref(`${e1}/admins`).set(["alice"]));
  });
  it("a registered player can start a flex event, but not move rounds", async () => {
    await assertSucceeds(db("alice").ref(e1).update({ currentRound: 1, started: true }));
    await assertFails(db("alice").ref(`${e1}/currentRound`).set(3));
  });
  it("an app admin can run any event", async () => {
    await assertSucceeds(db("admin").ref(`${e1}/rounds`).set(2));
    await assertSucceeds(db("admin").ref("_single_events/S1/rounds").set(2));
    await assertSucceeds(db("admin").ref("_pinSecrets/leagues/L1").set("1111"));
  });
  it("the league admin can change the event's settings", async () => {
    await assertSucceeds(db("leagueAdmin").ref(`${e1}/title`).set("New"));
  });
  it("the league admin can delete the event", async () => {
    await assertSucceeds(db("leagueAdmin").ref(e1).remove());
  });
});

describe("RTDB _single_events", () => {
  const s1 = "_single_events/S1";
  it("nobody can wipe all single events", async () => {
    await assertFails(db("mallory").ref("_single_events").remove());
  });
  it("a user can create a single event with themselves as admin", async () => {
    await assertSucceeds(db("mallory").ref("_single_events/S2").set({ title: "M", admins: ["mallory"] }));
  });
  it("the event admin can edit and delete", async () => {
    await assertSucceeds(db("eventAdmin").ref(`${s1}/title`).set("New"));
    await assertSucceeds(db("eventAdmin").ref(s1).remove());
  });
  it("a registered player can write in the event but not delete it", async () => {
    await assertSucceeds(db("alice").ref(`${s1}/_players/alice/rounds/0/score`).set(5));
    await assertFails(db("alice").ref(s1).remove());
  });
  it("an outsider cannot change event fields", async () => {
    await assertFails(db("mallory").ref(`${s1}/title`).set("hacked"));
  });
  it("a registered player cannot change the event's settings", async () => {
    await assertFails(db("alice").ref(`${s1}/title`).set("hacked"));
    await assertFails(db("alice").ref(`${s1}/isFeatured`).set(true));
    await assertSucceeds(db("alice").ref(`${s1}/matches/0/m1/score`).set(3));
  });
  it("only registered players mark bracket rounds as saved in statistics", async () => {
    await assertSucceeds(db("alice").ref(`${s1}/statsSaved/0/m-A01/alice`).set(true));
    await assertSucceeds(db("alice").ref("_leagues/L1/events/E1/statsSaved/0/m-A01/bob2").set(true));
    await assertFails(db("mallory").ref(`${s1}/statsSaved/0/m-A01/alice`).set(true));
  });
  it("a bracket round and its marker are saved together, and only once", async () => {
    const marker = `${s1}/statsSaved/0/m-A01/alice`;
    await assertSucceeds(db("alice").ref(marker).set("r-key"));
    const save = () => db("alice").ref().update({
      [marker]: true,
      "_dgputt2/alice/r-key": { game: "stations_score0a", score: 1 },
      "_dgputt2/_rounds/r-key": { game: "stations_score0a", score: 1, user: "alice" },
    });
    await assertSucceeds(save());
    await assertFails(save());
  });
  it("an outsider can register themselves", async () => {
    await assertSucceeds(db("mallory").ref(`${s1}/_players/mallory`).set({ name: "M" }));
  });
});

describe("RTDB PINs", () => {
  it("only admins of the league or event read and write its PIN", async () => {
    await assertSucceeds(db("leagueAdmin").ref("_pinSecrets/leagues/L1").set("1234"));
    await assertSucceeds(db("leagueAdmin").ref("_pinSecrets/leagues/L1").get());
    await assertFails(db("alice").ref("_pinSecrets/leagues/L1").get());
    await assertFails(db("mallory").ref("_pinSecrets/leagues/L1").set("0000"));
    await assertSucceeds(db("eventAdmin").ref("_pinSecrets/single_events/S1").set("4321"));
    await assertFails(db("alice").ref("_pinSecrets/single_events/S1").get());
  });
  it("PIN passes and attempts are written by the function only", async () => {
    await assertFails(db("alice").ref("_pinPasses/leagues/L1/alice").set(1));
    await assertFails(db("alice").ref("_pinAttempts/alice").remove());
  });
});

describe("RTDB summaries and caches", () => {
  it("nobody can wipe a whole summary node", async () => {
    await assertFails(db("mallory").ref("_leaguesData").remove());
    await assertFails(db("mallory").ref("_singleEventsData").remove());
  });
  it("viewers can still refresh a league's cached next event", async () => {
    await assertSucceeds(db("mallory").ref("_leaguesData/L1/nextEvent").set({ id: "E1" }));
  });
  it("event summaries can still be updated per event", async () => {
    await assertSucceeds(db("alice").ref("_singleEventsData/S1/started").set(true));
    await assertSucceeds(db("alice").ref("_leagueEventsData/L1/E1/started").set(true));
  });
});

describe("RTDB Putting Lab", () => {
  const putter = { mold: "discraft-luna", plastic: "discraft-jawbreaker", createdAt: 1 };
  const battle = {
    finishedAt: 1,
    distanceIndex: 4,
    plannedRounds: 20,
    rounds: 12,
    putters: { p1: 9, p2: 0, p3: 12 },
  };
  it("signed-in users read the catalog, nobody writes it", async () => {
    await assertSucceeds(db("mallory").ref("_putterCatalog").get());
    await assertFails(env.unauthenticatedContext().database().ref("_putterCatalog").get());
    await assertFails(db("alice").ref("_putterCatalog/molds/x").set({ name: "X" }));
    await assertFails(db("admin").ref("_putterCatalog/molds/x").set({ name: "X" }));
  });
  it("only the player reads and writes their putters", async () => {
    await assertSucceeds(db("alice").ref("_putters/alice/p1").set(putter));
    await assertSucceeds(db("alice").ref("_putters/alice").get());
    await assertSucceeds(db("alice").ref("_putters/alice/p1/retiredAt").set(2));
    await assertSucceeds(db("alice").ref("_putters/alice/p1/retiredAt").remove());
    await assertFails(db("bob").ref("_putters/alice").get());
    await assertFails(db("bob").ref("_putters/alice/p2").set(putter));
    await assertFails(db("alice").ref("_putters").get());
  });
  it("a putter needs a mold and a plastic, and nothing else", async () => {
    await assertFails(db("alice").ref("_putters/alice/p1").set({ ...putter, plastic: null }));
    await assertFails(db("alice").ref("_putters/alice/p1").set({ ...putter, mold: "" }));
    await assertFails(db("alice").ref("_putters/alice/p1").set({ ...putter, mold: "x".repeat(101) }));
    await assertFails(db("alice").ref("_putters/alice/p1").set({ ...putter, note: "x" }));
  });
  it("only the player reads and writes their battles", async () => {
    await assertSucceeds(db("alice").ref("_puttLab/alice/battles/b1").set(battle));
    // Saving again after a lost connection.
    await assertSucceeds(db("alice").ref("_puttLab/alice/battles/b1").set(battle));
    await assertSucceeds(db("alice").ref("_puttLab/alice/battles").get());
    await assertFails(db("bob").ref("_puttLab/alice/battles").get());
    await assertFails(db("bob").ref("_puttLab/alice/battles/b2").set(battle));
  });
  it("a battle that counts in Progress is saved with its round, once", async () => {
    const round = { game: "puttinglab", putts: 36, hits: 21, score: 21 };
    const save = {
      "_puttLab/alice/battles/b3": battle,
      "_dgputt2/alice/b3": round,
      "_dgputt2/_rounds/b3": { ...round, user: "alice" },
    };
    await assertSucceeds(db("alice").ref().update(save));
    await assertFails(db("alice").ref().update(save));
  });
  it("a player shows a favourite putter that others can read", async () => {
    const path = "_users/alice/favouritePutter";
    const favourite = { id: "p1", name: "Luna Jawbreaker" };
    await assertSucceeds(db("alice").ref(path).set(favourite));
    await assertSucceeds(db("bob").ref(path).get());
    await assertFails(db("bob").ref(path).set(favourite));
    await assertFails(db("alice").ref(path).set({ id: "p1", name: "" }));
    await assertFails(db("alice").ref(path).set({ ...favourite, extra: 1 }));
    await assertSucceeds(db("alice").ref(path).remove());
  });
  it("a putter can have a nickname", async () => {
    await assertSucceeds(db("alice").ref("_putters/alice/p1").set({ ...putter, nickname: "Old faithful" }));
    await assertFails(db("alice").ref("_putters/alice/p1/nickname").set("x".repeat(41)));
  });
  const experiment = {
    parameter: "putter",
    options: [{ name: "Luna", putter: "p1" }, { name: "Aviar", putter: "p2" }],
    distances: [4, 6],
    puttsPerSet: 5,
    order: "balancedSets",
    createdAt: 1,
    sealed: false,
    countInProgress: true,
    run: 1,
  };
  const session = {
    run: 1,
    startedAt: 1,
    finishedAt: 2,
    puttsPerSet: 5,
    options: "ABBA",
    distances: [4, 4, 4, 4],
    hits: [5, 0, 3, 4],
  };
  it("only the player reads and writes their experiments", async () => {
    const lab = db("alice").ref("_puttLab/alice");
    await assertSucceeds(lab.child("experiments/e1").set(experiment));
    await assertSucceeds(lab.child("sessions/e1/s1").set(session));
    await assertSucceeds(lab.get());
    const bob = db("bob").ref("_puttLab/alice");
    await assertFails(bob.get());
    await assertFails(bob.child("experiments/e2").set(experiment));
    await assertFails(bob.child("sessions/e1/s2").set(session));
    await assertFails(bob.update({ "experiments/e1": null, "sessions/e1": null }));
    await assertSucceeds(lab.update({ "experiments/e1": null, "sessions/e1": null }));
  });
  it("an experiment and its sessions must make sense", async () => {
    const e = db("alice").ref("_puttLab/alice/experiments/e1");
    const spin = { name: "Spin" };
    await assertSucceeds(e.set({ ...experiment, finished: true, options: Array(10).fill(spin) }));
    await assertFails(e.set({ ...experiment, options: Array(11).fill(spin) }));
    await assertFails(e.set({ ...experiment, options: [spin] }));
    await assertFails(e.set({ ...experiment, options: [spin, { name: "" }] }));
    await assertFails(e.set({ ...experiment, options: [spin, { ...spin, extra: 1 }] }));
    await assertFails(e.set({ ...experiment, finished: "yes" }));
    await assertFails(e.set({ ...experiment, distances: [4, 5, 6, 7] }));
    await assertFails(e.set({ ...experiment, distances: [12] }));
    await assertFails(e.set({ ...experiment, puttsPerSet: 11 }));
    await assertFails(e.set({ ...experiment, extra: 1 }));
    const s = db("alice").ref("_puttLab/alice/sessions/e1/s1");
    await assertFails(s.set({ ...session, hits: [6, 0, 3, 4] }));
    await assertFails(s.set({ ...session, options: "ABCK" }));
    await assertSucceeds(s.set({ ...session, options: "ABCJ" }));
    await assertFails(s.set({ ...session, extra: 1 }));
    // Several at once could skip the checks above.
    await assertFails(db("alice").ref("_puttLab/alice/sessions/e1").set({ s1: { hits: [99] } }));
  });
  it("a session is counted in Progress once", async () => {
    await assertSucceeds(db("alice").ref("_puttLab/alice/sessions/e1/s1").set(session));
    const round = { game: "puttinglab", putts: 20, hits: 12, score: 12 };
    const count = {
      "_puttLab/alice/sessions/e1/s1/counted": true,
      "_dgputt2/alice/s1": round,
      "_dgputt2/_rounds/s1": { ...round, user: "alice" },
    };
    await assertSucceeds(db("alice").ref().update(count));
    await assertFails(db("alice").ref().update(count));
  });
  it("a battle cannot have more hits than rounds, or unknown fields", async () => {
    const ref = db("alice").ref("_puttLab/alice/battles/b1");
    await assertFails(ref.set({ ...battle, putters: { p1: 13 } }));
    await assertFails(ref.set({ ...battle, putters: { p1: -1 } }));
    await assertFails(ref.set({ ...battle, putters: null }));
    await assertFails(ref.set({ ...battle, rounds: 21 }));
    await assertFails(ref.set({ ...battle, distanceIndex: 12 }));
    await assertFails(ref.set({ ...battle, extra: 1 }));
  });
  it("a battle can have several putts with each in a round", async () => {
    const ref = db("alice").ref("_puttLab/alice/battles/b6");
    await assertSucceeds(ref.set({ ...battle, puttsPerSet: 5, putters: { p1: 60, p2: 13 } }));
    await assertFails(ref.set({ ...battle, puttsPerSet: 5, putters: { p1: 61 } }));
    await assertFails(ref.set({ ...battle, puttsPerSet: 0 }));
    await assertFails(ref.set({ ...battle, puttsPerSet: 11 }));
  });
  it("a battle can be between other things than putters", async () => {
    const ref = db("alice").ref("_puttLab/alice/battles/b5");
    const stances = {
      ...battle,
      parameter: "stance",
      putters: { A: 9, B: 4 },
      names: { A: "Straddle", B: "Staggered" },
    };
    await assertSucceeds(ref.set(stances));
    await assertFails(ref.set({ ...stances, names: { A: "", B: "Staggered" } }));
    await assertFails(ref.set({ ...stances, names: { ...stances.names, C: "Knee" } }));
    await assertFails(ref.set({ ...stances, names: { A: "x".repeat(101) } }));
    await assertFails(ref.set({ ...stances, parameter: "x".repeat(41) }));
  });
});

describe("RTDB _competeMatches", () => {
  it("nobody can wipe compete matches or a whole section", async () => {
    await assertFails(db("mallory").ref("_competeMatches").remove());
    await assertFails(db("mallory").ref("_competeMatches/ratings").remove());
  });
  it("ratings for a player can still be written (both players are rated by the client)", async () => {
    await assertSucceeds(db("bob").ref("_competeMatches/ratings/alice/rating").set(1010));
  });
  it("a match can still be written", async () => {
    await assertSucceeds(db("alice").ref("_competeMatches/matches/M1/winner").set("alice"));
  });
});

describe("RTDB _matchChallenges", () => {
  it("the opponent can answer a challenge", async () => {
    await assertSucceeds(db("bob").ref("_matchChallenges/C1/status").set("accepted"));
  });
  it("an outsider cannot touch a challenge", async () => {
    await assertFails(db("mallory").ref("_matchChallenges/C1/status").set("declined"));
    await assertFails(db("mallory").ref("_matchChallenges").remove());
  });
  it("a challenge can only be created in your own name", async () => {
    await assertSucceeds(
      db("mallory").ref("_matchChallenges/C2").set({ challengerUid: "mallory", opponentUid: "bob" }),
    );
    await assertFails(
      db("mallory").ref("_matchChallenges/C3").set({ challengerUid: "alice", opponentUid: "bob" }),
    );
  });
});

// ─────────────────────────────── Firestore ───────────────────────────────

describe("Firestore", () => {
  it("courses are readable by anyone and writable by no client", async () => {
    await assertSucceeds(env.unauthenticatedContext().firestore().doc("courses/C1").get());
    await assertFails(fsFor("admin").doc("courses/C2").set({ name: "x" }));
  });
  it("push tokens are private to their owner", async () => {
    await assertSucceeds(fsFor("alice").doc("users/alice/fcm_tokens/tokB").set({ token: "tokB" }));
    await assertFails(fsFor("bob").doc("users/alice/fcm_tokens/tokA").get());
    await assertSucceeds(fsFor("alice").doc("fcm_tokens/tokB").set({ userId: "alice" }));
    await assertFails(fsFor("bob").doc("fcm_tokens/tokC").set({ userId: "alice" }));
    await assertFails(fsFor("bob").doc("fcm_tokens/tokA").get());
    await assertFails(fsFor("bob").collection("fcm_tokens").get());
  });
  it("shop clicks can be counted by anyone, read only by admins", async () => {
    await assertSucceeds(fsFor("alice").doc("ShopClicks/aceshop").update({ clicks: 4 }));
    await assertFails(fsFor("alice").doc("ShopClicks/aceshop").update({ other: true }));
    await assertFails(fsFor("alice").doc("ShopClicks/aceshop").get());
    await assertSucceeds(fsFor("admin").doc("ShopClicks/aceshop").get());
  });
  it("delete requests: own create, admin handles", async () => {
    await assertSucceeds(fsFor("alice").doc("DeleteRequests/alice").set({ uid: "alice" }));
    await assertFails(fsFor("mallory").doc("DeleteRequests/alice").set({ uid: "alice" }));
    await assertFails(fsFor("mallory").doc("DeleteRequests/bob").get());
    await assertSucceeds(fsFor("admin").collection("DeleteRequests").get());
    await assertSucceeds(fsFor("admin").doc("DeleteRequests/bob").update({ handled: true }));
  });
  it("global station templates: read for all, write for admins", async () => {
    const path = "_leaguestations/globalTemplates/items/T1";
    await assertFails(fsFor("alice").doc(path).set({ name: "x" }));
    await assertSucceeds(fsFor("admin").doc(path).set({ name: "x" }));
    await assertSucceeds(fsFor("alice").doc(path).get());
  });
  it("own station templates are private", async () => {
    await assertSucceeds(fsFor("alice").doc("_leaguestations/users/alice/T1").set({ name: "a" }));
    await assertFails(fsFor("bob").doc("_leaguestations/users/alice/T1").get());
  });
  it("the admins list cannot be changed or listed from the app", async () => {
    await assertFails(fsFor("mallory").doc("admins/mallory").set({}));
    await assertFails(fsFor("mallory").collection("admins").get());
  });
  it("mirrored league admins are not readable or writable from the app", async () => {
    await assertFails(fsFor("leagueAdmin").doc("leagueAdmins/L1").get());
    await assertFails(fsFor("mallory").doc("leagueAdmins/L1").set({ uids: { mallory: true } }));
  });
  it("anything else is closed", async () => {
    await assertFails(fsFor("alice").doc("somethingElse/x").set({ a: 1 }));
    await assertFails(fsFor("alice").doc("UserData/bob").get());
  });
});

// ──────────────────────────────── Storage ────────────────────────────────

describe("Storage", () => {
  const png = new Uint8Array([137, 80, 78, 71]);
  const storageFor = (uid) => env.authenticatedContext(uid).storage();
  it("a league admin can upload a logo image", async () => {
    await assertSucceeds(
      storageFor("leagueAdmin").ref("leagues/L1/logo.jpg").put(png, { contentType: "image/jpg" }),
    );
  });
  it("only league admins and app admins change a mirrored league's logo", async () => {
    await assertSucceeds(
      storageFor("admin").ref("leagues/L1/logo.jpg").put(png, { contentType: "image/jpg" }),
    );
    await assertFails(
      storageFor("alice").ref("leagues/L1/logo.jpg").put(png, { contentType: "image/jpg" }),
    );
    await assertFails(storageFor("alice").ref("leagues/L1/logo.jpg").delete());
    await assertSucceeds(storageFor("leagueAdmin").ref("leagues/L1/logo.jpg").delete());
  });
  it("a new league that is not mirrored yet can get its first logo", async () => {
    await assertSucceeds(
      storageFor("alice").ref("leagues/NEW/logo.jpg").put(png, { contentType: "image/jpg" }),
    );
  });
  it("non-images and other paths are refused", async () => {
    await assertFails(
      storageFor("alice").ref("leagues/L1/logo.jpg").put(png, { contentType: "text/html" }),
    );
    await assertFails(
      storageFor("alice").ref("other/file.jpg").put(png, { contentType: "image/jpg" }),
    );
  });
  it("logos are not readable without signing in", async () => {
    await assertFails(env.unauthenticatedContext().storage().ref("leagues/L1/logo.jpg").getMetadata());
  });
});
