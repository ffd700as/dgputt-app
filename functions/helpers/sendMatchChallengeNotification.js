const admin = require("./firebaseAdmin");

const ANDROID_CHANNEL_ID = "dgputt_high_priority";

function formatMatchLabel(type) {
  switch ((type || "").toString().toLowerCase()) {
    case "cornhole":
      return "Cornhole";
    case "jylylong":
      return "JYLY Long";
    case "jyly":
      return "JYLY";
    default:
      return "Match";
  }
}

async function removeInvalidToken({ firestore, userId, token }) {
  try {
    const tokenQuery = await firestore
      .collection("users")
      .doc(userId)
      .collection("fcm_tokens")
      .where("token", "==", token)
      .get();

    const deletePromises = tokenQuery.docs.map((doc) => doc.ref.delete());
    await Promise.all(deletePromises);
    console.log(`Removed invalid FCM token for ${userId}`);
  } catch (error) {
    console.log(
      `Could not delete invalid FCM token for ${userId}:`,
      error.message,
    );
  }
}

async function sendMatchChallengeNotification({
  targetUid,
  challengeId,
  matchId,
  challengerUid,
  challengerName,
  type,
}) {
  if (
    !targetUid ||
    targetUid === challengerUid ||
    targetUid === "BYE" ||
    targetUid.startsWith("dummy_")
  ) {
    return { sent: 0, reason: "invalid_target" };
  }

  const firestore = admin.firestore();
  const tokensSnapshot = await firestore
    .collection("users")
    .doc(targetUid)
    .collection("fcm_tokens")
    .get();

  const tokens = [];
  tokensSnapshot.forEach((doc) => {
    const tokenData = doc.data();
    if (tokenData.token) {
      tokens.push(tokenData.token);
    }
  });

  if (tokens.length === 0) {
    console.log(`No FCM tokens found for challenged user ${targetUid}`);
    return { sent: 0, reason: "no_tokens" };
  }

  const matchLabel = formatMatchLabel(type);
  const title = `${challengerName || "A player"} challenged you`;
  const body = `Open dgputt to accept or decline this ${matchLabel} challenge.`;

  const message = {
    notification: {
      title,
      body,
    },
    data: {
      type: "generic",
      action: "match_challenge",
      challengeId: challengeId || "",
      matchId: matchId || "",
      challengerUid: challengerUid || "",
      challengerName: challengerName || "",
      matchType: type || "",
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
        channelId: ANDROID_CHANNEL_ID,
        sound: "default",
      },
      priority: "high",
    },
  };

  const results = await Promise.all(
    tokens.map(async (token) => {
      try {
        await admin.messaging().send({
          ...message,
          token,
        });
        return true;
      } catch (error) {
        console.log(
          `Failed to send match challenge notification to ${targetUid}:`,
          error.message,
        );

        if (
          error.code === "messaging/invalid-registration-token" ||
          error.code === "messaging/registration-token-not-registered"
        ) {
          await removeInvalidToken({
            firestore,
            userId: targetUid,
            token,
          });
        }

        return false;
      }
    }),
  );

  const sent = results.filter(Boolean).length;
  console.log(
    `Match challenge notification complete for ${targetUid}: ${sent}/${tokens.length} tokens successful`,
  );

  return { sent, total: tokens.length };
}

module.exports = sendMatchChallengeNotification;
