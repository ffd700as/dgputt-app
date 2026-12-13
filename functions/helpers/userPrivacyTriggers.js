const admin = require("./firebaseAdmin");
const { displayNameKey } = require("./displayNameKey");

/**
 * Keeps /_displayNames in step with /_users/{uid}/displayName.
 *
 * New app versions claim the name themselves in the same write, so for them
 * this finds everything already in place. Older versions only write the name
 * to /_users, and this claims it for them. A name another user already owns
 * is left with its owner (and logged), since an older app cannot be stopped
 * from writing it.
 */
async function syncDisplayNameClaim(change, context) {
  const uid = context.params.uid;
  const db = admin.database();
  const beforeKey = displayNameKey(change.before.val());
  const afterKey = displayNameKey(change.after.val());
  if (beforeKey === afterKey) return null;

  if (beforeKey) {
    await db.ref(`/_displayNames/${beforeKey}`).transaction((current) =>
      current === uid ? null : current,
    );
  }

  if (afterKey) {
    const result = await db
      .ref(`/_displayNames/${afterKey}`)
      .transaction((current) => (current == null ? uid : current));
    const owner = result.snapshot.val();
    if (owner !== uid) {
      console.warn(
        `Display name "${change.after.val()}" for ${uid} is already claimed by ${owner}`,
      );
    }
  }
  return null;
}

/**
 * Moves an e-mail written to /_users/{uid}/email (by older app versions) to
 * /_usersPrivate/{uid}/email, which only the user and admins can read.
 */
async function moveEmailToPrivate(change, context) {
  if (!change.after.exists()) return null;
  const uid = context.params.uid;
  await admin.database().ref().update({
    [`/_usersPrivate/${uid}/email`]: change.after.val(),
    [`/_users/${uid}/email`]: null,
  });
  return null;
}

module.exports = { syncDisplayNameClaim, moveEmailToPrivate };
