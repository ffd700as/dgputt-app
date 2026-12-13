const nodemailer = require("nodemailer");
const functions = require("firebase-functions");
const { requireAuth } = require("./authGuards");

const EMAIL_PATTERN = /^[^\s@]+@[^\s@]+\.[^\s@]+$/;
const CODE_PATTERN = /^\d{6}$/;

/**
 * Sends the PDGA verification code. Only for signed-in users, and only a
 * six-digit code, so the SMTP account cannot be used to send arbitrary mail.
 */
const sendVerificationEmail = async (data, context) => {
  requireAuth(context);

  const email = typeof data.email === "string" ? data.email.trim() : "";
  const code = typeof data.code === "string" ? data.code : String(data.code);

  if (!EMAIL_PATTERN.test(email) || !CODE_PATTERN.test(code)) {
    throw new functions.https.HttpsError(
      "invalid-argument",
      "A valid email and a six-digit code are required.",
    );
  }

  const transporter = nodemailer.createTransport({
    host: "smtp.proisp.no",
    port: 465,
    secure: true,
    auth: {
      user: process.env.SMTP_USER,
      pass: process.env.SMTP_PASS,
    },
  });

  const mailOptions = {
    from: '"dgputt" <erlend@dgputt.app>',
    to: email,
    subject: "Verification Code from dgputt",
    text: `Your verification code is: ${code}`,
    html: `Your verification code is: <b>${code}</b>`,
  };

  try {
    await transporter.sendMail(mailOptions);
    return { success: true };
  } catch (error) {
    console.error("Error sending email:", error);
    return { success: false };
  }
};

module.exports = sendVerificationEmail;
