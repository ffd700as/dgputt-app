/**
 * Cloud Function helper to send push notifications when a new event is created in a league.
 *
 * Flow:
 * 1. Trigger on new event creation in _leagues/{leagueId}/events/{eventId}
 * 2. Fetch all users who have this league as a favorite from _leagueFavorites/{leagueId}
 * 3. Filter to users who have newEventsInFavorites enabled in _userNotificationSettings
 * 4. Get FCM tokens for those users from Firestore users/{userId}/fcm_tokens
 * 5. Send FCM notification with deep link payload
 */

const admin = require("./firebaseAdmin");

/**
 * Sends push notifications to users who have favorited a league when a new event is created.
 *
 * @param {Object} snapshot - Firebase database snapshot of the created event
 * @param {Object} context - Firebase functions context with path parameters
 * @returns {Promise<void>}
 */
async function sendLeagueEventNotification(snapshot, context) {
  const { leagueId, eventId } = context.params;
  const eventData = snapshot.val();

  if (!eventData) {
    console.log("No event data found, skipping notification.");
    return null;
  }

  // Moved in from another league by LeagueTransferService. Not a new event,
  // so the league's followers must not be told about it as one.
  if (eventData.transferredFrom) {
    console.log(
      `Event ${eventId} moved from league ${eventData.transferredFrom}, skipping notification.`,
    );
    return null;
  }

  const eventTitle = eventData.title || "New Event";
  const eventDate = eventData.date || eventData.startTime;

  console.log(`New event created: ${eventTitle} in league ${leagueId}`);

  try {
    // 1. Get league info for the notification
    const leagueSnapshot = await admin
      .database()
      .ref(`_leaguesData/${leagueId}`)
      .once("value");

    const leagueData = leagueSnapshot.val();
    const leagueTitle = leagueData?.title || "League";

    // 2. Find all users who have favorited this league (using inverted index)
    const favoritesSnapshot = await admin
      .database()
      .ref(`_leagueFavorites/${leagueId}`)
      .once("value");

    const favoritesData = favoritesSnapshot.val();
    if (!favoritesData) {
      console.log(`No users have favorited league ${leagueId}.`);
      return null;
    }

    // Get all user IDs who favorited this league
    const favoritedUserIds = Object.keys(favoritesData);

    if (favoritedUserIds.length === 0) {
      console.log(`No users have favorited league ${leagueId}.`);
      return null;
    }

    console.log(
      `Found ${favoritedUserIds.length} users who favorited this league.`,
    );

    // 3. Filter to users who have newEventsInFavorites enabled
    const eligibleUserIds = [];
    for (const userId of favoritedUserIds) {
      try {
        const settingsSnapshot = await admin
          .database()
          .ref(`_userNotificationSettings/${userId}/newEventsInFavorites`)
          .once("value");

        // Default to true if not set
        const enabled = settingsSnapshot.exists()
          ? settingsSnapshot.val() === true
          : true;

        if (enabled) {
          eligibleUserIds.push(userId);
        }
      } catch (err) {
        // On error, include user (fail open)
        eligibleUserIds.push(userId);
      }
    }

    if (eligibleUserIds.length === 0) {
      console.log(`No users have newEventsInFavorites enabled.`);
      return null;
    }

    console.log(
      `Found ${eligibleUserIds.length} users with newEventsInFavorites enabled.`,
    );

    // 4. Get FCM tokens from Firestore for these users
    const firestore = admin.firestore();
    const tokens = [];

    for (const userId of eligibleUserIds) {
      try {
        const tokensSnapshot = await firestore
          .collection("users")
          .doc(userId)
          .collection("fcm_tokens")
          .get();

        tokensSnapshot.forEach((doc) => {
          const tokenData = doc.data();
          if (tokenData.token) {
            tokens.push({
              token: tokenData.token,
              userId: userId,
            });
          }
        });
      } catch (err) {
        console.log(
          `Could not fetch FCM tokens for user ${userId}:`,
          err.message,
        );
      }
    }

    if (tokens.length === 0) {
      console.log("No valid FCM tokens found for favorited users.");
      return null;
    }

    console.log(`Found ${tokens.length} FCM tokens to send notifications to.`);

    // 4. Build the notification payload
    const formattedDate = eventDate ? formatEventDate(eventDate) : "";
    const bodyText = formattedDate
      ? `${eventTitle} - ${formattedDate}`
      : eventTitle;

    // FCM message with data payload for deep linking
    const message = {
      notification: {
        title: `📅 ${leagueTitle}`,
        body: bodyText,
      },
      data: {
        // These fields are used by the app for navigation
        type: "league_update",
        entityId: leagueId,
        eventId: eventId,
        action: "event_created",
        title: `📅 ${leagueTitle}`,
        body: bodyText,
        // Click action for foreground handling
        click_action: "FLUTTER_NOTIFICATION_CLICK",
      },
      // iOS specific settings
      apns: {
        payload: {
          aps: {
            sound: "default",
            badge: 1,
            "content-available": 1,
          },
        },
      },
      // Android specific settings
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

    // 5. Send notifications to all tokens
    const sendPromises = tokens.map(async ({ token, userId }) => {
      try {
        await admin.messaging().send({
          ...message,
          token: token,
        });
        console.log(`✅ Notification sent to user ${userId}`);
        return { success: true, userId };
      } catch (error) {
        console.log(`❌ Failed to send to user ${userId}:`, error.message);

        // If token is invalid, remove it from Firestore
        if (
          error.code === "messaging/invalid-registration-token" ||
          error.code === "messaging/registration-token-not-registered"
        ) {
          try {
            // Find and delete the invalid token
            const tokenQuery = await firestore
              .collection("users")
              .doc(userId)
              .collection("fcm_tokens")
              .where("token", "==", token)
              .get();

            const deletePromises = tokenQuery.docs.map((doc) =>
              doc.ref.delete(),
            );
            await Promise.all(deletePromises);
            console.log(`🗑️ Removed invalid token for user ${userId}`);
          } catch (deleteError) {
            console.log(`Could not delete invalid token:`, deleteError.message);
          }
        }

        return { success: false, userId, error: error.message };
      }
    });

    const results = await Promise.all(sendPromises);
    const successCount = results.filter((r) => r.success).length;
    console.log(
      `Notifications complete: ${successCount}/${tokens.length} successful`,
    );

    return null;
  } catch (error) {
    console.error("Error sending league event notifications:", error);
    return null;
  }
}

/**
 * Format event date for display in notification
 * @param {string} dateString - ISO date string or other date format
 * @returns {string} Formatted date string
 */
function formatEventDate(dateString) {
  try {
    const date = new Date(dateString);
    if (isNaN(date.getTime())) return "";

    const options = {
      weekday: "short",
      month: "short",
      day: "numeric",
      hour: "2-digit",
      minute: "2-digit",
    };
    return date.toLocaleDateString("en-US", options);
  } catch {
    return "";
  }
}

module.exports = sendLeagueEventNotification;
