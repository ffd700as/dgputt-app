const admin = require("./firebaseAdmin");

/**
 * Turns the admins value of a league (a list in the app, which the database
 * may return as an array or an object with index keys) into { uid: true }.
 */
function adminMap(value) {
  const list = Array.isArray(value)
    ? value
    : value && typeof value === "object"
      ? Object.values(value)
      : [];
  const uids = {};
  for (const uid of list) {
    if (typeof uid === "string" && uid.trim()) uids[uid] = true;
  }
  return uids;
}

/**
 * Mirrors /_leagues/{leagueId}/admins to Firestore leagueAdmins/{leagueId}.
 *
 * Storage rules cannot read the Realtime Database, but they can read
 * Firestore. storage.rules uses this copy to let only league admins change a
 * league's logo. When the admins (or the whole league) are removed, the
 * document is kept with an empty list, so the league stays closed.
 */
async function mirrorLeagueAdmins(change, context) {
  const leagueId = context.params.leagueId;
  // Firestore does not allow ids like __name__. The app uses
  // __single_events__ as a placeholder, and it is not a real league.
  if (/^__.*__$/.test(leagueId)) return null;
  await admin
    .firestore()
    .collection("leagueAdmins")
    .doc(leagueId)
    .set({ uids: adminMap(change.after.val()) });
  return null;
}

module.exports = { mirrorLeagueAdmins, adminMap };
