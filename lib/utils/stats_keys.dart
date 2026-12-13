/// Matching the `statsPerGame` keys one game's rounds are stored under.
///
/// A round is keyed by its game plus the setup it was played at: the distance
/// index (`twenty3`), the distance and length (`shuffle018`), the ladder level
/// (`runsjo4`), the lives and mode (`survival3r`). A level, a career total or a
/// distance curve belongs to the game as a whole, so those reads have to gather
/// every setup under one stem rather than treating each as its own game.
///
/// What separates a setup from a *different game* that merely starts the same
/// way is where the digits begin. Every setup suffix opens with one, because
/// every setup is chosen from an indexed list; `jylylong` - its own game, with
/// its own record - opens with a letter. So the rule is the first character
/// after the stem, which lets a suffix carry letters of its own once a digit
/// has established it is a setup (`survival3r`, `aim3x7`).
library;

/// Whether [key] is [prefix]'s game - the stem itself, or the stem plus a
/// setup suffix.
bool statsKeyIsVariantOf(String key, String prefix) {
  if (!key.startsWith(prefix)) return false;
  if (key.length == prefix.length) return true;
  final next = key.codeUnitAt(prefix.length);
  return next >= 0x30 && next <= 0x39;
}

/// Whether [key] belongs to any of [prefixes], for a game whose key has been
/// spelled more than one way over the years (`cornhole`, `charlotte`).
bool statsKeyIsVariantOfAny(String key, List<String> prefixes) =>
    prefixes.any((prefix) => statsKeyIsVariantOf(key, prefix));
