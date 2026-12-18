import 'dart:async';

import 'package:dgputt/design_system/app_button.dart';
import 'package:dgputt/design_system/app_colors_theme.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/horizontal_gap.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/models/event_location.dart';
import 'package:dgputt/services/places_service.dart';
import 'package:material_ui/material_ui.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

/// Fallback map centre when there is neither an existing location nor a GPS
/// fix - central Norway, where most of the leagues are.
const LatLng _fallbackCenter = LatLng(59.9139, 10.7522);
const double _pickZoom = 16;
const double _overviewZoom = 11;

/// Bottom inset reserved for the confirm card, so Google's logo and Terms
/// link stay visible above it.
///
/// This is passed to [GoogleMap.padding], which also moves the camera target:
/// the target sits at the centre of the PADDED region, not the centre of the
/// view. The centre pin has to be drawn in that same region or the recorded
/// coordinates end up north of where the pin appears to point.
const double _mapBottomPadding = 150;

/// Full-screen Google map for choosing an event location by hand.
///
/// The pin sits fixed in the centre of the screen: pan the map to move it, or
/// tap anywhere to jump there. Whatever sits under the pin is reverse-geocoded
/// so the user can see what they are about to pick. The search bar looks up
/// venues through Google Places and recentres the map on the result, keeping
/// the venue's own name rather than a street address.
///
/// Pops with the chosen [EventLocation], or `null` when cancelled.
class MapLocationPickerScreen extends StatefulWidget {
  final EventLocation? initialLocation;

  const MapLocationPickerScreen({super.key, this.initialLocation});

  @override
  State<MapLocationPickerScreen> createState() =>
      _MapLocationPickerScreenState();
}

class _MapLocationPickerScreenState extends State<MapLocationPickerScreen> {
  final Completer<GoogleMapController> _mapController =
      Completer<GoogleMapController>();
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocus = FocusNode();

  Timer? _searchDebounce;
  Timer? _geocodeDebounce;

  /// Guards against a slow reverse-geocode landing after the user has already
  /// moved the pin somewhere else.
  int _geocodeRequestId = 0;

  /// Set while the camera is being moved from code, so the resulting camera
  /// callbacks aren't mistaken for the user dragging the map.
  bool _isProgrammaticMove = false;

  late LatLng _pinPoint;
  late final CameraPosition _initialCamera;

  /// Hybrid rather than plain satellite: the imagery is the point, but the
  /// road and place labels on top are what make a venue identifiable.
  MapType _mapType = MapType.normal;
  EventLocation? _resolved;
  bool _isResolving = false;

  List<PlacePrediction> _predictions = [];
  bool _isSearching = false;
  bool _isLocating = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final initial = widget.initialLocation;
    if (initial != null && initial.hasCoordinates) {
      _pinPoint = LatLng(initial.lat!, initial.lng!);
      _resolved = initial;
      _initialCamera = CameraPosition(target: _pinPoint, zoom: _pickZoom);
    } else {
      _pinPoint = _fallbackCenter;
      _initialCamera = const CameraPosition(
        target: _fallbackCenter,
        zoom: _overviewZoom,
      );
      // No starting point - try to open where the user actually is.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _goToCurrentLocation(silent: true);
      });
    }
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _geocodeDebounce?.cancel();
    _searchController.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  // ── Pin ────────────────────────────────────────────────────────────────────

  /// Fires continuously while the camera moves, from both gestures and
  /// programmatic animations. Only user drags clear the current pick.
  void _onCameraMove(CameraPosition position) {
    _pinPoint = position.target;
    if (_isProgrammaticMove) return;
    if (_resolved == null && _error == null) return;
    setState(() {
      _resolved = null;
      _error = null;
    });
  }

  /// Fires once the camera settles. A programmatic move already knows what it
  /// is pointing at, so only user-driven moves trigger a lookup.
  void _onCameraIdle() {
    if (_isProgrammaticMove) {
      _isProgrammaticMove = false;
      return;
    }
    _geocodeDebounce?.cancel();
    _geocodeDebounce = Timer(
      const Duration(milliseconds: 400),
      () => _resolvePin(_pinPoint),
    );
  }

  Future<void> _resolvePin(LatLng point) async {
    final requestId = ++_geocodeRequestId;
    setState(() => _isResolving = true);
    final location = await reverseGeocode(point.latitude, point.longitude);
    if (!mounted || requestId != _geocodeRequestId) return;
    setState(() {
      _resolved = location;
      _isResolving = false;
    });
  }

  /// Moves the camera to [point] and shows [location] as the current pick.
  /// With no [location] the new point is reverse-geocoded instead.
  Future<void> _moveTo(LatLng point, {EventLocation? location}) async {
    _geocodeDebounce?.cancel();
    // Invalidate any in-flight reverse-geocode from a previous pin.
    _geocodeRequestId++;
    _isProgrammaticMove = true;
    _pinPoint = point;
    setState(() {
      _resolved = location;
      _isResolving = location == null;
      _error = null;
    });

    final controller = await _mapController.future;
    if (!mounted) return;
    await controller.animateCamera(
      CameraUpdate.newCameraPosition(
        CameraPosition(target: point, zoom: _pickZoom),
      ),
    );
    if (!mounted) return;
    if (location == null) await _resolvePin(point);
  }

  void _onMapTap(LatLng point) {
    _dismissSearch();
    _moveTo(point);
  }

  // ── Search ─────────────────────────────────────────────────────────────────

  void _onSearchChanged(String value) {
    _searchDebounce?.cancel();
    if (value.trim().isEmpty) {
      setState(() {
        _predictions = [];
        _isSearching = false;
      });
      return;
    }
    _searchDebounce = Timer(
      const Duration(milliseconds: 300),
      () => _search(value),
    );
  }

  Future<void> _search(String input) async {
    setState(() => _isSearching = true);
    try {
      // Bias to what is on screen so "the club" finds the nearby one.
      final results = await placesAutocomplete(
        input,
        biasLat: _pinPoint.latitude,
        biasLng: _pinPoint.longitude,
      );
      if (!mounted) return;
      setState(() {
        _predictions = results;
        _isSearching = false;
      });
    } catch (e) {
      debugPrint('📍 map search error: $e');
      if (!mounted) return;
      setState(() {
        _predictions = [];
        _isSearching = false;
        _error = 'Search failed. Check your internet connection.';
      });
    }
  }

  Future<void> _selectPrediction(PlacePrediction prediction) async {
    _dismissSearch();
    setState(() => _isResolving = true);
    EventLocation? location;
    try {
      location = await placeDetails(prediction);
    } catch (e) {
      debugPrint('📍 placeDetails error: $e');
    }
    if (!mounted) return;
    if (location != null && location.hasCoordinates) {
      _searchController.text = location.displayName;
      await _moveTo(LatLng(location.lat!, location.lng!), location: location);
    } else {
      setState(() {
        _isResolving = false;
        _error = 'Could not place "${prediction.mainText}" on the map.';
      });
    }
  }

  void _dismissSearch() {
    _searchFocus.unfocus();
    if (_predictions.isNotEmpty) setState(() => _predictions = []);
  }

  // ── Map type ───────────────────────────────────────────────────────────────

  bool get _isSatellite => _mapType == MapType.hybrid;

  void _toggleMapType() {
    setState(() => _mapType = _isSatellite ? MapType.normal : MapType.hybrid);
  }

  // ── Current location ───────────────────────────────────────────────────────

  Future<void> _goToCurrentLocation({bool silent = false}) async {
    setState(() {
      _isLocating = true;
      if (!silent) _error = null;
    });
    try {
      final position = await getCurrentPosition(
        onPermissionDeniedForever: () {
          if (!mounted || silent) return;
          setState(
            () => _error =
                'Location access is permanently denied. Enable it in Settings.',
          );
        },
      );
      if (!mounted) return;
      setState(() => _isLocating = false);
      if (position == null) {
        if (!silent) {
          setState(
            () => _error ??=
                'Location permission denied. Search or pan the map instead.',
          );
        }
        return;
      }
      await _moveTo(LatLng(position.latitude, position.longitude));
    } catch (e) {
      debugPrint('📍 map currentLocation error: $e');
      if (!mounted) return;
      setState(() {
        _isLocating = false;
        if (!silent) _error = 'Could not get your location.';
      });
    }
  }

  // ── Build ──────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;

    return Scaffold(
      backgroundColor: colors.background,
      body: Stack(
        children: [
          GoogleMap(
            initialCameraPosition: _initialCamera,
            onMapCreated: (controller) {
              if (!_mapController.isCompleted) {
                _mapController.complete(controller);
              }
            },
            onTap: _onMapTap,
            onCameraMove: _onCameraMove,
            onCameraIdle: _onCameraIdle,
            mapType: _mapType,
            // The blue location dot would trigger the OS permission prompt on
            // open; the "my location" button owns that prompt instead, so it
            // only fires when the admin asks for it.
            myLocationEnabled: false,
            myLocationButtonEnabled: false,
            zoomControlsEnabled: false,
            mapToolbarEnabled: false,
            rotateGesturesEnabled: false,
            tiltGesturesEnabled: false,
            // Keeps Google's logo and Terms link, which are required to stay
            // visible, clear of the confirm card.
            padding: const EdgeInsets.only(bottom: _mapBottomPadding),
          ),

          // Fixed centre pin. The Padding mirrors the map's own padding so the
          // pin centres on the camera target rather than on the raw view
          // centre; the translate then drops the glyph's tip onto that point.
          IgnorePointer(
            child: Padding(
              padding: const EdgeInsets.only(bottom: _mapBottomPadding),
              child: Center(
                child: Transform.translate(
                  offset: const Offset(0, -20),
                  child: Icon(
                    Icons.location_on,
                    size: 44,
                    color: colors.error,
                    shadows: <Shadow>[
                      Shadow(blurRadius: 6, color: colors.shadow),
                    ],
                  ),
                ),
              ),
            ),
          ),

          _buildSearchOverlay(colors),
          _buildBottomCard(colors),
        ],
      ),
    );
  }

  Widget _buildSearchOverlay(AppColorsTheme colors) {
    return SafeArea(
      child: Padding(
        padding: context.appDimensions.paddingCard.copyWith(bottom: 0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                _CircleIconButton(
                  icon: Icons.arrow_back,
                  onTap: () => Navigator.of(context).pop(),
                ),
                const HorizontalGap.small(),
                Expanded(
                  child: Material(
                    elevation: 3,
                    borderRadius: BorderRadius.circular(
                      context.appDimensions.radiusCard,
                    ),
                    color: colors.surface,
                    child: TextField(
                      controller: _searchController,
                      focusNode: _searchFocus,
                      textInputAction: TextInputAction.search,
                      onChanged: _onSearchChanged,
                      decoration: InputDecoration(
                        hintText: 'Search for a venue…',
                        border: InputBorder.none,
                        contentPadding: context.appDimensions.paddingCard,
                        prefixIcon: const Icon(Icons.search, size: 20),
                        suffixIcon: _isSearching
                            ? Padding(
                                padding: context.appDimensions.paddingCard,
                                child: const SizedBox(
                                  height: 18,
                                  width: 18,
                                  child: CircularProgressIndicator.adaptive(
                                    strokeWidth: 2,
                                  ),
                                ),
                              )
                            : _searchController.text.isEmpty
                            ? null
                            : IconButton(
                                icon: Icon(
                                  Icons.clear,
                                  size: 20,
                                  color: colors.textMuted,
                                ),
                                onPressed: () {
                                  _searchController.clear();
                                  setState(() => _predictions = []);
                                },
                              ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            if (_predictions.isNotEmpty) ...[
              const VerticalGap.small(),
              Material(
                elevation: 3,
                color: colors.surface,
                borderRadius: BorderRadius.circular(
                  context.appDimensions.radiusCard,
                ),
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    maxHeight: MediaQuery.of(context).size.height * 0.35,
                  ),
                  child: ListView.separated(
                    padding: EdgeInsets.zero,
                    shrinkWrap: true,
                    itemCount: _predictions.length,
                    separatorBuilder: (_, __) => Divider(
                      height: 1,
                      color: colors.onSurface.withValues(alpha: 0.15),
                    ),
                    itemBuilder: (context, i) {
                      final p = _predictions[i];
                      return ListTile(
                        dense: true,
                        leading: const Icon(Icons.place_outlined, size: 20),
                        title: AppText.body(p.mainText, maxLines: 1),
                        subtitle: p.secondaryText.isEmpty
                            ? null
                            : AppText.bodySmall(
                                p.secondaryText,
                                color: colors.textMuted,
                                maxLines: 1,
                              ),
                        onTap: () => _selectPrediction(p),
                      );
                    },
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildBottomCard(AppColorsTheme colors) {
    final resolved = _resolved;
    final canConfirm = resolved != null && !_isResolving;

    return Align(
      alignment: Alignment.bottomCenter,
      child: SafeArea(
        child: Padding(
          padding: context.appDimensions.paddingCard.copyWith(top: 0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              _CircleIconButton(
                icon: _isSatellite ? Icons.map_outlined : Icons.layers_outlined,
                tooltip: _isSatellite ? 'Map view' : 'Satellite view',
                onTap: _toggleMapType,
              ),
              const VerticalGap.small(),
              _CircleIconButton(
                icon: Icons.my_location,
                tooltip: 'My location',
                isLoading: _isLocating,
                onTap: _goToCurrentLocation,
              ),
              const VerticalGap.small(),
              Material(
                elevation: 4,
                color: colors.surface,
                borderRadius: BorderRadius.circular(
                  context.appDimensions.radiusCard,
                ),
                child: Padding(
                  padding: context.appDimensions.paddingCard,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (_error != null) ...[
                        AppText.bodySmall(_error!, color: colors.error),
                        const VerticalGap.small(),
                      ],
                      if (_isResolving)
                        AppText.body(
                          'Finding this place…',
                          color: colors.textMuted,
                        )
                      else if (resolved == null)
                        AppText.body(
                          'Pan the map or tap to place the pin',
                          color: colors.textMuted,
                        )
                      else ...[
                        AppText.body(
                          resolved.displayName,
                          fontWeight: FontWeight.w600,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        if (resolved.address.isNotEmpty &&
                            resolved.address != resolved.displayName)
                          AppText.bodySmall(
                            resolved.address,
                            color: colors.textMuted,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                      ],
                      const VerticalGap.small(),
                      AppButton.primary(
                        label: 'Use this location',
                        width: double.infinity,
                        onPressed: canConfirm
                            ? () => Navigator.of(context).pop(resolved)
                            : null,
                        disabled: !canConfirm,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Round floating button used for the back and my-location controls.
class _CircleIconButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;
  final bool isLoading;
  final String? tooltip;

  const _CircleIconButton({
    required this.icon,
    required this.onTap,
    this.isLoading = false,
    this.tooltip,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final button = Material(
      elevation: 3,
      color: colors.surface,
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: isLoading ? null : onTap,
        child: SizedBox(
          height: 44,
          width: 44,
          child: isLoading
              ? Padding(
                  padding: context.appDimensions.paddingCard,
                  child: const CircularProgressIndicator.adaptive(
                    strokeWidth: 2,
                  ),
                )
              : Icon(icon, size: 22, color: colors.onSurface),
        ),
      ),
    );
    return tooltip == null ? button : Tooltip(message: tooltip!, child: button);
  }
}
