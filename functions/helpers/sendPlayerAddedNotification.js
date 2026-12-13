/**
 * Cloud Function to tell a player that an admin added them to an event.
 *
 * Called from TD Tools > Add player after the player has been written to the
 * event. The caller must be an admin of the event, the player must already be
 * a real (non-dummy) player in it, and nobody is notified about adding
 * themselves.
 *
 * League events live at `_leagues/{leagueId}/events/{eventId}` and are
 * administered by the league's admins. Standalone single events use the
 * placeholder league id `__single_events__`, live at
 * `_single_events/{eventId}` and carry their own admins.
 *
 * @param {Object} data - The request data
 * @param {string} data.leagueId - The league ID, or `__single_events__`
 * @param {string} data.eventId - The event ID
 * @param {string} data.playerUid - The uid of the player who was added
 * @returns {Promise<Object>} Result with how many devices were reached
 */

const admin = require("./firebaseAdmin");

const STANDALONE_LEAGUE_ID = "__single_events__";

// Mirrors the app-wide admins in ActiveLeagueProvider, who may run TD Tools in
// any league.
const SUPER_ADMIN_UIDS = [
  "LvbYJaD4w3Uu3hCkfDQSQMvhdcA3",
  "2D2S7JrrhrVro16Rs2pIkGP5H8G3",
];

function adminUids(rawAdmins) {
  if (!rawAdmins) return [];
  return Object.values(rawAdmins).filter((uid) => typeof uid === "string");
}

async function sendPlayerAddedNotification(data, context) {
  if (!context.auth) {
    throw new Error("User must be authenticated.");
  }

  const { leagueId, eventId, playerUid } = data || {};
  if (!leagueId || !eventId || !playerUid) {
    throw new Error("Missing required fields: leagueId, eventId, playerUid");
  }

  const callerUid = context.auth.uid;
  if (callerUid === playerUid) {
    return { success: true, sent: 0, message: "Caller added themselves" };
  }

  const db = admin.database();
  const isStandalone = leagueId === STANDALONE_LEAGUE_ID;
  const eventPath = isStandalone
    ? `_single_events/${eventId}`
    : `_leagues/${leagueId}/events/${eventId}`;

  // 1. Verify the caller administers this event
  const adminsSnapshot = await db
    .ref(isStandalone ? `${eventPath}/admins` : `_leagues/${leagueId}/admins`)
    .once("value");
  const isAdmin =
    SUPER_ADMIN_UIDS.includes(callerUid) ||
    adminUids(adminsSnapshot.val()).includes(callerUid);
  if (!isAdmin) {
    throw new Error("User is not an admin of this event");
  }

  // 2. Verify the player is really in the event, so this cannot be used to
  // message arbitrary users
  const [playerSnapshot, titleSnapshot] = await Promise.all([
    db.ref(`${eventPath}/_players/${playerUid}`).once("value"),
    db.ref(`${eventPath}/title`).once("value"),
  ]);
  const player = playerSnapshot.val();
  if (!player) {
    throw new Error("Player is not registered in this event");
  }
  if (player.isDummy) {
    return { success: true, sent: 0, message: "Dummy player" };
  }

  const eventTitle = titleSnapshot.val() || "an event";
  let leagueTitle = null;
  if (!isStandalone) {
    const leagueTitleSnapshot = await db
      .ref(`_leaguesData/${leagueId}/title`)
      .once("value");
    leagueTitle = leagueTitleSnapshot.val() || null;
  }

  // 3. Get the player's FCM tokens
  const firestore = admin.firestore();
  const tokensSnapshot = await firestore
    .collection("users")
    .doc(playerUid)
    .collection("fcm_tokens")
    .get();
  const tokens = tokensSnapshot.docs
    .map((doc) => doc.data().token)
    .filter((token) => typeof token === "string" && token.length > 0);

  if (tokens.length === 0) {
    return { success: true, sent: 0, message: "No FCM tokens for player" };
  }

  // 4. Build the payload. League events open the event on tap through the
  // league handler. The app has no tap route for standalone events yet, so
  // those are sent as generic and simply open the app.
  const title = `✅ You were added to ${eventTitle}`;
  const body = isStandalone
    ? "Open dgputt to see the event."
    : `${leagueTitle || "League"}: tap to open the event.`;

  const dataPayload = isStandalone
    ? { type: "generic", entityId: eventId, eventId: eventId }
    : { type: "league_update", entityId: leagueId, eventId: eventId };

  const message = {
    notification: { title, body },
    data: {
      ...dataPayload,
      action: "player_added",
      title,
      body,
      click_action: "FLUTTER_NOTIFICATION_CLICK",
    },
    apns: {
      payload: {
        aps: {
          sound: "default",
          badge: 1,
          "content-available": 1,
        },
      },
    },
    android: {
      notification: {
        icon: "ic_notification",
        color: "#FF6B00",
        channelId: "league_events",
        sound: "default",
      },
      priority: "high",
    },
  };

  // 5. Send to every device, pruning tokens FCM no longer recognises
  const results = await Promise.all(
    tokens.map(async (token) => {
      try {
        await admin.messaging().send({ ...message, token });
        return true;
      } catch (error) {
        console.log(`Failed to send to ${playerUid}:`, error.message);
        if (
          error.code === "messaging/invalid-registration-token" ||
          error.code === "messaging/registration-token-not-registered"
        ) {
          try {
            const stale = await firestore
              .collection("users")
              .doc(playerUid)
              .collection("fcm_tokens")
              .where("token", "==", token)
              .get();
            await Promise.all(stale.docs.map((doc) => doc.ref.delete()));
          } catch (deleteError) {
            console.log("Could not delete invalid token:", deleteError.message);
          }
        }
        return false;
      }
    }),
  );

  const delivered = results.filter(Boolean).length;
  console.log(
    `Player-added notification for ${playerUid} in ${eventPath}: ${delivered}/${tokens.length} devices`,
  );
  return { success: true, sent: delivered > 0 ? 1 : 0, tokensDelivered: delivered };
}

module.exports = sendPlayerAddedNotification;
