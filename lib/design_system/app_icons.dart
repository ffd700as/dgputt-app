/// Icon assets that Material's icon set has no equivalent for.
///
/// Kept as paths rather than widgets so a caller can size and colour them to
/// its own surface - the share card draws its glyph at 90px on the accent
/// circle, the match result at 28px, from the same file.
abstract final class AppIcons {
  /// Crossed swords: a head-to-head match between two players, as opposed to
  /// the game it happens to be played with.
  static const String match = 'assets/icons/matches-icon-filled.svg';

  /// The dgputt mark. Single-colour and transparent behind, so a caller can
  /// tint it to whatever surface it sits on - the career badge draws it white
  /// on a filled plate and in the CTA colour on a tinted one.
  static const String logoMark = 'assets/icons/logo-mark-blue.svg';
}
