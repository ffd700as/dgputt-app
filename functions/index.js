const functions = require("firebase-functions/v1");
const updateStats = require("./helpers/updateStats");
const updateJYLYRating = require("./helpers/updateJYLYRating");
const updateStatsOnDelete = require("./helpers/updateStatsOnDelete");
const updateMonthlyStats = require("./helpers/updateMonthlyStats");
const sendVerificationEmail = require("./helpers/sendVerificationEmail");
const searchUsers = require("./helpers/searchUsers");
const transitionMatchChallenge = require("./helpers/transitionMatchChallenge");
const deleteUser = require("./helpers/deleteUser");
const createCourseWithMainLayout = require("./helpers/createCourseWithMainLayout");
const createLayout = require("./helpers/createLayout");
const updateLayoutStatus = require("./helpers/updateLayoutStatus");
const updateLayout = require("./helpers/updateLayout");
const startRoundWithLayoutSnapshot = require("./helpers/startRoundWithLayoutSnapshot");
const sendLeagueEventNotification = require("./helpers/sendLeagueEventNotification");
const sendNewRoundNotification = require("./helpers/sendNewRoundNotification");
const sendEventMessage = require("./helpers/sendEventMessage");
const sendPlayerAddedNotification = require("./helpers/sendPlayerAddedNotification");
const syncLeagueEventSummary = require("./helpers/syncLeagueEventSummary");
const {
  syncDisplayNameClaim,
  moveEmailToPrivate,
} = require("./helpers/userPrivacyTriggers");
const { mirrorLeagueAdmins } = require("./helpers/mirrorLeagueAdmins");
const verifyEventPin = require("./helpers/verifyEventPin");
const {
  applyMatchRating,
  applyFieldRating,
} = require("./helpers/rating/ratingCallables");

exports.updateStats = functions.database
  .ref("/_dgputt2/{uid}/{roundId}")
  .onCreate((snapshot, context) => {
    const round = snapshot.val();

    if (!round || !round.putts) {
      console.log("Round not found or putts not found. Ignoring.");
      return null;
    }

    return updateStats("_totalStats", snapshot, context, (a, b) => a + b);
  });

exports.updateJYLYRating = functions.database
  .ref("/_totalStats/user/{uid}/advancedGameStats/jyly/rounds/{roundId}")
  .onWrite((change, context) => {
    // Check if the trigger was due to a creation
    if (change.before.exists() && !change.after.exists()) {
      // This is a deletion
      return updateJYLYRating("_totalStats", change.before, context);
    } else if (!change.before.exists() && change.after.exists()) {
      // This is a creation
      return updateJYLYRating("_totalStats", change.after, context);
    }
    return null;
  });

exports.updateStatsOnDelete = functions.database
  .ref("/_dgputt2/{uid}/{roundId}")
  .onUpdate(async (change, context) => {
    return updateStatsOnDelete(change, context);
  });

exports.updateMonthlyStats = functions
  .runWith({ memory: "2GB", timeoutSeconds: 540 })
  .pubsub.schedule("0 12 1 * *")
  .timeZone("Etc/UTC")
  .onRun((context) => {
    return updateMonthlyStats(context);
  });

exports.sendVerificationEmail = functions.https.onCall((data, context) => {
  return sendVerificationEmail(data, context);
});

exports.searchUsers = functions
  .runWith({ memory: "1GB", timeoutSeconds: 60 })
  .https.onCall((data, context) => {
    return searchUsers(data, context);
  });

exports.transitionMatchChallenge = functions
  .runWith({ memory: "1GB", timeoutSeconds: 60 })
  .https.onCall((data, context) => {
    return transitionMatchChallenge(data, context);
  });

exports.deleteUser = functions.https.onCall(async (data, context) => {
  return await deleteUser(data, context);
});

exports.createCourseWithMainLayout = functions.https.onCall(
  async (data, context) => {
    return await createCourseWithMainLayout(data, context);
  },
);

exports.createLayout = functions.https.onCall(async (data, context) => {
  return await createLayout(data, context);
});

exports.updateLayoutStatus = functions.https.onCall(async (data, context) => {
  return await updateLayoutStatus(data, context);
});

exports.updateLayout = functions.https.onCall(async (data, context) => {
  return await updateLayout(data, context);
});

exports.startRoundWithLayoutSnapshot = functions.https.onCall(
  async (data, context) => {
    return await startRoundWithLayoutSnapshot(data, context);
  },
);

// Send push notification when a new event is created in a league
exports.sendLeagueEventNotification = functions.database
  .ref("/_leagues/{leagueId}/events/{eventId}")
  .onCreate((snapshot, context) => {
    return sendLeagueEventNotification(snapshot, context);
  });

// Send push notification when a new round starts
exports.sendNewRoundNotification = functions.database
  .ref("/_leagues/{leagueId}/events/{eventId}")
  .onUpdate((change, context) => {
    return sendNewRoundNotification(change, context);
  });

// Keep a league event's summary in step with the event, including writes from
// app builds that predate summaries
exports.syncLeagueEventSummary = functions.database
  .ref("/_leagues/{leagueId}/events/{eventId}")
  .onWrite((change, context) => {
    return syncLeagueEventSummary(change, context);
  });

// Send custom message to all registered players in an event (called by admins)
exports.sendEventMessage = functions.https.onCall(async (data, context) => {
  return await sendEventMessage(data, context);
});

// Tell a player an admin added them to an event (called from TD Tools)
exports.sendPlayerAddedNotification = functions.https.onCall(
  async (data, context) => {
    return await sendPlayerAddedNotification(data, context);
  },
);

// Keep /_displayNames in step with display names written to /_users,
// including by app versions that do not claim names themselves
exports.syncDisplayNameClaim = functions.database
  .ref("/_users/{uid}/displayName")
  .onWrite((change, context) => {
    return syncDisplayNameClaim(change, context);
  });

// Move e-mails written to /_users by older app versions to /_usersPrivate
exports.moveUserEmailToPrivate = functions.database
  .ref("/_users/{uid}/email")
  .onWrite((change, context) => {
    return moveEmailToPrivate(change, context);
  });

// Copy league admins to Firestore, where storage.rules can check them
// before a league logo is uploaded or deleted
exports.mirrorLeagueAdmins = functions.database
  .ref("/_leagues/{leagueId}/admins")
  .onWrite((change, context) => {
    return mirrorLeagueAdmins(change, context);
  });

// Check the PIN for registering to a league or standalone event
exports.verifyEventPin = functions.https.onCall((data, context) => {
  return verifyEventPin(data, context);
});

// Rate a finished two-player match (cornhole, sevens, JYLY)
exports.applyMatchRating = functions.https.onCall((data, context) => {
  return applyMatchRating(data, context);
});

// Rate one round of a finished field event (Stormputt, Stations)
exports.applyFieldRating = functions
  .runWith({ timeoutSeconds: 180 })
  .https.onCall((data, context) => {
    return applyFieldRating(data, context);
  });
