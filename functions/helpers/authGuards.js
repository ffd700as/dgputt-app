const admin = require("./firebaseAdmin");
const functions = require("firebase-functions");

/**
 * Throws unless the callable was invoked by a signed-in user.
 * @return {string} the caller's uid
 */
function requireAuth(context) {
  if (!context || !context.auth || !context.auth.uid) {
    throw new functions.https.HttpsError(
      "unauthenticated",
      "You must be signed in.",
    );
  }
  return context.auth.uid;
}

/**
 * Throws unless the caller is signed in and has isAdmin === true in
 * /_users/{uid}. Relies on the database rules preventing users from setting
 * isAdmin on themselves.
 * @return {Promise<string>} the caller's uid
 */
async function requireAdmin(context) {
  const uid = requireAuth(context);
  const snap = await admin.database().ref(`/_users/${uid}/isAdmin`).get();
  if (snap.val() !== true) {
    throw new functions.https.HttpsError("permission-denied", "Admins only.");
  }
  return uid;
}

module.exports = { requireAuth, requireAdmin };
