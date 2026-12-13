/// Shared distance-formatting utility.
///
/// Converts a raw distance in metres to a human-readable string using
/// either the metric (m / km) or imperial (mi) system depending on the
/// [isMeter] flag, which should be read from [SettingsProvider].
String formatDistanceMeters(double meters, {required bool isMeter}) {
  if (isMeter) {
    if (meters < 1000) return '${meters.round()} m';
    final double km = meters / 1000;
    return '${km.toStringAsFixed(km < 10 ? 1 : 0)} km';
  } else {
    final double miles = meters / 1609.344;
    return '${miles.toStringAsFixed(miles < 10 ? 1 : 0)} mi';
  }
}
