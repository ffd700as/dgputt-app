const admin = require("./firebaseAdmin");
const nodemailer = require("nodemailer");
const functions = require("firebase-functions");
const { requireAdmin } = require("./authGuards");

async function deleteUser(data, context) {
  // Only admins may delete accounts (called from the admin screen).
  await requireAdmin(context);

  // Explicitly access data.uid and data.email:
  const uid = data.uid;
  const email = data.email;

  if (!uid || !email) {
    console.error("Missing uid or email:", { uid, email });
    throw new functions.https.HttpsError(
      "invalid-argument",
      'Missing "uid" or "email".',
    );
  }

  // 1) Delete user from Firebase Auth
  try {
    await admin.auth().deleteUser(uid);
    console.log(`Deleted user from Auth: ${uid}`);
  } catch (error) {
    console.error(`Error deleting user from Auth: ${error}`);
    throw new functions.https.HttpsError("internal", error.message);
  }

  // 2) Delete user data in _dgputt2/uid
  try {
    await admin.database().ref(`/_dgputt2/${uid}`).remove();
    console.log(`Removed user’s rounds in /_dgputt2/${uid}`);
  } catch (error) {
    console.error(`Error deleting /_dgputt2 data: ${error}`);
    throw new functions.https.HttpsError("internal", error.message);
  }

  // 3) Delete user data in _users/uid
  try {
    await admin.database().ref(`/_users/${uid}`).remove();
    console.log(`Removed user’s data in /_users/${uid}`);
  } catch (error) {
    console.error(`Error deleting /_users data: ${error}`);
    throw new functions.https.HttpsError("internal", error.message);
  }

  // 3b) Delete the user's private data (e-mail). Their display name claim in
  // /_displayNames is released by the syncDisplayNameClaim trigger.
  try {
    await admin.database().ref(`/_usersPrivate/${uid}`).remove();
  } catch (error) {
    console.error(`Error deleting /_usersPrivate data: ${error}`);
    throw new functions.https.HttpsError("internal", error.message);
  }

  // 4) Delete user data in _totalStats/user/uid
  try {
    await admin.database().ref(`/_totalStats/user/${uid}`).remove();
    console.log(`Removed user’s stats in /_totalStats/user/${uid}`);
  } catch (error) {
    console.error(`Error deleting /_totalStats/user data: ${error}`);
    throw new functions.https.HttpsError("internal", error.message);
  }

  // 5) Delete Aim per-putt hitpoint data
  try {
    await admin.database().ref(`/_aimPutts/${uid}`).remove();
    console.log(`Removed user’s Aim putts in /_aimPutts/${uid}`);
  } catch (error) {
    console.error(`Error deleting /_aimPutts data: ${error}`);
    throw new functions.https.HttpsError("internal", error.message);
  }

  // 5b) Delete saved TechDisc putt checks
  try {
    await admin.database().ref(`/_puttChecks/${uid}`).remove();
  } catch (error) {
    console.error(`Error deleting /_puttChecks data: ${error}`);
    throw new functions.https.HttpsError("internal", error.message);
  }

  // 5c) Delete Putting Lab data: putters and battles
  try {
    await admin
      .database()
      .ref()
      .update({ [`_putters/${uid}`]: null, [`_puttLab/${uid}`]: null });
    console.log(`Removed user’s Putting Lab data: ${uid}`);
  } catch (error) {
    console.error(`Error deleting Putting Lab data: ${error}`);
    throw new functions.https.HttpsError("internal", error.message);
  }

  // 6) Delete the user's own games and station formats (Firestore)
  try {
    const db = admin.firestore();
    await db.recursiveDelete(
      db.collection("_leaguestations").doc("users").collection(uid),
    );
    console.log(`Removed user’s games in _leaguestations/users/${uid}`);
  } catch (error) {
    console.error(`Error deleting _leaguestations data: ${error}`);
    throw new functions.https.HttpsError("internal", error.message);
  }

  // 7) Send confirmation email via Nodemailer
  const smtpServer = "smtp.proisp.no";
  const smtpUser = process.env.SMTP_ACCOUNT1_USER;
  const smtpPass = process.env.SMTP_ACCOUNT1_PASS;

  // If the email fails specifically for the cc address, confirm the cc is correct:
  const ccRecipient = "atle@dgputt.app"; // Adjust as needed

  // Create Nodemailer transport
  const transporter = nodemailer.createTransport({
    host: smtpServer,
    port: 587, // or 587 if you use STARTTLS
    secure: false,
    auth: {
      user: smtpUser,
      pass: smtpPass,
    },
  });

  // Build mail options
  const mailOptions = {
    from: '"dgputt" <atle@dgputt.app>',
    to: email,
    cc: ccRecipient,
    subject: "Your dgputt account and data has been deleted",
    text: `
Hi,

This is a confirmation that your dgputt account and all data have been removed.

Sorry to see you go. You are welcome back at any time.

Best regards,
Atle at dgputt
    `,
    html: `
<p>Hi,</p>
<p>This is a confirmation that your dgputt account and all data have been removed.</p>
<p>Sorry to see you go. You are welcome back at any time.</p>
<p>Best regards,<br/>Atle at dgputt</p>
    `,
  };

  // The dev project gets copies of prod data, so only prod may email users.
  if (process.env.GCLOUD_PROJECT !== "dgputt-e5c4f") {
    console.log(`Skipping deletion email to ${email} outside prod`);
    return { success: true, message: "User deleted (no email outside prod)." };
  }

  try {
    const info = await transporter.sendMail(mailOptions);
    console.log(`Confirmation email sent to ${email}, cc: ${ccRecipient}`);
  } catch (error) {
    console.error(`Error sending email: ${error}`);
    // This might fail specifically for cc address reasons or other SMTP issues
    throw new functions.https.HttpsError(
      "internal",
      `Failed to send email: ${error}`,
    );
  }

  // 8) Return success
  return {
    success: true,
    message: "User deleted & confirmation email (with cc) sent.",
  };
}

module.exports = deleteUser;
