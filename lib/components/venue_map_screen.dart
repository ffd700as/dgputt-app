import 'dart:math' as math;

import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/models/event_location.dart';
import 'package:dgputt/providers/setting_provider.dart';
import 'package:dgputt/services/places_service.dart';
import 'package:dgputt/utils/distance_format.dart';
import 'package:material_ui/material_ui.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:provider/provider.dart';

/// Read-only map showing where an event is being held, and where the player
/// is relative to it.
///
/// Opens centred on the venue. Once the device position comes in, the camera
/// widens to fit both points and the card reports the distance between them.
/// Nothing here changes the event; picking a location is
/// `MapLocationPickerScreen`'s job.
class VenueMapScreen extends StatefulWidget {
  final EventLocation location;
  final String eventTitle;

  const VenueMapScreen({
    super.key,
    required this.location,
    required this.eventTitle,
  });

  @override
  State<VenueMapScreen> createState() => _VenueMapScreenState();
}

class _VenueMapScreenState extends State<VenueMapScreen> {
  GoogleMapController? _controller;

  Position? _userPosition;
  bool _isLocating = true;
  String? _locationNote;
  MapType _mapType = MapType.normal;

  LatLng get _venuePoint => LatLng(widget.location.lat!, widget.location.lng!);

  @override
  void initState() {
    super.initState();
    _locateUser();
  }

  /// Best-effort only: the venue is the point of this screen, so a denied or
  /// failed location just means no blue dot and no distance.
  Future<void> _locateUser() async {
    try {
      final position = await getCurrentPosition(
        onPermissionDeniedForever: () {
          if (!mounted) return;
          setState(
            () => _locationNote =
                'Location is off, so we cannot show how far away you are.',
          );
        },
      );
      if (!mounted) return;
      setState(() {
        _userPosition = position;
        _isLocating = false;
        if (position == null) {
          _locationNote ??=
              'Location is off, so we cannot show how far away you are.';
        }
      });
      if (position != null) await _fitBoth(position);
    } catch (e) {
      debugPrint('📍 venue map location error: $e');
      if (!mounted) return;
      setState(() {
        _isLocating = false;
        _locationNote ??= 'Could not get your location.';
      });
    }
  }

  /// Widens the camera so the venue and the player are both on screen.
  Future<void> _fitBoth(Position position) async {
    final controller = _controller;
    if (controller == null) return;
    final user = LatLng(position.latitude, position.longitude);
    final venue = _venuePoint;
    final bounds = LatLngBounds(
      southwest: LatLng(
        math.min(user.latitude, venue.latitude),
        math.min(user.longitude, venue.longitude),
      ),
      northeast: LatLng(
        math.max(user.latitude, venue.latitude),
        math.max(user.longitude, venue.longitude),
      ),
    );
    try {
      await controller.animateCamera(CameraUpdate.newLatLngBounds(bounds, 72));
    } catch (e) {
      // Degenerate bounds (player standing at the venue) can be rejected;
      // sitting on the venue at street zoom is the right answer anyway.
      debugPrint('📍 venue map bounds error: $e');
    }
  }

  Future<void> _recentreOnVenue() async {
    await _controller?.animateCamera(
      CameraUpdate.newCameraPosition(
        CameraPosition(target: _venuePoint, zoom: 16),
      ),
    );
  }

  String? get _distanceLabel {
    final position = _userPosition;
    if (position == null) return null;
    final meters = Geolocator.distanceBetween(
      position.latitude,
      position.longitude,
      widget.location.lat!,
      widget.location.lng!,
    );
    final isMeter = context.read<SettingsProvider>().units == 'Meter';
    return formatDistanceMeters(meters, isMeter: isMeter);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final location = widget.location;
    final distance = _distanceLabel;

    return Scaffold(
      backgroundColor: colors.background,
      appBar: AppBar(
        title: AppText.body('Venue'),
        actions: [
          IconButton(
            tooltip: _mapType == MapType.hybrid ? 'Map view' : 'Satellite view',
            icon: Icon(
              _mapType == MapType.hybrid
                  ? Icons.map_outlined
                  : Icons.layers_outlined,
            ),
            onPressed: () => setState(
              () => _mapType = _mapType == MapType.hybrid
                  ? MapType.normal
                  : MapType.hybrid,
            ),
          ),
        ],
      ),
      body: Stack(
        children: [
          GoogleMap(
            initialCameraPosition: CameraPosition(
              target: _venuePoint,
              zoom: 15,
            ),
            onMapCreated: (controller) {
              _controller = controller;
              final position = _userPosition;
              if (position != null) _fitBoth(position);
            },
            mapType: _mapType,
            markers: {
              Marker(
                markerId: const MarkerId('venue'),
                position: _venuePoint,
                infoWindow: InfoWindow(
                  title: location.displayName,
                  snippet: location.address != location.displayName
                      ? location.address
                      : null,
                ),
              ),
            },
            // The blue dot is the player's position; permission was already
            // requested by _locateUser, so this adds no second prompt.
            myLocationEnabled: _userPosition != null,
            myLocationButtonEnabled: false,
            zoomControlsEnabled: false,
            mapToolbarEnabled: false,
            rotateGesturesEnabled: false,
            tiltGesturesEnabled: false,
            padding: const EdgeInsets.only(bottom: 120),
          ),

          Align(
            alignment: Alignment.bottomCenter,
            child: SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Material(
                      elevation: 3,
                      color: colors.surface,
                      shape: const CircleBorder(),
                      child: InkWell(
                        customBorder: const CircleBorder(),
                        onTap: _recentreOnVenue,
                        child: SizedBox(
                          height: 44,
                          width: 44,
                          child: Icon(
                            Icons.place_outlined,
                            size: 22,
                            color: colors.onSurface,
                          ),
                        ),
                      ),
                    ),
                    const VerticalGap.small(),
                    Material(
                      elevation: 4,
                      color: colors.surface,
                      borderRadius: BorderRadius.circular(
                        context.appDimensions.radiusCard,
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            AppText.body(
                              location.displayName,
                              fontWeight: FontWeight.w600,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                            if (location.address.isNotEmpty &&
                                location.address != location.displayName)
                              AppText.bodySmall(
                                location.address,
                                color: colors.textMuted,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                            if (_isLocating) ...[
                              const VerticalGap.tiny(),
                              AppText.bodySmall(
                                'Finding how far away you are…',
                                color: colors.textMuted,
                              ),
                            ] else if (distance != null) ...[
                              const VerticalGap.tiny(),
                              AppText.bodySmall(
                                '$distance away',
                                color: colors.textMuted,
                              ),
                            ] else if (_locationNote != null) ...[
                              const VerticalGap.tiny(),
                              AppText.bodySmall(
                                _locationNote!,
                                color: colors.textMuted,
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
