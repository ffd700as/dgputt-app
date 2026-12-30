# Backend: Firebase rules and Cloud Functions

How the app's data is protected, and what new code has to follow. Read this
before adding a database node, a Firestore collection, a Storage path or a
Cloud Function, or before changing who may read or write something.

## The principle

The app is not trusted. Anyone with an account can call the database directly
with the same rights as the app. So:

- **Rules decide who may read and write.** They live in the repo and are the
  source of truth: `database.rules.json` (Realtime Database),
  `firestore.rules`, `storage.rules`. Never edit rules in the Firebase console.
- **Anything rules cannot check is done in a Cloud Function** (`functions/`),
  which runs with admin rights after checking the caller.
- **Older app versions keep working.** Many users update late. A change that
  needs a new app version is made in two steps: first a backend that accepts
  both old and new apps, then, once old versions are gone, stricter rules.
  `_appConfig/minVersion` can force an update (see below).

## Projects and deploy

| Alias | Project | Used by |
| ----- | ------- | ------- |
| `dev` | `dgputt-dev` | `main_dev.dart`, testing |
| `prod` | `dgputt-e5c4f` | `main_prod.dart`, the stores |

Always deploy to `dev` and test there before `prod`:

```bash
firebase deploy --only database,firestore:rules,storage --project dev
firebase deploy --only functions:<name> --project dev
```

`scripts/copy-prod-to-dev.sh` copies prod data into dev for realistic tests.
Database-triggered functions must be listed in its `DB_TRIGGERS`.

## Rule tests

`rules-tests/` runs every rule against the Firebase emulators. Add a test for
every rule you add or change, and run them before deploying:

```bash
firebase emulators:exec --only database,firestore,storage --project demo-dgputt "npm --prefix rules-tests test"
```

## Where data lives and who may touch it

Realtime Database is the main database. Firestore holds courses, push tokens,
station templates and a few admin collections.

| Data | Read | Write |
| ---- | ---- | ----- |
| `_users/{uid}` (profile) | signed-in users | the user. `isAdmin`/`isTester` only by admins |
| `_usersPrivate/{uid}` (e-mail) | the user, app admins | the user |
| `_displayNames/{key}` → uid | signed-in users | claim a free name, release your own |
| `_puttChecks/{uid}` (TechDisc putt checks) | the user | the user |
| `_leagues/{id}` | signed-in users | league admins |
| `_leagues/{id}/events/{eventId}` | signed-in users | league admins; registered players only scores, matches, groups, pairs and round times, never settings (title, date, admins, PIN, format …) |
| `.../_players/{uid}` | signed-in users | the player (register, unregister); registered players (group scores) |
| `_single_events/{id}` | signed-in users | the event's admins; players as for league events |
| `_pinSecrets/{leagues\|single_events}/{id}` | admins of that league/event | admins of that league/event |
| `_competeMatches/ratings/{uid}` and rating audits | signed-in users | **Cloud Functions** (see below). Rules still accept writes from older app versions; new code must not rely on that |
| `_putterCatalog` (putter molds and plastics) | signed-in users | nobody (CLI, from `tool/putter_catalog.json`) |
| `_putters/{uid}`, `_puttLab/{uid}` (Putting Lab: battles, experiments, sessions) | the user | the user |
| `_users/{uid}/favouritePutter` (name of one putter, shown on the profile) | signed-in users | the user |
| `_appConfig` | everyone | nobody (console/CLI) |
| Storage `leagues/{id}/logo.jpg` | signed-in users | league admins (checked via Firestore `leagueAdmins/{id}`) |

App admins (`_users/{uid}/isAdmin: true`, and `admins/{uid}` in Firestore) may
run any league or event. Admin lists (`admins`) are arrays; rules check
indexes 0–19.

## Cloud Functions you must use

| Need | Use | Never |
| ---- | --- | ----- |
| Check an event/league PIN | callable `verifyEventPin({leagueId, eventId, pin})`. Standalone events use `leagueId: "__single_events__"`. | Read or compare the PIN in the app |
| Store or show a PIN for admins | `EventPinService` (`_pinSecrets`) | Rely on `pin` on the league/event (kept only for old app versions) |
| Rate a two-player match | `PlayerRatingService.applyRatingUpdate` → callable `applyMatchRating` | Write `_competeMatches/ratings` from the app |
| Rate a field event round | `FieldRatingService.applyFieldRatingUpdate` → callable `applyFieldRating` | Same |
| Store an e-mail | `_usersPrivate/{uid}/email` | `_users/{uid}/email` |
| Change a display name | `AuthService` / `DisplayNameService` (claims `_displayNames` in the same write) | Write `_users/{uid}/displayName` alone |
| Search users | callable `searchUsers` | Read all of `_users` |
| Delete a user | callable `deleteUser` (admins) | |

All callables check `context.auth`. Admin-only ones use `requireAdmin` in
`functions/helpers/authGuards.js`.

Rating maths exists twice: in the app (`lib/services/compete/rating/`) for
older versions and in `functions/helpers/rating/`. They must give the same
results. If you change one, change both, regenerate the vectors with
`node functions/helpers/rating/generateVectors.js` and run
`flutter test test/services/compete/rating_parity_test.dart`.

## Stations rounds in personal statistics

A Stations event whose format has `saveToStats` (needs a standard distance on
every station) saves each player's round to `_dgputt2/{uid}`, as Stormputt
does.

- `game` is the win condition plus a variant id made from the rules and
  stations, e.g. `stations_target0a1b2c3d4e5`. See
  `lib/models/station_variant.dart`. **Ids are permanent**: changing how they
  are made splits players' statistics.
- `score` is the result the win condition ranks on. Which ones are best when
  lowest is listed in `functions/helpers/statsGameRules.js`.
- `stations` holds the format as played and the round station by station.
- Global statistics add all formats of a win condition up under one name.
- Bracket matches, Stations and Stormputt, are saved when the match is
  confirmed, without tie-break stations. `statsSaved/{round}/{matchId}/{uid}`
  on the event marks what is saved, so confirming twice never counts twice. It
  holds the round's key while the save is under way, and turns `true` in the
  same write as the round. The match itself has `statsPending` until everyone
  is saved; until then Confirm stays available, also to the TD.
- A Cornhole match is `finished` as soon as the deciding score is entered, and
  `confirmed` once a player presses Save & Finish. The other phones then show
  Done, and only the TD can change the match.
- Classic and flex rounds get a `savingKey` next to `finished` in the event.
  It holds the key the round is stored under, and is removed in the same write
  as the round. A finished round that still has one is missing from the
  statistics: confirming again adds it, or the TD's "Save missing statistics".
- The `Incomplete` tag keeps a round's putts in the totals but its result out
  of the game's statistics: target or Gauntlet not finished, a bracket match
  that ended before the player's own round did, or a result shared by a
  doubles team.
- Deploy `updateStats` and `updateStatsOnDelete` before an app version that
  saves these rounds.

## Adding something new

1. **New database node or collection:** add rules for it (everything is closed
   unless a rule opens it), add rule tests, deploy rules to dev before the app
   uses it.
2. **Never open a whole node** (`.write` on `_leagues`, `_users` …). Rules
   cascade: a `.write` on a parent cannot be taken back by a child.
3. **Need a check rules cannot do** (secrets, values computed from other data,
   rate limits, other users' data)? Write a callable function, check
   `context.auth` and the caller's role, and validate every input.
4. **Do not read whole collections** from the app. Read by uid or id, or add a
   function.
5. **Changing what old app versions rely on:** keep the old path working (write
   both, or keep a function that moves data), and note the follow-up for when
   old versions are gone.

## Forced update

`_appConfig/minVersion/{ios,android}` holds the lowest supported app version
(`5.10.0` format). `AppVersionGate` in the app blocks older versions with an
update screen. If the config cannot be read the app lets the user in.

```bash
firebase database:set /_appConfig/minVersion --project prod --force --data '{"ios":"5.10.0","android":"5.10.0"}'
```
