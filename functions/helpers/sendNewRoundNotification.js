/**
 * Cloud Function helper to send push notifications when a new round starts.
 * Only sends notifications for FLEX events (classic/team events have everyone
 * physically present, so no push notifications needed).
 *
 * Flow:
 * 1. Trigger on update to _leagues/{leagueId}/events/{eventId}
 * 2. Check if currentRound increased
 * 3. Skip if not a flex event (classic/team events don't need notifications)
 * 4. Skip if resuming from pause (currentRound went 0→N but started was already true)
 * 5. Deduplication: Check _notificationsSent to prevent duplicate notifications
 * 6. Get registered players for this event (excluding dummy, DNF, DNS players)
 * 7. Filter to users who have newRoundsInEvents enabled in _userNotificationSettings
 * 8. Send FCM notification with deep link payload
 */

const admin = require("./firebaseAdmin");
const { getPushTargetsForUsers, sendToTargets } = require("./push");

/**
 * Sends push notifications when a new round starts in a league event.
 * Only sends to users who are registered for the event.
 *
 * @param {Object} change - Firebase database change object (before/after)
 * @param {Object} context - Firebase functions context with path parameters
 * @returns {Promise<void>}
 */
async function sendNewRoundNotification(change, context) {
  const { leagueId, eventId } = context.params;

  const before = change.before.val();
  const after = change.after.val();

  const previousRound = before?.currentRound || 0;
  const currentRound = after?.currentRound || 0;
  const wasStarted = before?.started || false;
  const eventType = after?.type || "classic";

  // Only trigger when currentRound increases
  if (currentRound <= previousRound) {
    console.log(
      `New round condition not met. previousRound: ${previousRound}, currentRound: ${currentRound}`,
    );
    return null;
  }

  // Skip if this is a resume from pause (not a new round)
  // Resume = currentRound goes from 0 to positive, but event was already started
  if (previousRound === 0 && wasStarted) {
    console.log(
      `Event resuming from pause, not a new round. Skipping notification.`,
    );
    return null;
  }

  // Only send notifications for flex events
  // Classic/team events have everyone physically present, so no push notifications needed
  if (eventType !== "flex") {
    console.log(
      `Skipping new round notification for ${eventType} event (only flex events get notifications).`,
    );
    return null;
  }

  // Deduplication: Check if we already sent a notification for this round
  const dedupeRef = admin
    .database()
    .ref(`_notificationsSent/${leagueId}/${eventId}/lastRoundNotified`);

  const lastNotifiedSnapshot = await dedupeRef.once("value");
  const lastNotifiedRound = lastNotifiedSnapshot.val() || 0;

  if (currentRound <= lastNotifiedRound) {
    console.log(
      `Deduplication: Already sent notification for round ${currentRound}. Last notified: ${lastNotifiedRound}`,
    );
    return null;
  }

  // Mark this round as notified (do this early to prevent race conditions)
  await dedupeRef.set(currentRound);

  const eventTitle = after.title || "Event";
  console.log(
    `Round ${currentRound} started for event: ${eventTitle} in league ${leagueId}`,
  );

  try {
    // 1. Get league info for the notification
    const leagueSnapshot = await admin
      .database()
      .ref(`_leaguesData/${leagueId}`)
      .once("value");

    const leagueData = leagueSnapshot.val();
    const leagueTitle = leagueData?.title || "League";

    // 2. Get registered players for this event
    const playersData = after._players;
    if (!playersData) {
      console.log(`No players registered for event ${eventId}.`);
      return null;
    }

    // Get user IDs of registered players (excluding dummy players and DNF/DNS players)
    const registeredPlayerIds = Object.entries(playersData)
      .filter(([uid, playerData]) => {
        // Exclude dummy players
        if (playerData.isDummy) return false;

        // Exclude players who have DNF'd or DNS'd in any round
        const rounds = playerData.rounds;
        if (rounds) {
          const hasWithdrawn = Object.values(rounds).some(
            (round) => round.dnf === true || round.dns === true,
          );
          if (hasWithdrawn) return false;
        }

        return true;
      })
      .map(([uid]) => uid);

    if (registeredPlayerIds.length === 0) {
      console.log(`No real players registered for event ${eventId}.`);
      return null;
    }

    console.log(
      `Found ${registeredPlayerIds.length} registered players for event.`,
    );

    // 3. Filter to registered players who have newRoundsInEvents enabled
    const eligibleUserIds = [];
    for (const userId of registeredPlayerIds) {
      try {
        const settingsSnapshot = await admin
          .database()
          .ref(`_userNotificationSettings/${userId}/newRoundsInEvents`)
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
      console.log(`No registered players have newRoundsInEvents enabled.`);
      return null;
    }

    console.log(`Found ${eligibleUserIds.length} eligible users to notify.`);

    // 4. Get push targets (FIDs and tokens) for these users
    const targets = await getPushTargetsForUsers(eligibleUserIds);

    if (targets.length === 0) {
      console.log("No valid FCM tokens found.");
      return null;
    }

    console.log(`Found ${targets.length} FCM tokens to send notifications to.`);

    // 5. Build the notification payload
    const bodyText =
      currentRound === 1
        ? `${eventTitle} has started`
        : `Round ${currentRound} has started for ${eventTitle}`;

    const message = {
      notification: {
        title: `🔄 ${leagueTitle}`,
        body: bodyText,
      },
      data: {
        type: "league_update",
        entityId: leagueId,
        eventId: eventId,
        action: "new_round",
        round: String(currentRound),
        title: `🔄 ${leagueTitle}`,
        body: bodyText,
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

    // 6. Send notifications to all devices, pruning dead ones
    const results = await sendToTargets(targets, message);
    const successCount = results.filter((r) => r.success).length;
    console.log(
      `New round notifications complete: ${successCount}/${targets.length} successful`,
    );

    return null;
  } catch (error) {
    console.error("Error sending new round notifications:", error);
    return null;
  }
}

module.exports = sendNewRoundNotification;
