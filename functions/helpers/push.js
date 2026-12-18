/**
 * Shared push sending for every function that notifies a user.
 *
 * A user's devices are the docs in Firestore `users/{uid}/fcm_tokens`. Two
 * kinds live there side by side while apps move from FCM registration tokens
 * to Firebase Installation IDs (FIDs):
 *
 *   { type: "fid", fid: "<FID>", ... }   sent with `{ fid }`
 *   { token: "<registration token>", ... } (no type) sent with `{ token }`
 *
 * The kind comes only from `type`. Identifiers are opaque strings: never guess
 * the kind from their length or format.
 *
 * When FCM says an identifier is dead, its doc is deleted from
 * `users/{uid}/fcm_tokens` and from the global `fcm_tokens` collection. Once a
 * device registers an FID, FCM answers its old token with UNREGISTERED, so the
 * old token doc is pruned on the next send and the device is not notified twice.
 */

const admin = require("./firebaseAdmin");

// Error codes meaning the identifier will never work again.
// `invalid-argument` is left out on purpose: FCM also uses it for a bad
// payload, and pruning on it could delete every device of every user.
const DEAD_TARGET_CODES = new Set([
  "messaging/registration-token-not-registered",
  "messaging/invalid-registration-token",
  "messaging/installation-id-not-registered",
]);

function tokensCollection(uid) {
  return admin.firestore().collection("users").doc(uid).collection("fcm_tokens");
}

/**
 * Reads the push targets of one user.
 *
 * @param {string} uid
 * @returns {Promise<Array<{uid: string, docId: string, kind: "fid"|"token", id: string}>>}
 */
async function getPushTargets(uid) {
  const snapshot = await tokensCollection(uid).get();
  const targets = [];
  snapshot.forEach((doc) => {
    const data = doc.data() || {};
    const kind = data.type === "fid" ? "fid" : "token";
    const id = kind === "fid" ? data.fid : data.token;
    if (typeof id === "string" && id.length > 0) {
      targets.push({ uid, docId: doc.id, kind, id });
    }
  });
  return targets;
}

/**
 * Deletes a dead target from both token collections.
 */
async function removeTarget({ uid, docId }) {
  const firestore = admin.firestore();
  try {
    await Promise.all([
      tokensCollection(uid).doc(docId).delete(),
      firestore.collection("fcm_tokens").doc(docId).delete(),
    ]);
    console.log(`🗑️ Removed invalid push target for user ${uid}`);
  } catch (error) {
    console.log(
      `Could not delete invalid push target for user ${uid}:`,
      error.message,
    );
  }
}

/**
 * Sends one message to each target and prunes the dead ones.
 *
 * @param {Array} targets - From getPushTargets
 * @param {Object} message - FCM message without a target
 * @returns {Promise<Array<{uid: string, success: boolean, error?: string}>>}
 *   One result per target, in the same order.
 */
async function sendToTargets(targets, message) {
  const messaging = admin.messaging();
  return Promise.all(
    targets.map(async (target) => {
      const addressed =
        target.kind === "fid"
          ? { ...message, fid: target.id }
          : { ...message, token: target.id };
      try {
        await messaging.send(addressed);
        console.log(`✅ Push sent to user ${target.uid} (${target.kind})`);
        return { uid: target.uid, success: true };
      } catch (error) {
        console.log(
          `❌ Failed to send push to user ${target.uid} (${target.kind}):`,
          error.message,
        );
        if (DEAD_TARGET_CODES.has(error.code)) {
          await removeTarget(target);
        }
        return { uid: target.uid, success: false, error: error.message };
      }
    }),
  );
}

/**
 * Reads the targets of several users, skipping (and logging) any user whose
 * targets cannot be read.
 *
 * @param {string[]} uids
 * @returns {Promise<Array>} All targets, flattened
 */
async function getPushTargetsForUsers(uids) {
  const perUser = await Promise.all(
    uids.map(async (uid) => {
      try {
        return await getPushTargets(uid);
      } catch (error) {
        console.log(
          `Could not fetch push targets for user ${uid}:`,
          error.message,
        );
        return [];
      }
    }),
  );
  return perUser.flat();
}

module.exports = {
  getPushTargets,
  getPushTargetsForUsers,
  sendToTargets,
  DEAD_TARGET_CODES,
};
