const { onCall, HttpsError } = require("firebase-functions/v2/https");
const { defineSecret }       = require("firebase-functions/params");
const nodemailer             = require("nodemailer");

// Credentials stored server-side — never shipped in the iOS app binary.
const gmailUser = defineSecret("GMAIL_USER");
const gmailPass = defineSecret("GMAIL_PASS");

/**
 * sendEmail — Firebase callable function.
 * Called by the iOS app via FirebaseFunctions SDK.
 * Requires the caller to be signed in (request.auth).
 * Only allows sending to the authenticated user's own email address.
 */
exports.sendEmail = onCall(
  { secrets: [gmailUser, gmailPass] },
  async (request) => {
    if (!request.auth) {
      throw new HttpsError("unauthenticated", "You must be signed in to send email.");
    }

    const { to, subject, html } = request.data;

    if (typeof to !== "string" || typeof subject !== "string" || typeof html !== "string") {
      throw new HttpsError("invalid-argument", "to, subject, and html are required strings.");
    }

    // Enforce: user can only email their own account — prevents abuse.
    if (to.toLowerCase() !== (request.auth.token.email || "").toLowerCase()) {
      throw new HttpsError("permission-denied", "Email address does not match your account.");
    }

    const transport = nodemailer.createTransport({
      service: "gmail",
      auth: {
        user: gmailUser.value(),
        pass: gmailPass.value().replace(/\s/g, ""), // strip spaces from app password
      },
    });

    try {
      await transport.sendMail({
        from:    `RealEyes Vision Test <${gmailUser.value()}>`,
        to,
        subject,
        html,
      });
    } catch (err) {
      console.error("sendMail error:", err);
      throw new HttpsError("internal", "Failed to send email. Please try again.");
    }

    return { success: true };
  }
);
