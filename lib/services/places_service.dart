import 'dart:convert';

import 'package:dgputt/config/secrets.dart';
import 'package:dgputt/models/event_location.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;

/// Google Places / Geocoding helpers shared by the location picker field and
/// the map picker screen.
///
/// Every call uses [Secrets.googleMapsApiKey] and times out after 8 seconds.
const _placesUrl = 'https://maps.googleapis.com/maps/api/place';
const _geocodeUrl = 'https://maps.googleapis.com/maps/api/geocode/json';
const _timeout = Duration(seconds: 8);

/// One Google Places autocomplete suggestion.
class PlacePrediction {
  final String placeId;
  final String mainText;
  final String secondaryText;
  final String description;

  const PlacePrediction({
    required this.placeId,
    required this.mainText,
    required this.secondaryText,
    required this.description,
  });

  /// The location to use when place details cannot be fetched - textual only,
  /// never with invented coordinates.
  EventLocation get fallbackLocation => EventLocation(
    displayName: mainText.isNotEmpty ? mainText : description,
    address: description,
  );
}

/// Venue/address suggestions for [input]. Returns an empty list for blank
/// input or a non-200 response.
///
/// When [biasLat]/[biasLng] are given, results near that point are ranked
/// higher - used by the map picker so searching matches what is on screen.
Future<List<PlacePrediction>> placesAutocomplete(
  String input, {
  double? biasLat,
  double? biasLng,
}) async {
  if (input.trim().isEmpty) return [];
  final bias = (biasLat != null && biasLng != null)
      ? '&location=$biasLat,$biasLng&radius=50000'
      : '';
  final uri = Uri.parse(
    '$_placesUrl/autocomplete/json'
    '?input=${Uri.encodeComponent(input)}'
    '$bias'
    '&key=${Secrets.googleMapsApiKey}',
  );
  final response = await http.get(uri).timeout(_timeout);
  if (response.statusCode != 200) return [];
  final data = jsonDecode(response.body) as Map<String, dynamic>;
  final predictions = data['predictions'] as List? ?? [];
  return predictions
      .map(
        (p) => PlacePrediction(
          placeId: p['place_id'] as String? ?? '',
          mainText: p['structured_formatting']?['main_text'] as String? ?? '',
          secondaryText:
              p['structured_formatting']?['secondary_text'] as String? ?? '',
          description: p['description'] as String? ?? '',
        ),
      )
      .toList();
}

/// Resolves [prediction] to a full [EventLocation] with coordinates.
/// Returns `null` when the lookup fails - callers fall back to
/// [PlacePrediction.fallbackLocation].
Future<EventLocation?> placeDetails(PlacePrediction prediction) async {
  if (prediction.placeId.isEmpty) return null;
  final uri = Uri.parse(
    '$_placesUrl/details/json'
    '?place_id=${prediction.placeId}'
    '&fields=name,formatted_address,geometry'
    '&key=${Secrets.googleMapsApiKey}',
  );
  final response = await http.get(uri).timeout(_timeout);
  if (response.statusCode != 200) return null;
  final data = jsonDecode(response.body) as Map<String, dynamic>;
  final result = data['result'] as Map<String, dynamic>?;
  if (result == null) return null;
  final loc = result['geometry']?['location'] as Map<String, dynamic>?;
  return EventLocation(
    displayName: prediction.mainText.isNotEmpty
        ? prediction.mainText
        : prediction.description,
    address: result['formatted_address'] as String? ?? prediction.description,
    lat: (loc?['lat'] as num?)?.toDouble(),
    lng: (loc?['lng'] as num?)?.toDouble(),
  );
}

/// Names the point at [lat]/[lng] using the Geocoding API.
///
/// The coordinates the caller passed in are always what comes back - the
/// geocoder only supplies the label, so a pin dropped on the map stays
/// exactly where it was dropped. Never returns `null`: a network failure
/// falls back to the formatted coordinates.
Future<EventLocation> reverseGeocode(double lat, double lng) async {
  try {
    final uri = Uri.parse(
      '$_geocodeUrl?latlng=$lat,$lng&key=${Secrets.googleMapsApiKey}',
    );
    final response = await http.get(uri).timeout(_timeout);
    if (response.statusCode == 200) {
      final data = jsonDecode(response.body) as Map<String, dynamic>;
      final results = data['results'] as List? ?? [];
      if (results.isNotEmpty) {
        // Prefer the most specific result type available - otherwise the
        // geocoder happily answers with a whole city.
        const preciseTypes = {
          'premise',
          'subpremise',
          'establishment',
          'point_of_interest',
          'street_address',
        };
        final best =
            results.firstWhere((r) {
                  final types = (r['types'] as List? ?? []).cast<String>();
                  return types.any(preciseTypes.contains);
                }, orElse: () => results.first)
                as Map<String, dynamic>;
        final formattedAddress = best['formatted_address'] as String? ?? '';
        if (formattedAddress.isNotEmpty) {
          return EventLocation(
            displayName: formattedAddress.split(',').first.trim(),
            address: formattedAddress,
            lat: lat,
            lng: lng,
          );
        }
      }
    }
  } catch (_) {
    // Fall through to the coordinate fallback.
  }

  return EventLocation(
    displayName: 'Dropped pin',
    address: '${lat.toStringAsFixed(5)}, ${lng.toStringAsFixed(5)}',
    lat: lat,
    lng: lng,
  );
}

/// Requests device location permission and returns the current [Position].
/// Returns `null` when permission is denied.
///
/// Throws [LocationServiceDisabledException] when location services are off.
/// [onPermissionDeniedForever] fires when the user has permanently denied
/// location - the caller should prompt them to open Settings.
Future<Position?> getCurrentPosition({
  required void Function() onPermissionDeniedForever,
}) async {
  final bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
  if (!serviceEnabled) {
    throw const LocationServiceDisabledException();
  }

  LocationPermission permission = await Geolocator.checkPermission();
  if (permission == LocationPermission.denied) {
    permission = await Geolocator.requestPermission();
  }
  if (permission == LocationPermission.deniedForever) {
    onPermissionDeniedForever();
    return null;
  }
  if (permission == LocationPermission.denied) return null;

  return Geolocator.getCurrentPosition(
    desiredAccuracy: LocationAccuracy.high,
    timeLimit: const Duration(seconds: 10),
  );
}
