const { getPushTargets, sendToTargets } = require("./push");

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

  const targets = await getPushTargets(targetUid);

  if (targets.length === 0) {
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

  const results = await sendToTargets(targets, message);

  const sent = results.filter((r) => r.success).length;
  console.log(
    `Match challenge notification complete for ${targetUid}: ${sent}/${targets.length} tokens successful`,
  );

  return { sent, total: targets.length };
}

module.exports = sendMatchChallengeNotification;
