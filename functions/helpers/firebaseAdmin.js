// The one place that initialises the Admin SDK. Every helper gets the services
// from here.
//
// firebase-admin 14 removed the legacy namespace (`admin.database()`,
// `admin.firestore()`, `admin.database.ServerValue` ...) in favour of the
// modular entry points. This module keeps that namespace shape on top of the
// modular API, so the helpers did not all have to be rewritten in one go.
const { initializeApp, getApps } = require("firebase-admin/app");
const { getAuth } = require("firebase-admin/auth");
const { getDatabase, ServerValue } = require("firebase-admin/database");
const { getFirestore } = require("firebase-admin/firestore");
const { getMessaging } = require("firebase-admin/messaging");

if (getApps().length === 0) {
  initializeApp();
}

const database = () => getDatabase();
database.ServerValue = ServerValue;

module.exports = {
  auth: () => getAuth(),
  database,
  firestore: () => getFirestore(),
  messaging: () => getMessaging(),
};
