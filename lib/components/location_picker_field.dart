import 'package:dgputt/components/map_location_picker_screen.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/models/event_location.dart';
import 'package:dgputt/services/google_maps_key.dart';
import 'package:material_ui/material_ui.dart';

/// Callback when location value changes.
typedef LocationChanged = void Function(EventLocation?);

// ─────────────────────────────────────────────────────────────────────────────
// LocationPickerField
// ─────────────────────────────────────────────────────────────────────────────

/// A form field for selecting an event location.
///
/// Renders as a tappable container showing the selected location (or a "Pick
/// on map" placeholder). Tapping it opens [MapLocationPickerScreen] straight
/// away - that screen owns venue search, the my-location jump and dropping a
/// pin, so there is no intermediate sheet.
///
/// However the location is chosen, the display name stays editable below the
/// field.
class LocationPickerField extends StatefulWidget {
  final EventLocation? initialValue;
  final LocationChanged onChanged;
  final String? Function(EventLocation?)? validator;

  const LocationPickerField({
    super.key,
    this.initialValue,
    required this.onChanged,
    this.validator,
  });

  @override
  State<LocationPickerField> createState() => _LocationPickerFieldState();
}

class _LocationPickerFieldState extends State<LocationPickerField> {
  EventLocation? _selectedLocation;
  final TextEditingController _nameController = TextEditingController();

  /// Set when the iOS Maps key handoff fails, so the admin sees why the map
  /// did not open instead of nothing happening.
  String? _keyError;

  @override
  void initState() {
    super.initState();
    _selectedLocation = widget.initialValue;
    _nameController.text = widget.initialValue?.displayName ?? '';
  }

  @override
  void didUpdateWidget(covariant LocationPickerField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialValue != oldWidget.initialValue) {
      _selectedLocation = widget.initialValue;
      _nameController.text = widget.initialValue?.displayName ?? '';
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  void _clearLocation() {
    setState(() {
      _selectedLocation = null;
      _keyError = null;
    });
    _nameController.clear();
    widget.onChanged(null);
  }

  void _onNameChanged(String value) {
    if (_selectedLocation == null) return;
    final updated = EventLocation(
      displayName: value,
      address: _selectedLocation!.address,
      lat: _selectedLocation!.lat,
      lng: _selectedLocation!.lng,
    );
    _selectedLocation = updated;
    widget.onChanged(updated);
  }

  Future<void> _openPicker() async {
    // iOS needs the Maps SDK key handed over before the first map view is
    // built; this is a no-op after the first call and on Android.
    final keyReady = await ensureGoogleMapsApiKey();
    if (!mounted) return;
    if (!keyReady) {
      setState(
        () => _keyError =
            'Map unavailable: the Maps SDK key did not reach iOS. '
            'Check the console for a 🗺️ MAPS KEY line.',
      );
      return;
    }
    final picked = await Navigator.of(context).push<EventLocation>(
      MaterialPageRoute(
        builder: (_) =>
            MapLocationPickerScreen(initialLocation: _selectedLocation),
        fullscreenDialog: true,
      ),
    );
    if (!mounted) return;
    _applyPickedLocation(picked);
  }

  void _applyPickedLocation(EventLocation? loc) {
    if (!mounted || loc == null) return;
    // Preserve a custom name the user already typed; only auto-fill when
    // they haven't deviated from the previous place's displayName.
    final hasCustomName =
        _selectedLocation != null &&
        _nameController.text.isNotEmpty &&
        _nameController.text != _selectedLocation!.displayName;
    final effectiveName = hasCustomName
        ? _nameController.text
        : loc.displayName;
    final emitted = hasCustomName
        ? EventLocation(
            displayName: effectiveName,
            address: loc.address,
            lat: loc.lat,
            lng: loc.lng,
          )
        : loc;
    setState(() {
      _selectedLocation = emitted;
      if (!hasCustomName) _nameController.text = loc.displayName;
    });
    widget.onChanged(emitted);
  }

  @override
  Widget build(BuildContext context) {
    final displayText = _selectedLocation?.displayName ?? '';
    final errorText = widget.validator?.call(_selectedLocation) ?? '';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        GestureDetector(
          onTap: _openPicker,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: context.appColors.surface,
              border: Border.all(color: context.appColors.onSurface),
              borderRadius: BorderRadius.circular(
                context.appDimensions.radiusCard,
              ),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.map_outlined,
                  size: 20,
                  color: context.appColors.textMuted,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: AppText.body(
                    displayText.isEmpty ? 'Pick on map' : displayText,
                    color: displayText.isEmpty
                        ? context.appColors.textMuted
                        : context.appColors.onSurface,
                  ),
                ),
                if (_selectedLocation != null)
                  GestureDetector(
                    onTap: _clearLocation,
                    child: Icon(
                      Icons.clear,
                      color: context.appColors.textMuted,
                      size: 18,
                    ),
                  ),
              ],
            ),
          ),
        ),
        if (_selectedLocation != null) ...[
          const VerticalGap.small(),
          TextField(
            controller: _nameController,
            onChanged: _onNameChanged,
            decoration: InputDecoration(
              labelText: 'Display name',
              hintText: _selectedLocation!.displayName,
              helperText: 'Override location name. Optional.',
              prefixIcon: const Icon(
                Icons.edit_location_alt_outlined,
                size: 20,
              ),
            ),
          ),
        ],
        if (_keyError != null) ...[
          const VerticalGap.tiny(),
          AppText.bodySmall(_keyError!, color: context.appColors.error),
        ],
        if (errorText.isNotEmpty) ...[
          const VerticalGap.tiny(),
          AppText.bodySmall(errorText, color: context.appColors.error),
        ],
      ],
    );
  }
}
