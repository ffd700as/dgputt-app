/// Represents a geographic location for an event.
///
/// Stores both human-readable information (display name, full address)
/// and precise coordinates (latitude, longitude) from Google Places API.
class EventLocation {
  /// Human-readable location name (e.g. "Stavanger Golf Club")
  final String displayName;

  /// Full formatted address from Google Places API
  final String address;

  /// Latitude coordinate
  final double? lat;

  /// Longitude coordinate
  final double? lng;

  const EventLocation({
    required this.displayName,
    required this.address,
    this.lat,
    this.lng,
  });

  /// Creates an EventLocation from JSON (Firebase storage format)
  factory EventLocation.fromJson(Map<String, dynamic> json) => EventLocation(
    displayName: (json['displayName'] as String?)?.trim() ?? '',
    address:
        (json['address'] as String?)?.trim() ??
        (json['displayName'] as String?)?.trim() ??
        '',
    lat: (json['lat'] as num?)?.toDouble(),
    lng: (json['lng'] as num?)?.toDouble(),
  );

  bool get hasCoordinates => lat != null && lng != null;

  /// Converts EventLocation to JSON for Firebase storage
  Map<String, dynamic> toJson() => {
    'displayName': displayName,
    'address': address,
    if (lat != null) 'lat': lat,
    if (lng != null) 'lng': lng,
  };

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is EventLocation &&
        other.displayName == displayName &&
        other.address == address &&
        other.lat == lat &&
        other.lng == lng;
  }

  @override
  int get hashCode => Object.hash(displayName, address, lat, lng);

  @override
  String toString() => '$displayName ($lat, $lng)';
}
