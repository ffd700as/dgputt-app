import 'package:flutter/foundation.dart';

/// Setup carried from the common new-match screen into a format screen when the
/// opponent is a guest. A screen that receives this skips its own setup view and
/// starts the match right away. Guest matches are always unrated.
@immutable
class MatchGuestSetup {
  const MatchGuestSetup({
    required this.guestName,
    this.isHandicap = false,
    this.distanceIndex,
    this.player1DistanceIndex,
    this.player2DistanceIndex,
  });

  final String guestName;
  final bool isHandicap;
  final int? distanceIndex;
  final int? player1DistanceIndex;
  final int? player2DistanceIndex;

  /// The uid a guest is stored under, derived from [guestName].
  String get guestUid => uidFor(guestName);

  /// Characters a Realtime Database key may not contain - `.`, `$`, `#`, `[`,
  /// `]`, `/` and the ASCII control range - plus whitespace, which has always
  /// been folded to an underscore here.
  static final RegExp _unsafeInKey = RegExp(r'[.$#\[\]/\s\x00-\x1F\x7F]');

  /// The uid for a guest called [guestName].
  ///
  /// A guest has no account, so their name *is* their identity - and that name
  /// ends up as a path segment, in `matchesData/{uid}/{opponentUid}/{matchId}`.
  /// Realtime Database rejects several characters in a key, so a guest called
  /// "Bob Jr." used to make the write throw and the player saw only a generic
  /// "Match not started"; a name with a `/` in it quietly wrote to a deeper
  /// path than intended.
  ///
  /// Only the characters the database actually refuses are replaced, rather
  /// than whitelisting ASCII: every name that worked before keeps exactly the
  /// uid it already has, so stored guest matches still resolve - and a Bjørn
  /// stays `dummy_bjørn` instead of being flattened to `dummy_bj_rn`.
  static String uidFor(String guestName) {
    final cleaned = guestName.trim().toLowerCase().replaceAll(
      _unsafeInKey,
      '_',
    );
    // A name made entirely of forbidden characters would otherwise leave a
    // bare `dummy_`, which reads as a missing name rather than a guest.
    return 'dummy_${cleaned.isEmpty ? 'guest' : cleaned}';
  }
}
