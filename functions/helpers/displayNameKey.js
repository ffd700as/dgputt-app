/**
 * Key for a display name in /_displayNames.
 *
 * Names are compared case-insensitively and without surrounding whitespace.
 * Characters the Realtime Database does not allow in keys (and "%", so the
 * encoding stays unambiguous) are written as %XX.
 *
 * Must match DisplayNameService.keyFor in the app
 * (lib/services/auth/display_name_service.dart).
 *
 * @param {*} name
 * @return {string|null} the key, or null for an empty name
 */
function displayNameKey(name) {
  if (typeof name !== "string") return null;
  const normalized = name.trim().toLowerCase();
  if (!normalized) return null;
  // eslint-disable-next-line no-control-regex
  return normalized.replace(/[\u0000-\u001f\u007f%.#$[\]/]/g, (c) =>
    "%" + c.charCodeAt(0).toString(16).toUpperCase().padStart(2, "0"),
  );
}

module.exports = { displayNameKey };
