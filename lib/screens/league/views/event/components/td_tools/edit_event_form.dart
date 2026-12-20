import 'package:dgputt/services/league/season_service.dart';

import 'package:dgputt/components/check_in_mode_picker.dart';
import 'package:dgputt/components/info_header.dart';
import 'package:dgputt/components/loading_dialog.dart';
import 'package:dgputt/components/success_snackbar.dart';
import 'package:dgputt/components/error_snackbar.dart';
import 'package:dgputt/constants/constants.dart';
import 'package:dgputt/design_system/app_button.dart';
import 'package:dgputt/models/check_in_mode.dart';
import 'package:dgputt/models/league_models.dart';
import 'package:dgputt/models/league_event_enums.dart';
import 'package:dgputt/utils/baskets_validator.dart';
import 'package:dgputt/providers/league_event_provider.dart';
import 'package:dgputt/providers/setting_provider.dart';
import 'package:dgputt/screens/league/components/form_element_container.dart';
import 'package:dgputt/screens/league/views/event/components/td_tools/delete_event.dart';
import 'package:dgputt/screens/league/views/event/components/td_tools/round_format_editor.dart';
import 'package:dgputt/screens/league/views/event/shared/td_tools/td_setup_summary.dart';
import 'package:material_ui/material_ui.dart';
import 'package:dgputt/components/flex_end_date_field.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:dgputt/models/format_config.dart';
import 'package:dgputt/providers/league/active_league/active_league_provider.dart';
import 'package:dgputt/screens/league/views/league/components/edit_league/components/admins/edit_league_admins.dart';
import 'package:dgputt/components/location_picker_field.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/horizontal_gap.dart';
import 'package:dgputt/models/event_location.dart';

class EditEventForm extends StatefulWidget {
  const EditEventForm({super.key});

  @override
  State<EditEventForm> createState() => _EditEventFormState();
}

class _EditEventFormState extends State<EditEventForm> {
  final _formKey = GlobalKey<FormState>();

  DateTime dateTime = DateTime(1989, 01, 18, 18, 00);
  DateTime initialDate = DateTime.now();

  /// Flex only: when the event stops taking new rounds. Null for no end.
  DateTime? flexEndDate;

  CheckInMode checkInMode = CheckInMode.none;
  bool winByTwo = false;
  bool allowDraws = false;
  bool ratingEnabled = false;
  bool countsInAllFormats = true;
  bool maxSetsEnabled = false;
  final TextEditingController pointsToWinController = TextEditingController();
  final TextEditingController maxSetsController = TextEditingController();
  final TextEditingController basketsController = TextEditingController();
  int? _localDstIndex; // local-only until saved
  List<String> _dst = [];
  // StormPutt (18/36) local selection
  int _stormPuttPutts = 36;

  // Bumped to rebuild the format and type pickers from the provider when a
  // change is cancelled or refused, since a dropdown keeps its own selection.
  int _formatPickerRevision = 0;

  TextEditingController descriptionController = TextEditingController();
  TextEditingController locationController = TextEditingController();
  TextEditingController eventTitleController = TextEditingController();
  TextEditingController limitController = TextEditingController();
  final TextEditingController divisionController = TextEditingController();
  String? selectedSeasonId;
  List<LeagueSeason> availableSeasons = const <LeagueSeason>[];
  bool seasonsEnabledForLeague = false;

  bool divisionsEnabled = false;
  List<String> divisions = <String>[];
  String divisionsError = '';
  DoublesPairingMode _doublesPairingMode = DoublesPairingMode.random;

  bool isOnline = false;
  EventLocation? _locationData;

  // PIN (standalone events only)
  bool _standaloneUsePin = false;
  final TextEditingController _standalonePinController =
      TextEditingController();
  String _standalonePinError = '';

  EventLocation? get _locationPickerInitialValue {
    if (_locationData != null) return _locationData;
    final String locationText = locationController.text.trim();
    if (locationText.isEmpty ||
        locationText.toLowerCase() == 'online' ||
        locationText.toLowerCase() == 'remote') {
      return null;
    }
    return EventLocation(displayName: locationText, address: locationText);
  }

  bool allowsGrouping = false; // Flex-only toggle
  final TextEditingController minGroupSizeController = TextEditingController();
  final TextEditingController maxGroupSizeController = TextEditingController();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final settings = Provider.of<SettingsProvider>(context, listen: false);
    if (settings.units == 'Meter') {
      _dst = List<String>.from(settings.meterDstFull);
    } else {
      _dst = List<String>.from(settings.feetDstFull);
    }
  }

  Future<void> pickDateTime() async {
    DateTime? date = await pickDate();
    if (date == null) return;

    TimeOfDay? time = await pickTime();
    if (time == null) return;

    setState(() {
      dateTime = DateTime(
        date.year,
        date.month,
        date.day,
        time.hour,
        time.minute,
      );
    });
  }

  Future<DateTime?> pickDate() => showDatePicker(
    context: context,
    initialDate: initialDate,
    firstDate: DateTime(2022),
    lastDate: DateTime(2100),
  );

  Future<TimeOfDay?> pickTime() => showTimePicker(
    context: context,
    initialTime: TimeOfDay(hour: dateTime.hour, minute: dateTime.minute),
  );

  String _normalizeDivisionCode(String value) {
    final String trimmed = value.trim().toUpperCase();
    if (trimmed.isEmpty) return '';
    return trimmed.length > 4 ? trimmed.substring(0, 4) : trimmed;
  }

  List<String> _normalizeDivisionsList(List<String> raw) {
    final List<String> normalized = <String>[];
    for (final code in raw) {
      final String normalizedCode = _normalizeDivisionCode(code);
      if (normalizedCode.isEmpty) continue;
      if (!normalized.contains(normalizedCode)) {
        normalized.add(normalizedCode);
      }
    }
    return normalized;
  }

  int _minAllowedSetsForPointsToWin() {
    final int points = int.tryParse(pointsToWinController.text.trim()) ?? 11;
    return (points / 3).ceil();
  }

  void _addDivision() {
    final String code = _normalizeDivisionCode(divisionController.text);
    if (code.isEmpty) {
      setState(() => divisionsError = 'Enter a division code');
      return;
    }
    if (divisions.contains(code)) {
      setState(() => divisionsError = 'Division already added');
      return;
    }
    setState(() {
      divisions.add(code);
      divisionsError = '';
      divisionController.clear();
    });
  }

  void _removeDivision(String code) {
    setState(() {
      divisions.remove(code);
      if (divisions.isEmpty) {
        divisionsError = '';
      }
    });
  }

  @override
  void initState() {
    super.initState();
    LeagueEventProvider eventProvider = Provider.of<LeagueEventProvider>(
      context,
      listen: false,
    );
    LeagueEvent activeEvent = eventProvider.activeEvent!;

    // Parse and set the initial date and time
    dateTime = DateTime.parse(activeEvent.date!);
    initialDate = dateTime;
    flexEndDate = activeEvent.endDateTime;
    checkInMode = activeEvent.resolvedCheckInMode;
    winByTwo = activeEvent.winByTwo ?? false;
    allowDraws = activeEvent.allowDraws;
    ratingEnabled = activeEvent.ratingEnabled ?? false;
    countsInAllFormats = activeEvent.countsInAllFormats;
    maxSetsEnabled = activeEvent.maxSetsEnabled ?? false;
    pointsToWinController.text = (activeEvent.pointsToWin ?? 11).toString();
    maxSetsController.text = (activeEvent.maxSets ?? '').toString();
    basketsController.text = (activeEvent.baskets ?? '').toString();
    _localDstIndex = activeEvent.roundValueFor(0);
    final activeLeagueProvider = Provider.of<ActiveLeagueProvider>(
      context,
      listen: false,
    );
    final league = activeLeagueProvider.activeLeague;
    _standaloneUsePin = league?.usePin ?? false;
    _standalonePinController.text = league?.pin ?? '';
    if (activeLeagueProvider.isStandaloneSingleEventContext) {
      _loadStandalonePin(activeLeagueProvider);
    }

    seasonsEnabledForLeague = league?.seasonsEnabled ?? false;
    availableSeasons = SeasonService.distinctById(
      league?.seasons ?? const <LeagueSeason>[],
    );
    // The event's season can be one the league no longer has: auto-assign
    // deletes seasons, and moved events bring their own.
    selectedSeasonId =
        SeasonService.selectableId(
          activeEvent.seasonId,
          availableSeasons,
          fallbackId: league?.activeSeasonId,
        ) ??
        (availableSeasons.isNotEmpty ? availableSeasons.first.id : null);

    allowsGrouping = activeEvent.allowsGrouping ?? false;
    // StormPutt default putts (18/36) from event or default 36
    _stormPuttPutts = activeEvent.roundValueFor(0) == 18 ? 18 : 36;
    divisions = _normalizeDivisionsList(league?.divisions ?? const <String>[]);
    divisionsEnabled =
        (activeEvent.divisionsEnabled ?? false) && divisions.isNotEmpty;
    _doublesPairingMode = activeEvent.doublesPairingMode;

    // Defaults for group size come from the model: min=1, max=5 (if null)
    final int effectiveMin = activeEvent.minGroupSize ?? 1;
    final int effectiveMax = activeEvent.maxGroupSize ?? 5;
    minGroupSizeController.text = effectiveMin.toString();
    maxGroupSizeController.text = effectiveMax.toString();

    // Initialize controllers with existing event data
    eventTitleController.text = activeEvent.title!;
    locationController.text = activeEvent.location ?? '';
    final locationLower = (activeEvent.location ?? '').toLowerCase();
    isOnline = locationLower == 'online' || locationLower == 'remote';
    _locationData = activeEvent.locationData;
    limitController.text = '';
    if (activeEvent.limit != null && activeEvent.limit! > 0) {
      limitController.text = activeEvent.limit.toString();
    }
    descriptionController.text = activeEvent.description!;
  }

  /// Shows the PIN admins keep in /_pinSecrets, unless the admin has
  /// already started editing it.
  Future<void> _loadStandalonePin(ActiveLeagueProvider leagueProvider) async {
    final String shown = _standalonePinController.text;
    final String pin = await leagueProvider.loadPinForAdmin();
    if (!mounted || _standalonePinController.text != shown) return;
    _standalonePinController.text = pin;
  }

  @override
  void dispose() {
    // Dispose controllers to free up resources
    eventTitleController.dispose();
    locationController.dispose();
    limitController.dispose();
    descriptionController.dispose();
    minGroupSizeController.dispose();
    maxGroupSizeController.dispose();
    divisionController.dispose();
    pointsToWinController.dispose();
    maxSetsController.dispose();
    basketsController.dispose();
    _standalonePinController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => FocusScope.of(context).unfocus(),
      child: Form(
        key: _formKey,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [buildEditEventFormFields(), buildActionButtons()],
        ),
      ),
    );
  }

  /// Edits the format round 1 plays, also for rounds that still share it.
  Future<void> _editStartingFormat(
    BuildContext context,
    LeagueEventProvider provider,
  ) => editRoundFormat(
    context,
    provider,
    rounds: provider.startingFormatRounds,
    title: 'Starting format',
  );

  /// An event switched to cornhole has no distance yet, and can't be saved
  /// without one, so it can still be picked after the start.
  bool _distanceLocked(LeagueEventProvider value) {
    final int? saved = value.activeEvent?.roundValueFor(0);
    return value.startingFormatLocked &&
        saved != null &&
        saved >= 0 &&
        saved < _dst.length;
  }

  /// Asks, then switches the event to the picked format or type.
  ///
  /// The change is saved straight away rather than with Save Changes: every
  /// format-specific field below depends on the event's format, and the
  /// Stations editor saves its layout onto the event as it stands.
  Future<void> _changeFormatOrType(
    LeagueEventProvider provider, {
    EventFormat? format,
    EventType? type,
    PlayerMode? mode,
  }) async {
    final EventFormat newFormat = format ?? provider.eventFormat;
    final EventType newType = type ?? provider.eventType;
    final PlayerMode newMode = mode ?? provider.playerMode;
    if (newFormat == provider.eventFormat &&
        newType == provider.eventType &&
        newMode == provider.playerMode) {
      return;
    }
    final bool modeOnly =
        newFormat == provider.eventFormat && newType == provider.eventType;
    // Only a switch into Stations needs a layout picked straight away.
    final bool becomesStations =
        newFormat == EventFormat.stations &&
        provider.eventFormat != EventFormat.stations;
    final bool dropsTeams =
        newMode == PlayerMode.singles &&
        provider.players.any((p) => provider.pairIdForUid(p.uid) != null);
    void resetPickers() => setState(() => _formatPickerRevision++);

    if (newFormat == EventFormat.cornhole && newType == EventType.flex) {
      showErrorSnackbar(
        'Not allowed',
        'Cornhole cannot be combined with Flex. Choose Classic or another format.',
        context,
      );
      resetPickers();
      return;
    }

    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: AppText.heading2(
          modeOnly
              ? 'Change to ${newMode == PlayerMode.doubles ? 'doubles' : 'singles'}?'
              : 'Change format?',
        ),
        content: AppText.body(
          modeOnly
              ? 'This is saved right away. Registered players stay '
                    'registered${dropsTeams ? ', and the teams are taken apart' : ''}. '
                    'A bracket or match draw is removed so it can be drawn again.'
              : 'This is saved right away. Registered players stay registered. '
                    'Settings for the old format are reset, and a bracket or match '
                    'draw is removed so it can be drawn again.'
                    '${dropsTeams ? ' Teams are taken apart.' : ''}',
        ),
        actions: [
          AppButton.ghost(
            label: 'Cancel',
            onPressed: () => Navigator.of(dialogContext).pop(false),
          ),
          AppButton.primary(
            label: 'Change',
            onPressed: () => Navigator.of(dialogContext).pop(true),
          ),
        ],
      ),
    );
    if (!mounted) return;
    if (confirmed != true) {
      resetPickers();
      return;
    }

    showLoadingDialog(
      context: context,
      title: 'Changing format',
      spinnerColor: context.appColors.success,
    );
    String? error;
    try {
      await provider.changeFormatAndType(
        format: newFormat,
        type: newType,
        mode: newMode,
        context: context,
      );
    } on StateError catch (e) {
      error = e.message;
    } catch (e) {
      error = 'Could not change the format. Try again.';
      if (kDebugMode) debugPrint('changeFormatAndType failed: $e');
    }
    if (!mounted) return;
    Navigator.of(context).pop(); // Close loading dialog

    if (error != null) {
      showErrorSnackbar('Not changed', error, context);
      resetPickers();
      return;
    }

    final LeagueEvent? e = provider.activeEvent;
    setState(() {
      _formatPickerRevision++;
      _localDstIndex = e?.roundValueFor(0);
      _stormPuttPutts = e?.roundValueFor(0) == 18 ? 18 : 36;
      _doublesPairingMode = provider.doublesPairingMode;
      if (newType == EventType.flex) checkInMode = CheckInMode.none;
    });

    if (becomesStations) {
      await _editStartingFormat(context, provider);
    }
  }

  /// Asks before saving an end time that has already passed, which stops
  /// new rounds straight away.
  Future<bool> _confirmEndInPast() async {
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: AppText.heading2('End the event now?'),
        content: AppText.body(
          'This end time has already passed, so players can no longer start '
          'a round once you save. A round already started can still be saved. '
          'Results come when you finish the event.',
        ),
        actions: [
          AppButton.ghost(
            label: 'Cancel',
            onPressed: () => Navigator.of(dialogContext).pop(false),
          ),
          AppButton.primary(
            label: 'Save',
            onPressed: () => Navigator.of(dialogContext).pop(true),
          ),
        ],
      ),
    );
    return confirmed == true;
  }

  /// How doubles teams are formed. It sits under the Singles/Doubles
  /// switch, so picking Doubles asks this straight away. Saved with Save
  /// Changes.
  List<Widget> _buildDoublesPairingPicker(LeagueEventProvider value) {
    return [
      const InfoHeader(
        text: 'How teams are formed',
        dialogContent:
            'Choose whether players pick partners themselves, the '
            'admin sets the pairs up (at random or balanced by '
            'rating), or teams float: drawn fresh every round, with '
            'no repeated partnerships until every combination has '
            'been used.',
      ),
      const VerticalGap.tiny(),
      Builder(
        builder: (context) {
          final bool floatAvailable = floatingTeamsAllowed(
            format: value.eventFormat,
            type: value.eventType,
          );
          // Switching in or out of floating teams mid-event would
          // strand the rounds already drawn, so it locks once any
          // match exists.
          final bool locked = value.matchesPerRound.values.any(
            (m) => m.isNotEmpty,
          );
          return DropdownButtonFormField<DoublesPairingMode>(
            initialValue: _doublesPairingMode,
            // The labels are longer than the field is wide on a
            // phone, so the menu takes the full width.
            isExpanded: true,
            decoration: InputDecoration(
              labelText: 'Partner selection',
              helperText: locked
                  ? 'Locked once matches have been created'
                  : null,
            ),
            items: [
              const DropdownMenuItem(
                value: DoublesPairingMode.manual,
                child: Text('Players choose partners'),
              ),
              const DropdownMenuItem(
                value: DoublesPairingMode.random,
                child: Text('Admin pairing'),
              ),
              if (floatAvailable ||
                  _doublesPairingMode == DoublesPairingMode.float)
                const DropdownMenuItem(
                  value: DoublesPairingMode.float,
                  child: Text('Floating teams'),
                ),
            ],
            onChanged: locked
                ? null
                : (DoublesPairingMode? mode) {
                    if (mode == null) return;
                    setState(() => _doublesPairingMode = mode);
                  },
          );
        },
      ),
      const VerticalGap.small(),
    ];
  }

  Widget _buildFormatAndTypeSection(LeagueEventProvider value) {
    final String? lockReason = value.formatChangeLockReason;
    final bool locked = lockReason != null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const InfoHeader(
          text: 'Format & Type',
          dialogContent:
              'Change the game format, competition type, or singles and '
              'doubles. Registered players '
              'stay registered. This is locked once any score is saved, even '
              'after the event has started.',
        ),
        const VerticalGap.tiny(),
        DropdownButtonFormField<EventType>(
          key: ValueKey('type-${value.eventType.name}-$_formatPickerRevision'),
          initialValue: value.eventType,
          decoration: const InputDecoration(labelText: 'Competition Type'),
          items: [
            const DropdownMenuItem(
              value: EventType.classic,
              child: Text('Classic (everyone together)'),
            ),
            DropdownMenuItem(
              value: EventType.flex,
              enabled: value.eventFormat != EventFormat.cornhole,
              child: const Text('Flex (play anytime)'),
            ),
            const DropdownMenuItem(
              value: EventType.bracket,
              child: Text('Bracket (single elimination)'),
            ),
            // Older events can carry a type no longer offered for new ones.
            if (value.eventType == EventType.team)
              const DropdownMenuItem(
                value: EventType.team,
                child: Text('Team'),
              ),
          ],
          onChanged: locked
              ? null
              : (EventType? t) {
                  if (t != null) _changeFormatOrType(value, type: t);
                },
        ),
        const VerticalGap.medium(),
        DropdownButtonFormField<EventFormat>(
          key: ValueKey(
            'format-${value.eventFormat.name}-$_formatPickerRevision',
          ),
          initialValue: value.eventFormat,
          decoration: const InputDecoration(labelText: 'Game Format'),
          items: [
            const DropdownMenuItem(
              value: EventFormat.stormputt,
              child: Text('StormPutt'),
            ),
            const DropdownMenuItem(
              value: EventFormat.stations,
              child: Text('Stations'),
            ),
            DropdownMenuItem(
              value: EventFormat.cornhole,
              enabled: value.eventType != EventType.flex,
              child: const Text('Cornhole'),
            ),
          ],
          onChanged: locked
              ? null
              : (EventFormat? f) {
                  if (f != null) _changeFormatOrType(value, format: f);
                },
        ),
        const VerticalGap.medium(),
        // Same picker as Location / Online.
        ToggleButtons(
          isSelected: [
            value.playerMode == PlayerMode.singles,
            value.playerMode == PlayerMode.doubles,
          ],
          onPressed: locked
              ? null
              : (int i) =>
                    _changeFormatOrType(value, mode: PlayerMode.values[i]),
          children: const [
            Padding(
              padding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.person, size: 16),
                  HorizontalGap.tiny(),
                  Text('Singles'),
                ],
              ),
            ),
            Padding(
              padding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.people, size: 16),
                  HorizontalGap.tiny(),
                  Text('Doubles'),
                ],
              ),
            ),
          ],
        ),
        if (value.playerMode == PlayerMode.doubles) ...[
          const VerticalGap.medium(),
          ..._buildDoublesPairingPicker(value),
        ],
        if (locked) ...[
          const VerticalGap.tiny(),
          AppText.bodySmall(lockReason),
        ],
        const VerticalGap.small(),
      ],
    );
  }

  Padding buildActionButtons() {
    LeagueEventProvider eventProvider = Provider.of<LeagueEventProvider>(
      context,
      listen: false,
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 20.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          DeleteEvent(value: eventProvider),
          AppButton.primary(
            icon: Icons.check,
            label: 'Save Changes',
            onPressed: () async {
              if (_formKey.currentState?.validate() ?? false) {
                if (divisionsEnabled && divisions.isEmpty) {
                  setState(() {
                    divisionsError = 'Add at least one division';
                  });
                  return;
                }
                final activeLeagueProviderEarly =
                    Provider.of<ActiveLeagueProvider>(context, listen: false);
                if (activeLeagueProviderEarly.isStandaloneSingleEventContext &&
                    _standaloneUsePin) {
                  final String p = _standalonePinController.text.trim();
                  final bool valid =
                      p.length == 4 &&
                      p.codeUnits.every((c) => c >= 48 && c <= 57);
                  if (!valid) {
                    setState(
                      () =>
                          _standalonePinError = 'PIN must be exactly 4 digits',
                    );
                    return;
                  }
                }
                // Flex end: must follow the start, and moving it into the
                // past closes scoring at once, so that is confirmed first.
                final bool isFlexNow =
                    eventProvider.eventType == EventType.flex;
                final String? endError = isFlexNow
                    ? FlexEndDateField.errorFor(dateTime, flexEndDate)
                    : null;
                if (endError != null) {
                  showErrorSnackbar('Check the end time', endError, context);
                  return;
                }
                final DateTime? savedEnd =
                    eventProvider.activeEvent?.endDateTime;
                final DateTime? pickedEnd = flexEndDate;
                if (isFlexNow &&
                    pickedEnd != null &&
                    pickedEnd != savedEnd &&
                    !pickedEnd.isAfter(DateTime.now()) &&
                    !eventProvider.finished) {
                  final bool closeNow = await _confirmEndInPast();
                  if (!closeNow || !mounted) return;
                }
                // An event switched to cornhole starts without a distance.
                final int? pickedDst = _localDstIndex;
                if (eventProvider.eventFormat == EventFormat.cornhole &&
                    (pickedDst == null ||
                        pickedDst < 0 ||
                        pickedDst >= _dst.length)) {
                  showErrorSnackbar(
                    'Missing distance',
                    'Pick a distance for the cornhole event.',
                    context,
                  );
                  return;
                }
                showLoadingDialog(
                  context: context,
                  title: 'Saving changes',
                  spinnerColor: kGreenC,
                );
                final LeagueEvent e = eventProvider.activeEvent!;

                // Compute per-field diffs: only send values that actually changed
                final String? newTitle = eventTitleController.text.isEmpty
                    ? null
                    : (eventTitleController.text != e.title
                          ? eventTitleController.text
                          : null);

                final String newIso = dateTime.toIso8601String();
                final String? newDate = (newIso != e.date) ? newIso : null;

                final bool flexEndChanged =
                    eventProvider.eventType == EventType.flex &&
                    flexEndDate != e.endDateTime;
                final String? newEndDate = flexEndChanged
                    ? flexEndDate?.toIso8601String()
                    : null;
                final bool clearEndDate = flexEndChanged && flexEndDate == null;

                final String currentLocationText = locationController.text;
                final String? newLocation = currentLocationText.isEmpty
                    ? null
                    : (currentLocationText != e.location
                          ? currentLocationText
                          : null);
                // locationData: send if changed, or null to clear when Online.
                final EventLocation? newLocationData = isOnline
                    ? null
                    : _locationData;
                final bool locationDataChanged =
                    newLocationData != e.locationData;
                final bool clearLocationData =
                    isOnline && e.locationData != null;

                final CheckInMode effectiveCheckInMode =
                    CheckInModePicker.effectiveMode(
                      checkInMode,
                      venueHasCoordinates:
                          !isOnline && _locationData?.hasCoordinates == true,
                    );
                final CheckInMode? newCheckInMode =
                    (effectiveCheckInMode != e.resolvedCheckInMode)
                    ? effectiveCheckInMode
                    : null;

                int? parsedLimit = limitController.text.isEmpty
                    ? null
                    : int.tryParse(limitController.text);
                final int? newLimit =
                    (parsedLimit != null && parsedLimit != e.limit)
                    ? parsedLimit
                    : null;

                final String? newDescription =
                    descriptionController.text.isEmpty
                    ? null
                    : (descriptionController.text != e.description
                          ? descriptionController.text
                          : null);
                String? newSeasonId;
                // Read before the awaits below, which the context cannot cross.
                final ActiveLeagueProvider seasonLeague = context
                    .read<ActiveLeagueProvider>();
                if (seasonsEnabledForLeague) {
                  if (seasonLeague.activeLeague?.seasonMode.isAuto ?? false) {
                    // The season follows the date, so only a new date moves it.
                    final String? derived = newDate == null
                        ? null
                        : await seasonLeague.autoSeasonIdFor(dateTime);
                    newSeasonId = derived != e.seasonId ? derived : null;
                  } else {
                    newSeasonId = (selectedSeasonId != e.seasonId)
                        ? selectedSeasonId
                        : null;
                  }
                }

                final bool currentWinByTwo = winByTwo;
                final bool? newWinByTwo =
                    (currentWinByTwo != (e.winByTwo ?? false))
                    ? currentWinByTwo
                    : null;
                final bool? newAllowDraws =
                    eventProvider.eventFormat == EventFormat.cornhole &&
                        allowDraws != e.allowDraws
                    ? allowDraws
                    : null;
                final bool? newRatingEnabled =
                    ratingEnabled != (e.ratingEnabled ?? false)
                    ? ratingEnabled
                    : null;
                final bool? newCountsInAllFormats =
                    countsInAllFormats != e.countsInAllFormats
                    ? countsInAllFormats
                    : null;
                int? newBaskets;
                bool clearBaskets = false;
                if (eventProvider.eventFormat == EventFormat.cornhole) {
                  final int? parsedBaskets = int.tryParse(
                    basketsController.text.trim(),
                  );
                  if (parsedBaskets == null) {
                    clearBaskets = e.baskets != null;
                  } else if (parsedBaskets != e.baskets) {
                    newBaskets = parsedBaskets;
                  }
                }
                int? newPointsToWin;
                if (eventProvider.eventFormat == EventFormat.cornhole) {
                  final String rawPoints = pointsToWinController.text.trim();
                  final int? parsedPoints = int.tryParse(rawPoints);
                  if (parsedPoints != null &&
                      parsedPoints != (e.pointsToWin ?? 11)) {
                    newPointsToWin = parsedPoints;
                  }
                }
                final bool? newMaxSetsEnabled =
                    eventProvider.eventFormat == EventFormat.cornhole
                    ? (maxSetsEnabled != (e.maxSetsEnabled ?? false)
                          ? maxSetsEnabled
                          : null)
                    : null;
                int? newMaxSets;
                if (eventProvider.eventFormat == EventFormat.cornhole &&
                    maxSetsEnabled) {
                  final int? parsedMaxSets = int.tryParse(
                    maxSetsController.text.trim(),
                  );
                  if (parsedMaxSets != null && parsedMaxSets != e.maxSets) {
                    newMaxSets = parsedMaxSets;
                  }
                }

                final bool? newAllowsGrouping =
                    (allowsGrouping != (e.allowsGrouping ?? false))
                    ? allowsGrouping
                    : null;

                final int? newMinGroupSize =
                    allowsGrouping && minGroupSizeController.text.isNotEmpty
                    ? int.tryParse(minGroupSizeController.text)
                    : null;
                final int? newMaxGroupSize =
                    allowsGrouping && maxGroupSizeController.text.isNotEmpty
                    ? int.tryParse(maxGroupSizeController.text)
                    : null;
                final bool? newDivisionsEnabled =
                    (divisionsEnabled != (e.divisionsEnabled ?? false))
                    ? divisionsEnabled
                    : null;
                final DoublesPairingMode? newDoublesPairingMode =
                    (e.playerMode == PlayerMode.doubles &&
                        _doublesPairingMode != e.doublesPairingMode)
                    ? _doublesPairingMode
                    : null;
                final List<String> normalizedDivisions =
                    _normalizeDivisionsList(divisions);
                final activeLeagueProvider = seasonLeague;
                final bool isStandalone =
                    activeLeagueProvider.isStandaloneSingleEventContext;
                final List<String> existingDivisions = _normalizeDivisionsList(
                  activeLeagueProvider.activeLeague?.divisions ??
                      const <String>[],
                );
                // For league events, persist divisions on the league itself.
                // For standalone events, updateLeagueDivisions is a no-op
                // (leagueRef is null), so we pass them directly to editEvent.
                if (!isStandalone) {
                  if (divisionsEnabled && normalizedDivisions.isNotEmpty) {
                    await activeLeagueProvider.updateLeagueDivisions(
                      normalizedDivisions,
                    );
                  } else if (!listEquals(
                        normalizedDivisions,
                        existingDivisions,
                      ) &&
                      normalizedDivisions.isNotEmpty) {
                    await activeLeagueProvider.updateLeagueDivisions(
                      normalizedDivisions,
                    );
                  }
                }

                // For standalone events, compute divisions diff to pass directly.
                final List<String>? newDivisions =
                    isStandalone &&
                        !listEquals(normalizedDivisions, existingDivisions)
                    ? normalizedDivisions
                    : null;

                // Round 1's putts or distance, while it can still change.
                final int? picked = switch (eventProvider.eventFormat) {
                  EventFormat.stormputt
                      when !eventProvider.startingFormatLocked =>
                    _stormPuttPutts,
                  EventFormat.cornhole when !_distanceLocked(eventProvider) =>
                    _localDstIndex,
                  _ => null,
                };
                final int? newStartingValue = picked != e.roundValueFor(0)
                    ? picked
                    : null;

                await eventProvider.editEvent(
                  title: newTitle,
                  dateTime: newDate,
                  endDate: newEndDate,
                  clearEndDate: clearEndDate,
                  location: newLocation,
                  locationData: locationDataChanged ? newLocationData : null,
                  clearLocationData: clearLocationData,
                  checkInMode: newCheckInMode,
                  maxPlayers: newLimit,
                  description: newDescription,
                  winByTwo: newWinByTwo,
                  allowDraws: newAllowDraws,
                  baskets: newBaskets,
                  clearBaskets: clearBaskets,
                  ratingEnabled: newRatingEnabled,
                  pointsToWin: newPointsToWin,
                  maxSetsEnabled: newMaxSetsEnabled,
                  maxSets: newMaxSets,
                  allowsGrouping: newAllowsGrouping,
                  minGroupSize: newMinGroupSize,
                  maxGroupSize: newMaxGroupSize,
                  startingValue: newStartingValue,
                  divisionsEnabled: newDivisionsEnabled,
                  divisions: newDivisions,
                  seasonId: newSeasonId,
                  doublesPairingMode: newDoublesPairingMode,
                  countsInAllFormats: newCountsInAllFormats,
                );
                if (isStandalone) {
                  await activeLeagueProvider.updateStandaloneEventPin(
                    usePin: _standaloneUsePin,
                    pin: _standaloneUsePin
                        ? _standalonePinController.text.trim()
                        : '',
                  );
                } else {
                  // The league keeps its own copy of every event, read once
                  // when the league was opened. Without this the leaderboard
                  // and the events list go on showing the settings this edit
                  // just replaced.
                  await activeLeagueProvider.refreshLeagueData(false);
                }
                if (!mounted) return;
                Navigator.of(context).pop(); // Close loading dialog
                Navigator.of(context).pop(); // Navigate back or close form

                if (!mounted) return;

                showSuccessSnackbar(
                  'Event Edited',
                  '${e.title} was successfully edited',
                  context,
                );
              } else {
                return;
              }
            },
          ),
        ],
      ),
    );
  }

  Widget _buildDivisionsEditor() {
    final bool isDoublesEvent =
        Provider.of<LeagueEventProvider>(context, listen: false).playerMode ==
        PlayerMode.doubles;
    final String divisionSubtitle = isDoublesEvent
        ? 'Teams set their division in the team name menu'
        : 'Players choose a division at sign-up';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Material(
          color: context.appColors.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8),
            side: BorderSide(color: context.appColors.textMuted, width: 0.5),
          ),
          clipBehavior: Clip.antiAlias,
          child: SwitchListTile.adaptive(
            activeTrackColor: context.appColors.secondary,
            contentPadding: const EdgeInsets.symmetric(horizontal: 14),
            value: divisionsEnabled,
            onChanged: (v) {
              setState(() {
                divisionsEnabled = v;
                if (!divisionsEnabled) {
                  divisionsError = '';
                } else if (divisions.isEmpty) {
                  final league = Provider.of<ActiveLeagueProvider>(
                    context,
                    listen: false,
                  ).activeLeague;
                  divisions = _normalizeDivisionsList(
                    league?.divisions ?? const <String>[],
                  );
                }
              });
            },
            title: AppText.body(
              divisionsEnabled ? 'Divisions ENABLED' : 'Divisions DISABLED',
            ),
            subtitle: AppText.label(divisionSubtitle),
          ),
        ),
        if (divisionsEnabled) ...[
          const VerticalGap.tiny(),
          TextFormField(
            controller: divisionController,
            textCapitalization: TextCapitalization.characters,
            maxLength: 4,
            inputFormatters: [
              LengthLimitingTextInputFormatter(4),
              const _UpperCaseTextFormatter(),
            ],
            decoration: InputDecoration(
              labelText: 'Add division (max 4 characters)',
              suffixIcon: IconButton(
                onPressed: _addDivision,
                icon: const Icon(Icons.add),
              ),
            ),
            onFieldSubmitted: (_) => _addDivision(),
          ),
          if (divisionsError.isNotEmpty)
            AppText.bodySmall(divisionsError, color: context.appColors.error),
          if (divisions.isNotEmpty) ...[
            const VerticalGap.tiny(),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: divisions
                  .map(
                    (code) => Chip(
                      label: AppText.bodySmall(
                        code,
                        fontWeight: FontWeight.bold,
                      ),
                      onDeleted: () => _removeDivision(code),
                      deleteIconColor: context.appColors.textMuted,
                      backgroundColor: context.appColors.surfaceMuted,
                    ),
                  )
                  .toList(),
            ),
          ],
        ],
      ],
    );
  }

  SizedBox buildEditEventFormFields() {
    return SizedBox(
      height: MediaQuery.sizeOf(context).height * 0.6,
      child: Consumer<LeagueEventProvider>(
        builder: (context, value, _) {
          return ListView(
            children: [
              const InfoHeader(
                text: 'Event Title*',
                dialogContent: 'Pick an Event Name followed by a number, for example: DreamLeague 1',
              ),
              const VerticalGap.tiny(),
              TextFormField(
                maxLength: 20,
                keyboardType: TextInputType.text,
                controller: eventTitleController,
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return 'Please enter a title';
                  }
                  return null;
                },
              ),
              const InfoHeader(
                text: 'Date and Time*',
                dialogContent: 'Set the date and time for the event.',
              ),
              const VerticalGap.tiny(),
              InkWell(
                onTap: () async {
                  await pickDateTime();
                  setState(() {});
                },
                child: FormElementContainer(
                  alignment: Alignment.centerLeft,
                  child: Padding(
                    padding: const EdgeInsets.only(left: 16),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        AppText.body(
                          '${dateTime.day}.${dateTime.month}.${dateTime.year} - ${dateTime.hour.toString().padLeft(2, '0')}:${dateTime.minute.toString().padLeft(2, '0')}',
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              Selector<LeagueEventProvider, bool>(
                selector: (_, p) => p.eventType == EventType.flex,
                builder: (context, isFlex, _) {
                  if (!isFlex) return const SizedBox.shrink();
                  return Padding(
                    padding: const EdgeInsets.only(top: 16),
                    child: FlexEndDateField(
                      start: dateTime,
                      end: flexEndDate,
                      onChanged: (DateTime? value) =>
                          setState(() => flexEndDate = value),
                    ),
                  );
                },
              ),
              const VerticalGap.small(),
              const InfoHeader(
                text: 'Location*',
                dialogContent: 'The Location of the event.',
              ),
              const VerticalGap.tiny(),

              // ── Location / Online toggle ──────────────────────────────────
              ToggleButtons(
                isSelected: [!isOnline, isOnline],
                onPressed: (idx) {
                  setState(() {
                    if (idx == 0 && isOnline) {
                      isOnline = false;
                      locationController.clear();
                      _locationData = null;
                    } else if (idx == 1 && !isOnline) {
                      isOnline = true;
                      locationController.text = 'Online';
                      _locationData = null;
                    }
                  });
                },
                children: const [
                  Padding(
                    padding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.location_on, size: 16),
                        SizedBox(width: 6),
                        Text('Location'),
                      ],
                    ),
                  ),
                  Padding(
                    padding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.wifi, size: 16),
                        SizedBox(width: 6),
                        Text('Online'),
                      ],
                    ),
                  ),
                ],
              ),

              const VerticalGap.small(),

              // ── Content based on toggle ───────────────────────────────────
              if (isOnline)
                AppText.bodySmall(
                  'The event does not have a physical location. Players join from where they are.',
                  color: context.appColors.textMuted,
                )
              else
                LocationPickerField(
                  initialValue: _locationPickerInitialValue,
                  onChanged: (loc) {
                    setState(() {
                      _locationData = loc;
                      locationController.text = loc?.displayName ?? '';
                    });
                  },
                  validator: (loc) {
                    if (isOnline) return null;
                    if (loc == null && locationController.text.isEmpty) {
                      return 'Please select a location';
                    }
                    return null;
                  },
                ),
              if (seasonsEnabledForLeague &&
                  availableSeasons.isNotEmpty &&
                  !(context
                          .read<ActiveLeagueProvider>()
                          .activeLeague
                          ?.seasonMode
                          .isAuto ??
                      false)) ...[
                const VerticalGap.small(),
                const InfoHeader(
                  text: 'Season',
                  dialogContent: 'Assign this event to a season. Defaults to the active season.',
                ),
                const VerticalGap.tiny(),
                DropdownButtonFormField<String>(
                  initialValue: selectedSeasonId,
                  items: availableSeasons
                      .map(
                        (s) =>
                            DropdownMenuItem(value: s.id, child: Text(s.title)),
                      )
                      .toList(),
                  onChanged: (val) => setState(() => selectedSeasonId = val),
                  decoration: const InputDecoration(
                    labelText: 'Season (optional)',
                  ),
                ),
              ],
              const VerticalGap.small(),
              const InfoHeader(
                text: 'Check In*',
                dialogContent:
                    'Check In is used to confirm attendance of players. '
                    'No check-in checks everyone in when they register. '
                    'Player check-in lets players check themselves in 15 minutes '
                    'before the start. Admin check-in means an admin must check in '
                    'every player before they can start. Auto check-in works like '
                    'player check-in, but a player within 100 m of the venue is '
                    'checked in automatically while the app is open. Auto needs a '
                    'venue picked on the map.',
              ),
              const VerticalGap.tiny(),
              Material(
                color: context.appColors.surface,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                  side: BorderSide(
                    color: context.appColors.textMuted,
                    width: 0.5,
                  ),
                ),
                clipBehavior: Clip.antiAlias,
                child: CheckInModePicker(
                  value: checkInMode,
                  venueHasCoordinates:
                      !isOnline && _locationData?.hasCoordinates == true,
                  onChanged: (mode) => setState(() => checkInMode = mode),
                ),
              ),
              const VerticalGap.small(),
              const InfoHeader(
                text: 'Divisions (optional)',
                dialogContent: 'Enable and create divisions. Singles: players pick a division while registering. Doubles: set team divisions in the team name menu or Teams setup.',
              ),
              const VerticalGap.tiny(),
              _buildDivisionsEditor(),
              const VerticalGap.small(),
              // Groups (Flex, and Classic outside Cornhole)
              Consumer<LeagueEventProvider>(
                builder: (context, ep, _) {
                  final bool isFlexEvent = ep.eventType == EventType.flex;
                  final bool isClassicWithGroups =
                      ep.eventType == EventType.classic &&
                      ep.eventFormat != EventFormat.cornhole;
                  if (!isFlexEvent && !isClassicWithGroups) {
                    return const SizedBox.shrink();
                  }
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      InfoHeader(
                        text: 'Groups',
                        dialogContent: isFlexEvent
                            ? 'Enable groups and set optional min/max group size for this event.'
                            : 'With groups on, you set up groups before each '
                                  'round and players score their whole group.'
                                  '\n\nWith groups off, every player scores '
                                  'their own card, like a Flex event without '
                                  'groups.',
                      ),
                      const VerticalGap.tiny(),
                      Material(
                        color: context.appColors.surface,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                          side: BorderSide(
                            color: context.appColors.textMuted,
                            width: 0.5,
                          ),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: SwitchListTile.adaptive(
                          activeTrackColor: context.appColors.secondary,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 14,
                          ),
                          value: allowsGrouping,
                          onChanged: (v) => setState(() => allowsGrouping = v),
                          title: AppText.body(
                            allowsGrouping ? 'Groups on' : 'Groups off',
                          ),
                        ),
                      ),
                      if (isFlexEvent) ...[
                        const VerticalGap.small(),
                        Row(
                          children: [
                            Expanded(
                              child: TextFormField(
                                enabled: allowsGrouping,
                                controller: minGroupSizeController,
                                decoration: const InputDecoration(
                                  labelText: 'Min group size',
                                ),
                                keyboardType: TextInputType.number,
                                textInputAction: TextInputAction.done,
                                onFieldSubmitted: (_) =>
                                    FocusScope.of(context).unfocus(),
                                onEditingComplete: () =>
                                    FocusScope.of(context).unfocus(),
                                validator: (value) {
                                  if (!allowsGrouping) {
                                    return null;
                                  }
                                  if (value == null || value.isEmpty) {
                                    return null; // optional
                                  }
                                  final n = int.tryParse(value);
                                  if (n == null || n <= 0) {
                                    return 'Enter a positive number';
                                  }
                                  final mx = int.tryParse(
                                    maxGroupSizeController.text,
                                  );
                                  if (mx != null && n > mx) {
                                    return 'Min cannot exceed Max';
                                  }
                                  return null;
                                },
                              ),
                            ),
                            const HorizontalGap.medium(),
                            Expanded(
                              child: TextFormField(
                                enabled: allowsGrouping,
                                controller: maxGroupSizeController,
                                decoration: const InputDecoration(
                                  labelText: 'Max group size',
                                ),
                                keyboardType: TextInputType.number,
                                textInputAction: TextInputAction.done,
                                onFieldSubmitted: (_) =>
                                    FocusScope.of(context).unfocus(),
                                onEditingComplete: () =>
                                    FocusScope.of(context).unfocus(),
                                validator: (value) {
                                  if (!allowsGrouping) {
                                    return null;
                                  }
                                  if (value == null || value.isEmpty) {
                                    return null; // optional
                                  }
                                  final n = int.tryParse(value);
                                  if (n == null || n <= 0) {
                                    return 'Enter a positive number';
                                  }
                                  final mn = int.tryParse(
                                    minGroupSizeController.text,
                                  );
                                  if (mn != null && n < mn) {
                                    return 'Max cannot be less than Min';
                                  }
                                  return null;
                                },
                              ),
                            ),
                          ],
                        ),
                      ],
                      const VerticalGap.small(),
                    ],
                  );
                },
              ),
              _buildFormatAndTypeSection(value),
              // StormPutt: 18 or 36 putts, until the event starts
              if (value.eventFormat == EventFormat.stormputt) ...[
                const InfoHeader(
                  text: 'Starting putts (round 1)',
                  dialogContent:
                      'The putts round 1 starts with: 18 or 36. A new round starts with the putts of the round before it.\n'
                      'Change a round on its page in TD Tools, until it has scores.',
                ),
                const VerticalGap.tiny(),
                Builder(
                  builder: (context) {
                    final bool enabled = !value.startingFormatLocked;

                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        DropdownButtonFormField<int>(
                          initialValue: (_stormPuttPutts == 18) ? 18 : 36,
                          items: const [
                            DropdownMenuItem(
                              value: 18,
                              child: Text('18 putts'),
                            ),
                            DropdownMenuItem(
                              value: 36,
                              child: Text('36 putts'),
                            ),
                          ],
                          onChanged: enabled
                              ? (val) {
                                  if (val == null) return;
                                  setState(
                                    () =>
                                        _stormPuttPutts = (val == 18) ? 18 : 36,
                                  );
                                }
                              : null,
                          decoration: const InputDecoration(
                            hintText: 'Select total putts',
                          ),
                        ),
                        if (!enabled) ...[
                          const VerticalGap.tiny(),
                          AppText.bodySmall(
                            'The event has started. Change the putts on each '
                            'round\'s page in TD Tools.',
                          ),
                        ],
                        const VerticalGap.small(),
                      ],
                    );
                  },
                ),
              ],
              // Stations editor (structure locks after any scores)
              if (value.eventFormat == EventFormat.stations) ...[
                const InfoHeader(
                  text: 'Starting format (round 1)',
                  dialogContent:
                      'The stations round 1 starts with. A new round starts with the format of the round before it.\n'
                      'Change the format of a round on its page in TD Tools, until it has scores.',
                ),
                const VerticalGap.tiny(),
                if (value.formatConfigForRound(0) case final FormatConfig cfg)
                  TdSetupSummary(
                    items: [
                      TdSetupItem(
                        icon: Icons.flag_outlined,
                        summary: TdSetupItem.formatSummary(cfg),
                        issue: null,
                        fixLabel: 'Edit',
                        editLabel: value.startingFormatLocked ? 'View' : 'Edit',
                        onOpen: () => value.startingFormatLocked
                            ? viewRoundFormat(context, value, 0)
                            : _editStartingFormat(context, value),
                      ),
                    ],
                  ),
                const VerticalGap.tiny(),
                AppText.bodySmall(
                  value.startingFormatLocked
                      ? 'The event has started. Change the format on each '
                            'round\'s page in TD Tools.'
                      : 'Later rounds can be changed on their own page in '
                            'TD Tools.',
                  color: context.appColors.textMuted,
                ),
                const VerticalGap.small(),
              ],
              // A standalone event has no league leaderboard to be counted in.
              if (!Provider.of<ActiveLeagueProvider>(
                context,
                listen: false,
              ).isStandaloneSingleEventContext) ...[
                const InfoHeader(
                  text: 'Count in Overall',
                  dialogContent:
                      'When enabled, this event\'s points count on the Overall '
                      'league leaderboard as well as on its own format\'s. '
                      'When disabled, they count only when the leaderboard is '
                      'filtered to this event\'s own format.',
                ),
                const VerticalGap.tiny(),
                // A Material rather than a decorated Container: the switch
                // tile paints its ink on the nearest Material ancestor, so a
                // coloured box in between would hide it.
                Material(
                  color: context.appColors.surface,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                    side: BorderSide(
                      color: context.appColors.textMuted,
                      width: 0.5,
                    ),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: SwitchListTile.adaptive(
                    activeTrackColor: context.appColors.secondary,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 14),
                    value: countsInAllFormats,
                    onChanged: (enabled) {
                      setState(() {
                        countsInAllFormats = enabled;
                      });
                    },
                    title: AppText.body(
                      countsInAllFormats
                          ? 'Counts in Overall'
                          : 'This format only',
                    ),
                  ),
                ),
                const VerticalGap.small(),
              ],
              const InfoHeader(
                text: 'Putting rating',
                dialogContent: 'When enabled, finishing the event updates the rating of every player who played.',
              ),
              const VerticalGap.tiny(),
              // A Material rather than a decorated Container: the switch
              // tile paints its ink on the nearest Material ancestor, so a
              // coloured box in between would hide it.
              Material(
                color: context.appColors.surface,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                  side: BorderSide(
                    color: context.appColors.textMuted,
                    width: 0.5,
                  ),
                ),
                clipBehavior: Clip.antiAlias,
                child: SwitchListTile.adaptive(
                  activeTrackColor: context.appColors.secondary,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 14),
                  // A doubles result is a team's, so it never moves a player
                  // rating.
                  value: ratingEnabled && !value.isDoubles,
                  onChanged: value.isDoubles
                      ? null
                      : (enabled) {
                          setState(() {
                            ratingEnabled = enabled;
                          });
                        },
                  title: AppText.body(
                    value.isDoubles
                        ? 'Putting rating DISABLED (doubles)'
                        : (ratingEnabled
                              ? 'Putting rating ENABLED'
                              : 'Putting rating DISABLED'),
                  ),
                ),
              ),
              const VerticalGap.small(),
              if (value.eventFormat == EventFormat.cornhole) ...[
                const InfoHeader(
                  text: 'Points to win',
                  dialogContent:
                      'Set the target score to win a match. Default is 11.',
                ),
                const VerticalGap.tiny(),
                TextFormField(
                  controller: pointsToWinController,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  decoration: const InputDecoration(labelText: 'Points to win'),
                  validator: (value) {
                    final String raw = value?.trim() ?? '';
                    if (raw.isEmpty) return 'Enter points to win';
                    final int? parsed = int.tryParse(raw);
                    if (parsed == null) return 'Enter a whole number';
                    if (parsed < 1) return 'Minimum is 1';
                    if (parsed > 50) return 'Maximum is 50';
                    return null;
                  },
                  onChanged: (_) {
                    if (maxSetsEnabled) setState(() {});
                  },
                ),
                const VerticalGap.small(),
                const InfoHeader(
                  text: 'Baskets (optional)',
                  dialogContent:
                      'How many baskets you play on. With 4 baskets, matches '
                      '1-4 start at once and the rest wait for a free basket. '
                      'Leave empty to start every match at once.',
                ),
                const VerticalGap.tiny(),
                TextFormField(
                  controller: basketsController,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  decoration: const InputDecoration(
                    labelText: 'Number of baskets',
                  ),
                  validator: validateBaskets,
                ),
                const VerticalGap.small(),
                const InfoHeader(
                  text: 'Maximum sets (optional)',
                  dialogContent: 'Limit how many sets are normally played. If tied at the limit, play continues until there is a winner.',
                ),
                const VerticalGap.tiny(),
                // A Material rather than a decorated Container: the switch
                // tile paints its ink on the nearest Material ancestor, so a
                // coloured box in between would hide it.
                Material(
                  color: context.appColors.surface,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                    side: BorderSide(
                      color: context.appColors.textMuted,
                      width: 0.5,
                    ),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: SwitchListTile.adaptive(
                    activeTrackColor: context.appColors.secondary,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 14),
                    value: maxSetsEnabled,
                    onChanged: (value) {
                      setState(() {
                        maxSetsEnabled = value;
                      });
                    },
                    title: AppText.body(
                      maxSetsEnabled ? 'Max sets ENABLED' : 'Max sets DISABLED',
                    ),
                  ),
                ),
                if (maxSetsEnabled) ...[
                  const VerticalGap.tiny(),
                  TextFormField(
                    controller: maxSetsController,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    decoration: InputDecoration(
                      labelText: 'Maximum sets',
                      helperText:
                          'Minimum: ${_minAllowedSetsForPointsToWin()} (based on points to win)',
                    ),
                    validator: (value) {
                      if (!maxSetsEnabled) return null;
                      final String raw = value?.trim() ?? '';
                      if (raw.isEmpty) return 'Enter maximum sets';
                      final int? parsed = int.tryParse(raw);
                      if (parsed == null) return 'Enter a whole number';
                      if (parsed < _minAllowedSetsForPointsToWin()) {
                        return 'Minimum is ${_minAllowedSetsForPointsToWin()}';
                      }
                      return null;
                    },
                  ),
                ],
                const VerticalGap.small(),
                const InfoHeader(
                  text: 'Win by 2',
                  dialogContent: 'Require a 2 point difference to win a match.',
                ),
                const VerticalGap.tiny(),
                Material(
                  color: context.appColors.surface,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                    side: BorderSide(
                      color: context.appColors.textMuted,
                      width: 0.5,
                    ),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: CheckboxListTile.adaptive(
                    contentPadding: const EdgeInsets.symmetric(horizontal: 14),
                    value: winByTwo,
                    onChanged: (value) {
                      setState(() {
                        winByTwo = value!;
                      });
                    },
                    title: AppText.body(
                      winByTwo ? 'Win by 2 REQUIRED' : 'Win by 2 NOT REQUIRED',
                    ),
                  ),
                ),
                const VerticalGap.small(),
                // A bracket match has to send someone through.
                if (value.eventType != EventType.bracket) ...[
                  const InfoHeader(
                    text: 'Draws',
                    dialogContent:
                        'A match ends as a draw when both sides are level at '
                        'the points to win. A win gives 2 points, a draw 1.',
                  ),
                  const VerticalGap.tiny(),
                  Material(
                    color: context.appColors.surface,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                      side: BorderSide(
                        color: context.appColors.textMuted,
                        width: 0.5,
                      ),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: SwitchListTile.adaptive(
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 14,
                      ),
                      value: allowDraws,
                      onChanged: (value) {
                        setState(() {
                          allowDraws = value;
                        });
                      },
                      title: AppText.body('Allow draws'),
                      subtitle: AppText.label(
                        allowDraws
                            ? 'Win 2 points, draw 1, loss 0'
                            : 'Every match plays on until there is a winner',
                      ),
                    ),
                  ),
                  const VerticalGap.small(),
                ],
              ],
              if (value.eventFormat == EventFormat.cornhole) ...[
                const InfoHeader(
                  text: 'Starting distance (round 1)',
                  dialogContent:
                      'The distance round 1 starts with. A new round starts with the distance of the round before it.\n'
                      'Change a round on its page in TD Tools, until it has scores.',
                ),
                const VerticalGap.tiny(),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: List.generate(
                    _dst.length,
                    (index) => InkWell(
                      onTap: _distanceLocked(value)
                          ? null
                          : () => setState(() => _localDstIndex = index),
                      child: Chip(
                        backgroundColor: _localDstIndex == index
                            ? context.appColors.successMutedStrong
                            : context.appColors.textPrimary.withValues(
                                alpha: 0.1,
                              ),
                        label: Text(_dst[index]),
                        labelStyle: _localDstIndex == index
                            ? context.appText.bodySmall.copyWith(
                                fontWeight: FontWeight.bold,
                              )
                            : context.appText.bodySmall,
                      ),
                    ),
                  ),
                ),
                if (_distanceLocked(value)) ...[
                  const VerticalGap.tiny(),
                  AppText.bodySmall(
                    'The event has started. Change the distance on each '
                    'round\'s page in TD Tools.',
                  ),
                ],
                const VerticalGap.small(),
              ],
              const InfoHeader(
                text: 'Max Players (optional)',
                dialogContent: 'Maximum number of players in the event. Leave empty if there should be no limit.',
              ),
              const VerticalGap.tiny(),
              TextFormField(
                controller: limitController,
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return null; // Allow empty input for 'no limit'
                  }
                  final number = int.tryParse(value);
                  if (number == null) {
                    return 'Please enter a valid number';
                  }
                  if (number <= 0) {
                    return 'Please enter a number higher than 0';
                  }
                  return null;
                },
                keyboardType: TextInputType.number,
                textInputAction: TextInputAction.done,
                onFieldSubmitted: (_) => FocusScope.of(context).unfocus(),
                onEditingComplete: () => FocusScope.of(context).unfocus(),
              ),
              const VerticalGap.small(),
              const InfoHeader(
                text: 'Description (optional)',
                dialogContent: 'The description of the event.',
              ),
              const VerticalGap.tiny(),
              TextFormField(
                enableSuggestions: false,
                maxLength: 150,
                maxLines: 3,
                minLines: 3,
                controller: descriptionController,
                keyboardType: TextInputType.text,
              ),
              // PIN settings - standalone single events only
              if (Provider.of<ActiveLeagueProvider>(
                context,
                listen: false,
              ).isStandaloneSingleEventContext) ...[
                const VerticalGap.small(),
                const InfoHeader(
                  text: 'Require PIN',
                  dialogContent: 'If enabled, players must enter a 4-digit code to register for this event.',
                ),
                const VerticalGap.tiny(),
                Material(
                  color: context.appColors.surface,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                    side: BorderSide(
                      color: context.appColors.textMuted,
                      width: 0.5,
                    ),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: CheckboxListTile.adaptive(
                    contentPadding: const EdgeInsets.symmetric(horizontal: 14),
                    title: AppText.body(
                      _standaloneUsePin ? 'PIN: ON' : 'PIN: OFF',
                    ),
                    value: _standaloneUsePin,
                    onChanged: (val) => setState(() {
                      _standaloneUsePin = val ?? false;
                      _standalonePinError = '';
                    }),
                  ),
                ),
                if (_standaloneUsePin) ...[
                  const VerticalGap.tiny(),
                  TextFormField(
                    controller: _standalonePinController,
                    keyboardType: TextInputType.number,
                    maxLength: 4,
                    decoration: const InputDecoration(
                      labelText: 'PIN (4 digits)',
                    ),
                    onChanged: (_) => setState(() => _standalonePinError = ''),
                  ),
                  if (_standalonePinError.isNotEmpty)
                    AppText.bodySmall(
                      _standalonePinError,
                      color: context.appColors.error,
                    ),
                ],
                const VerticalGap.medium(),
                const Divider(),
                const VerticalGap.small(),
                const InfoHeader(
                  text: 'Event Admins',
                  dialogContent: 'Admins have access to TD Tools for this event. Changes are saved immediately.',
                ),
                const VerticalGap.tiny(),
                Consumer<ActiveLeagueProvider>(
                  builder: (ctx, leagueProv, _) {
                    final List<dynamic> admins =
                        leagueProv.activeLeague?.admins ?? [];
                    return EditLeagueAdmins(admins: admins);
                  },
                ),
                const VerticalGap.small(),
              ],
            ],
          );
        },
      ),
    );
  }
}

class _UpperCaseTextFormatter extends TextInputFormatter {
  const _UpperCaseTextFormatter();

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    return newValue.copyWith(
      text: newValue.text.toUpperCase(),
      selection: newValue.selection,
      composing: TextRange.empty,
    );
  }
}
