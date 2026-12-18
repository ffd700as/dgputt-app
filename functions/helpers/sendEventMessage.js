/**
 * Cloud Function to send a custom notification to all registered players in an event.
 *
 * Called by league admins from the TD Tools section.
 *
 * @param {Object} data - The request data
 * @param {string} data.leagueId - The league ID
 * @param {string} data.eventId - The event ID
 * @param {string} data.title - Notification title
 * @param {string} data.body - Notification body message
 * @returns {Promise<Object>} Result with success count
 */

const admin = require("./firebaseAdmin");
const { getPushTargetsForUsers, sendToTargets } = require("./push");

async function sendEventMessage(data, context) {
  // Verify user is authenticated
  if (!context.auth) {
    throw new Error("User must be authenticated to send event messages.");
  }

  const { leagueId, eventId, title, body } = data;

  if (!leagueId || !eventId || !title || !body) {
    throw new Error("Missing required fields: leagueId, eventId, title, body");
  }

  const callerUid = context.auth.uid;

  console.log(
    `User ${callerUid} sending message to event ${eventId} in league ${leagueId}`,
  );

  try {
    // 1. Verify the caller is an admin of this league
    const leagueSnapshot = await admin
      .database()
      .ref(`_leagues/${leagueId}`)
      .once("value");

    const leagueData = leagueSnapshot.val();
    if (!leagueData) {
      throw new Error("League not found");
    }

    // admins is stored as an array in RTDB, so values are the user IDs
    const adminsList = leagueData.admins
      ? Object.values(leagueData.admins)
      : [];
    const isAdmin = adminsList.includes(callerUid);

    console.log(
      `Admins list: ${JSON.stringify(adminsList)}, caller: ${callerUid}, isAdmin: ${isAdmin}`,
    );

    if (!isAdmin) {
      throw new Error("User is not an admin of this league");
    }

    // 2. Store the message in the database
    const messagesRef = admin
      .database()
      .ref(`_leagues/${leagueId}/events/${eventId}/_messages`);
    const newMessageRef = messagesRef.push();
    const messageId = newMessageRef.key;
    const messageTimestamp = Date.now();

    await newMessageRef.set({
      id: messageId,
      title: title,
      body: body,
      senderUid: callerUid,
      timestamp: messageTimestamp,
    });

    console.log(`Message stored with ID: ${messageId}`);

    // 3. Get event data and registered players
    const eventSnapshot = await admin
      .database()
      .ref(`_leagues/${leagueId}/events/${eventId}`)
      .once("value");

    const eventData = eventSnapshot.val();
    if (!eventData) {
      throw new Error("Event not found");
    }

    const eventTitle = eventData.title || "Event";
    const playersData = eventData._players;

    console.log(
      `Event "${eventTitle}" has _players: ${playersData ? Object.keys(playersData).length : 0} entries`,
    );

    if (!playersData) {
      console.log("No _players data found - returning early");
      return { success: true, sent: 0, message: "No players registered" };
    }

    // 3. Get user IDs of registered players (excluding dummy players and the sender)
    const registeredPlayerIds = Object.entries(playersData)
      .filter(([uid, playerData]) => !playerData.isDummy && uid !== callerUid)
      .map(([uid]) => uid);

    console.log(
      `After filtering (excluding dummies and sender ${callerUid}): ${registeredPlayerIds.length} players`,
    );

    if (registeredPlayerIds.length === 0) {
      console.log("No other players after filtering - returning early");
      return { success: true, sent: 0, message: "No other players to notify" };
    }

    console.log(
      `Found ${registeredPlayerIds.length} players to send message to.`,
    );

    // 4. Filter to players who have tdMessages enabled (parallel lookup)
    const settingsPromises = registeredPlayerIds.map(async (userId) => {
      try {
        const settingsSnapshot = await admin
          .database()
          .ref(`_userNotificationSettings/${userId}/tdMessages`)
          .once("value");

        // Default to true if not set
        const enabled = settingsSnapshot.exists()
          ? settingsSnapshot.val() === true
          : true;

        return enabled ? userId : null;
      } catch (err) {
        // On error, include user (fail open)
        return userId;
      }
    });

    const settingsResults = await Promise.all(settingsPromises);
    const eligibleUserIds = settingsResults.filter((id) => id !== null);

    if (eligibleUserIds.length === 0) {
      console.log("No players have tdMessages enabled - returning early");
      return {
        success: true,
        sent: 0,
        message: "No players have TD messages enabled",
      };
    }

    console.log(
      `Found ${eligibleUserIds.length} players with tdMessages enabled.`,
    );

    // 5. Get league title for the notification
    const leagueDataSnapshot = await admin
      .database()
      .ref(`_leaguesData/${leagueId}`)
      .once("value");

    const leagueTitle = leagueDataSnapshot.val()?.title || "League";

    // 6. Get push targets (FIDs and tokens) for these users
    const targets = await getPushTargetsForUsers(eligibleUserIds);

    if (targets.length === 0) {
      console.log("No FCM tokens found for any players - returning early");
      return {
        success: true,
        sent: 0,
        message: "No FCM tokens found for players",
      };
    }

    console.log(`Found ${targets.length} FCM tokens to send notifications to.`);

    // 7. Build the notification payload
    const message = {
      notification: {
        title: `📢 ${title}`,
        body: body,
      },
      data: {
        type: "league_update",
        entityId: leagueId,
        eventId: eventId,
        messageId: messageId,
        action: "admin_message",
        title: `📢 ${title}`,
        body: body,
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

    // 7. Send notifications to all devices, pruning dead ones
    const results = await sendToTargets(targets, message);
    const successCount = results.filter((r) => r.success).length;

    // Count unique users who received the message (not tokens/devices)
    const usersNotified = new Set(
      results.filter((r) => r.success).map((r) => r.uid),
    ).size;

    console.log(
      `Admin message complete: ${successCount}/${targets.length} tokens successful, ${usersNotified} unique users`,
    );

    return {
      success: true,
      sent: usersNotified,
      tokensDelivered: successCount,
      total: eligibleUserIds.length,
      message: `Message sent to ${usersNotified} ${usersNotified === 1 ? "player" : "players"}`,
    };
  } catch (error) {
    console.error("Error sending admin message:", error);
    throw new Error(error.message || "Failed to send message");
  }
}

module.exports = sendEventMessage;
