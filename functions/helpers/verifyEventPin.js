const admin = require("./firebaseAdmin");
const functions = require("firebase-functions");
const { requireAuth } = require("./authGuards");

// The id the app uses for events that do not belong to a league. Their PIN
// lives on the event itself, in /_single_events/{eventId}.
const STANDALONE_LEAGUE_ID = "__single_events__";
const MAX_FAILURES = 5;
const LOCK_MS = 15 * 60 * 1000;

const isKey = (value) =>
  typeof value === "string" && value.length > 0 && !/[.#$[\]/]/.test(value);

/**
 * Checks a PIN for registering to an event, so the app never needs to read
 * the PIN itself.
 *
 * League events use the league's PIN; standalone events use their own. The
 * PIN is read from /_pinSecrets (admins only), falling back to the public
 * copy on the league or event that older app versions still use.
 *
 * On success the caller gets a pass in /_pinPasses/{kind}/{id}/{uid}. Once
 * older app versions are gone, the rules will only let a player register to
 * a PIN-protected event with a pass (fase 4).
 *
 * After MAX_FAILURES wrong PINs the caller has to wait LOCK_MS, so the
 * 10 000 possible four-digit PINs cannot simply be tried one by one.
 *
 * @param {{leagueId: string, eventId: string, pin: string}} data
 * @return {Promise<{ok: boolean}>}
 */
async function verifyEventPin(data, context) {
  const uid = requireAuth(context);
  const { leagueId, eventId, pin } = data || {};
  if (!isKey(leagueId) || !isKey(eventId) || typeof pin !== "string") {
    throw new functions.https.HttpsError(
      "invalid-argument",
      "leagueId, eventId and pin are required.",
    );
  }

  const standalone = leagueId === STANDALONE_LEAGUE_ID;
  const kind = standalone ? "single_events" : "leagues";
  const id = standalone ? eventId : leagueId;
  const ownerPath = standalone ? `/_single_events/${id}` : `/_leagues/${id}`;

  const db = admin.database();
  const passRef = db.ref(`/_pinPasses/${kind}/${id}/${uid}`);
  const attemptsRef = db.ref(`/_pinAttempts/${uid}/${kind}_${id}`);

  const [usePinSnap, secretSnap, publicPinSnap, attemptsSnap] =
    await Promise.all([
      db.ref(`${ownerPath}/usePin`).get(),
      db.ref(`/_pinSecrets/${kind}/${id}`).get(),
      db.ref(`${ownerPath}/pin`).get(),
      attemptsRef.get(),
    ]);

  // No PIN on this league or event: nothing to check.
  if (usePinSnap.val() !== true) {
    await passRef.set(admin.database.ServerValue.TIMESTAMP);
    return { ok: true };
  }

  const now = Date.now();
  const attempts = attemptsSnap.val() || {};
  if (
    (attempts.failures || 0) >= MAX_FAILURES &&
    now - (attempts.lastFailure || 0) < LOCK_MS
  ) {
    throw new functions.https.HttpsError(
      "resource-exhausted",
      "Too many wrong PINs. Try again later.",
    );
  }

  const secret = secretSnap.exists() ? secretSnap.val() : publicPinSnap.val();
  const expected = secret == null ? "" : String(secret).trim();

  if (expected !== "" && pin.trim() === expected) {
    await Promise.all([
      passRef.set(admin.database.ServerValue.TIMESTAMP),
      attemptsRef.remove(),
    ]);
    return { ok: true };
  }

  const expired = now - (attempts.lastFailure || 0) >= LOCK_MS;
  await attemptsRef.set({
    failures: (expired ? 0 : attempts.failures || 0) + 1,
    lastFailure: now,
  });
  return { ok: false };
}

module.exports = verifyEventPin;
