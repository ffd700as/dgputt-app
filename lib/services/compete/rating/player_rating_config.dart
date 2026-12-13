class PlayerRatingConfig {
  const PlayerRatingConfig._();

  static const int initialRating = 1500;
  static const double kBase = 20.0;
  static const double puttReference = 40.0;
  static const double puttFactorMin = 0.5;
  static const double puttFactorMax = 1.5;
  static const double provisionalMatches = 15.0;
  static const double provisionalImpactFloor = 0.1;

  // Fixed putts-per-match used as the rating reference denominator.
  // These are design constants; changing them shifts all rating deltas globally.
  static const int ratingPuttsCornhole = 20;
  static const int ratingPuttsJyly = 100; // 10 rounds × 10 putts each
  static const int ratingPuttsSevens = 10;

  static const double ratingDistanceMetersJyly = 8.0;
  static const double ratingDistanceMetersJylyLong = 11.0;

  /// StormPutt uses fixed 5..10 m stations; 7.5 m is their mean.
  /// Also the fallback for Stations whose distance is custom or undefined.
  static const double ratingDistanceMetersStormputt = 7.5;

  /// A field round is only rated with at least this many valid entrants.
  static const int fieldMinEntrants = 2;

  static const double distanceFactorClose = 0.8;
  static const double distanceFactorMedium = 1.0;
  static const double distanceFactorLong = 1.2;
  static const double distanceFactorVeryLong = 1.4;
}
