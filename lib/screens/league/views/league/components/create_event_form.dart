import 'package:dgputt/services/league/season_service.dart';

import 'dart:io';

import 'package:dgputt/components/check_in_mode_picker.dart';
import 'package:dgputt/components/error_snackbar.dart';
import 'package:dgputt/components/loading_dialog.dart';
import 'package:dgputt/components/location_picker_field.dart';
import 'package:dgputt/components/success_snackbar.dart';
import 'package:dgputt/design_system/app_button.dart';
import 'package:dgputt/models/check_in_mode.dart';
import 'package:dgputt/models/event_location.dart';
import 'package:dgputt/models/league_models.dart';
import 'package:dgputt/models/league_event_enums.dart';
import 'package:dgputt/providers/league/active_league/active_league_provider.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:dgputt/providers/setting_provider.dart';
import 'package:material_ui/material_ui.dart';
import 'package:dgputt/components/flex_end_date_field.dart';
import 'package:dgputt/utils/flex_window_format.dart';
import 'package:flutter/services.dart';
import 'package:dgputt/utils/baskets_validator.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:dgputt/models/format_config.dart';
import 'package:dgputt/services/compete/single_event_service.dart';
import 'package:dgputt/services/league/event_summary_mirror.dart';
import 'package:dgputt/services/league/league_next_event_service.dart';
import 'package:dgputt/services/league/stations/format_config_service.dart';
import 'package:dgputt/screens/league/views/event/components/stations_format_manager.dart';
import 'package:dgputt/screens/league/views/event/components/stations_sheets.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/horizontal_gap.dart';
import 'package:dgputt/services/league/event_pin_service.dart';

class CreateEventForm extends StatefulWidget {
  final bool standaloneMode;

  const CreateEventForm({super.key, this.standaloneMode = false});

  @override
  State<CreateEventForm> createState() => _CreateEventFormState();
}

class _CreateEventFormState extends State<CreateEventForm> {
  int currentStep = 0;
  double containerHeight = 100;
  CheckInMode checkInMode = CheckInMode.none;
  bool created = false;
  bool gotItClicked = false;

  EventFormat _eventFormat = EventFormat.stormputt;
  EventType _eventType = EventType.classic;
  PlayerMode _playerMode = PlayerMode.singles;
  DoublesPairingMode _doublesPairingMode = DoublesPairingMode.random;

  // --- StormPutt (18/36) ---
  int _stormPuttPutts = 36; // Only 18 or 36

  List<String> dst = [];
  int chosenDstIndex = 99;
  // Rating is what a competitive event is for, so it is on unless the
  // organiser turns it off. Applies to league events and standalone single
  // events alike, since both are created through this form.
  bool _ratingEnabled = true;

  /// Whether a match may end level. Cornhole only, never in a bracket.
  bool _allowDraws = false;

  bool get _canAllowDraws =>
      _eventFormat == EventFormat.cornhole && _eventType != EventType.bracket;

  /// Classic only: whether the TD draws groups each round. Off works like a
  /// Flex event without groups: every player scores their own card.
  bool _useGroups = true;

  bool get _canChooseGroups =>
      _eventType == EventType.classic && _eventFormat != EventFormat.cornhole;
  bool _countsInAllFormats = true;

  DateTime selectedDate = DateTime(1989, 01, 18, 18, 00);
  DateTime initialDate = DateTime.now();

  /// Flex only: when the event stops taking new rounds. Null for no end.
  DateTime? _flexEndDate;

  /// Whether the TD has set or cleared the end themselves. Until then it
  /// follows the start, keeping the default window length.
  bool _flexEndTouched = false;

  /// How long the previous Flex event ran, used as this one's default window.
  Duration? _previousFlexLength;

  TextEditingController descriptionController = TextEditingController();
  TextEditingController locationController = TextEditingController();
  TextEditingController eventTitleController = TextEditingController();
  TextEditingController limitController = TextEditingController();
  final TextEditingController _basketsController = TextEditingController();
  TextEditingController divisionController = TextEditingController();

  String dateError = '';
  String locationError = '';
  String titleError = '';
  String dstError = '';
  String divisionsError = '';
  bool divisionsEnabled = false;
  List<String> divisions = <String>[];

  // PIN settings (standalone mode only)
  bool _standaloneUsePin = false;
  final TextEditingController _standalonePinController =
      TextEditingController();
  String _standalonePinError = '';

  late ActiveLeagueProvider activeLeagueProvider;
  String? _selectedSeasonId;
  List<LeagueSeason> _availableSeasons = const <LeagueSeason>[];
  bool _seasonsEnabledForLeague = false;

  bool isOnline = false; // Flex-only toggle, sets location to "Online"

  /// Structured location data (lat/lng) from LocationPickerField.
  EventLocation? _locationData;

  LeagueEvent? _previousEvent; // cached previous event for presets

  bool get isFlexEvent => _eventType == EventType.flex;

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

  // --- Stations (templates & editor) ---
  final FormatConfigService _formatCfgService = FormatConfigService();
  final SingleEventService _singleEventService = SingleEventService();
  final LeagueNextEventService _leagueNextEventService =
      LeagueNextEventService();
  List<FormatTemplate> _templates = <FormatTemplate>[];
  String?
  _selectedTemplateId; // null == custom/last-event selection (no template id)
  String? _stationsDropdownValue;
  String? _stationsFormatError;
  FormatConfig? _stationsConfig; // what will be saved on create
  bool _hasPrevStationsCfg = false;
  FormatConfig? _prevStationsCfg;
  List<String> _stationTags = const <String>[];

  Future<StationsTemplateListResult> _saveTemplateFromManager(
    FormatConfig cfg, {
    String? existingTemplateId,
  }) async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) {
      showErrorSnackbar('Missing user', 'Sign in to save templates.', context);
      return StationsTemplateListResult(
        templates: _templates,
        selectedTemplateId: _selectedTemplateId,
      );
    }

    final String rawName = cfg.name.trim();
    final String name = rawName.isEmpty ? 'Stations' : rawName;
    try {
      final String savedId = await _formatCfgService.saveUserTemplate(
        uid: uid,
        templateId: existingTemplateId,
        name: name,
        config: cfg,
      );
      final updated = await _formatCfgService.loadAllVisibleTemplates(uid);
      if (mounted) {
        setState(() => _templates = updated);
        showSuccessSnackbar('Saved', '"$name" template saved.', context);
      }
      return StationsTemplateListResult(
        templates: updated,
        selectedTemplateId: savedId,
      );
    } on StateError catch (err) {
      if (mounted) {
        showErrorSnackbar('Unable to save template', err.message, context);
      }
    } catch (_) {
      if (mounted) {
        showErrorSnackbar(
          'Unable to save template',
          'Please try again.',
          context,
        );
      }
    }

    return StationsTemplateListResult(
      templates: _templates,
      selectedTemplateId: _selectedTemplateId,
    );
  }

  Future<StationsTemplateListResult> _deleteTemplateFromManager(
    String templateId,
  ) async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) {
      showErrorSnackbar(
        'Missing user',
        'Sign in to delete templates.',
        context,
      );
      return StationsTemplateListResult(
        templates: _templates,
        selectedTemplateId: _selectedTemplateId,
      );
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete template?'),
        content: const Text(
          'This will permanently remove the selected template.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed != true) {
      return StationsTemplateListResult(
        templates: _templates,
        selectedTemplateId: _selectedTemplateId,
      );
    }

    try {
      await _formatCfgService.deleteUserTemplate(
        uid: uid,
        templateId: templateId,
      );
      final updated = await _formatCfgService.loadAllVisibleTemplates(uid);
      if (mounted) {
        setState(() => _templates = updated);
        showSuccessSnackbar('Deleted', 'Template removed.', context);
      }
      final String? fallbackId = updated.isNotEmpty ? updated.first.id : null;
      return StationsTemplateListResult(
        templates: updated,
        selectedTemplateId: fallbackId,
      );
    } catch (_) {
      if (mounted) {
        showErrorSnackbar(
          'Unable to delete template',
          'Please try again.',
          context,
        );
      }
      return StationsTemplateListResult(
        templates: _templates,
        selectedTemplateId: _selectedTemplateId,
      );
    }
  }

  @override
  void initState() {
    super.initState();
    activeLeagueProvider = Provider.of<ActiveLeagueProvider>(
      context,
      listen: false,
    );
    final events = activeLeagueProvider.eventSummaries;
    if (widget.standaloneMode) {
      _eventFormat = EventFormat.stormputt;
      _eventType = EventType.classic;
      _playerMode = PlayerMode.singles;
      _doublesPairingMode = DoublesPairingMode.manual;
      divisions = <String>[];
      _seasonsEnabledForLeague = false;
      _availableSeasons = const <LeagueSeason>[];
      _selectedSeasonId = null;
    } else {
      _eventFormat =
          activeLeagueProvider.activeLeague?.format ??
          ((events != null && events.isNotEmpty)
              ? events.first.format
              : null) ??
          EventFormat.stormputt;
      _eventType =
          activeLeagueProvider.activeLeague?.competitionType ??
          ((events != null && events.isNotEmpty)
              ? events.first.eventType
              : null) ??
          EventType.classic;
      _playerMode = (events != null && events.isNotEmpty)
          ? (events.first.playerMode)
          : PlayerMode.singles;
      _doublesPairingMode = (events != null && events.isNotEmpty)
          ? (events.first.doublesPairingMode)
          : DoublesPairingMode.manual;
      // The pairing comes from an existing event but the format and type come
      // from the league, so the two can disagree: a league that is not
      // cornhole, holding an event that was paired by floating teams, would
      // open this form on a value the dropdown has no item for.
      _normalizeDoublesPairingMode();
      divisions = _normalizeDivisionsList(
        activeLeagueProvider.activeLeague?.divisions ?? const <String>[],
      );
      _seasonsEnabledForLeague =
          activeLeagueProvider.activeLeague?.seasonsEnabled ?? false;
      _availableSeasons = SeasonService.distinctById(
        activeLeagueProvider.activeLeague?.seasons ?? const <LeagueSeason>[],
      );
      _selectedSeasonId =
          SeasonService.selectableId(
            activeLeagueProvider.activeLeague?.activeSeasonId,
            _availableSeasons,
          ) ??
          (_availableSeasons.isNotEmpty ? _availableSeasons.first.id : null);
    }
    if (isFlexEvent) {
      checkInMode = CheckInMode.none;
    }
    _loadGotItPreference();
    _fetchAndApplyPreviousEventPresets();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_eventFormat == EventFormat.stations) {
        _loadStationsTemplates();
        _loadStationsTags();
      }
    });
  }

  @override
  void dispose() {
    _standalonePinController.dispose();
    _basketsController.dispose();
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    SettingsProvider settings = Provider.of<SettingsProvider>(
      context,
      listen: false,
    );
    dst = settings.dst;
    super.didChangeDependencies();
  }

  void chooseDst(int index) {
    setState(() {
      chosenDstIndex = index;
    });
  }

  bool get _isDoublesEvent => _playerMode == PlayerMode.doubles;

  /// Floating teams redraw every round, which only Classic Cornhole does.
  bool get _floatingTeamsAvailable =>
      floatingTeamsAllowed(format: _eventFormat, type: _eventType);

  /// Drops a float selection that the current type, format or player mode no
  /// longer allows. Call inside the setState that changed one of them.
  void _normalizeDoublesPairingMode() {
    if (_playerMode != PlayerMode.doubles) {
      _doublesPairingMode = DoublesPairingMode.manual;
      return;
    }
    if (_doublesPairingMode == DoublesPairingMode.float &&
        !_floatingTeamsAvailable) {
      _doublesPairingMode = DoublesPairingMode.manual;
    }
  }

  void _updateEventType(EventType value) {
    if (value == EventType.flex && _eventFormat == EventFormat.cornhole) {
      showErrorSnackbar(
        'Not allowed',
        'Cornhole cannot be combined with Flex. Choose Classic or switch format.',
        context,
      );
      return;
    }
    setState(() {
      _eventType = value;
      if (isFlexEvent) {
        checkInMode = CheckInMode.none;
      }
      _syncDefaultFlexEnd();
      _normalizeDoublesPairingMode();
    });
  }

  /// Keeps an untouched Flex end one window length after the start. Call
  /// inside the setState that changed the start or the type.
  void _syncDefaultFlexEnd() {
    if (!isFlexEvent || _flexEndTouched) return;
    if (selectedDate == DateTime(1989, 01, 18, 18, 00)) return;
    _flexEndDate = selectedDate.add(
      _previousFlexLength ?? FlexEndDateField.defaultLength,
    );
  }

  void _updateEventFormat(EventFormat value) {
    if (value == EventFormat.cornhole && _eventType == EventType.flex) {
      showErrorSnackbar(
        'Not allowed',
        'Cornhole cannot be used for Flex events. Pick Classic or another format.',
        context,
      );
      return;
    }
    if (!mounted) return;
    setState(() {
      _eventFormat = value;
      if (_eventFormat == EventFormat.stormputt &&
          _stormPuttPutts != 18 &&
          _stormPuttPutts != 36) {
        _stormPuttPutts = 36;
      }
      if (_eventFormat != EventFormat.stations) {
        _stationsDropdownValue = null;
        _stationsConfig = null;
      }
      if (_eventFormat != EventFormat.cornhole) {
        chosenDstIndex = 99;
      }
      _normalizeDoublesPairingMode();
      final int maxStep =
          (_eventFormat == EventFormat.stations ||
              _eventFormat == EventFormat.cornhole)
          ? 6
          : 5;
      if (currentStep > maxStep) {
        currentStep = maxStep;
      }
    });
    if (value == EventFormat.stations) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _loadStationsTemplates();
        _loadStationsTags();
      });
    }
  }

  int get _whereStepIndex => 3;

  int get _formatSpecificStepIndex =>
      (_eventFormat == EventFormat.stations ||
          _eventFormat == EventFormat.cornhole)
      ? 4
      : -1;

  String _suggestNextTitle(String prev) {
    final String trimmedRight = prev.trimRight();
    int end = trimmedRight.length - 1;
    while (end >= 0) {
      final int code = trimmedRight.codeUnitAt(end);
      if (code < 48 || code > 57) break;
      end--;
    }
    final bool hasTrailingDigits = end < trimmedRight.length - 1;
    if (!hasTrailingDigits) {
      return '$trimmedRight 2'; // no trailing number -> add " 2"
    }
    final String base = trimmedRight.substring(0, end + 1);
    final String numStr = trimmedRight.substring(end + 1);
    final int next = (int.tryParse(numStr) ?? 0) + 1;
    return '$base$next';
  }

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

  Future<void> _fetchAndApplyPreviousEventPresets() async {
    try {
      final String? leagueId = activeLeagueProvider.activeLeague?.id;
      if (!widget.standaloneMode && (leagueId == null || leagueId.isEmpty)) {
        if (!mounted) return;
        showErrorSnackbar(
          'Missing league',
          'No active league is available. Please select a league and try again.',
          context,
        );
        return;
      }

      final DatabaseReference eventsRef = widget.standaloneMode
          ? FirebaseDatabase.instance.ref().child('_single_events')
          : FirebaseDatabase.instance
                .ref()
                .child('_leagues')
                .child(leagueId!)
                .child('events');
      final DataSnapshot snap = await eventsRef.get();
      if (!snap.exists || snap.value is! Map) return;
      final Map<String, dynamic> map = Map<String, dynamic>.from(
        snap.value as Map,
      );

      // Find the most recent event by ISO `date` field.
      // In standalone mode, only consider events created by the current user.
      final String? currentUid = widget.standaloneMode
          ? FirebaseAuth.instance.currentUser?.uid
          : null;
      DateTime? latestDate;
      Map<String, dynamic>? latest;
      map.forEach((key, value) {
        if (value is! Map || value['date'] is! String) return;
        if (currentUid != null && value['createdBy'] != currentUid) return;
        final dt = DateTime.tryParse(value['date'] as String);
        if (dt != null && (latestDate == null || dt.isAfter(latestDate!))) {
          latestDate = dt;
          latest = value.cast<String, dynamic>();
        }
      });
      if (latest == null) {
        // No previous events: suggest "<League Name> #1" if title is empty
        final leagueName = widget.standaloneMode
            ? 'Single Event'
            : activeLeagueProvider.activeLeague?.title?.trim();
        if (mounted && (eventTitleController.text.isEmpty)) {
          setState(() {
            eventTitleController.text =
                (leagueName != null && leagueName.isNotEmpty)
                ? '$leagueName #1'
                : 'League #1';
            if (_eventFormat == EventFormat.stormputt) {
              _stormPuttPutts = 36;
            }
          });
        }
        return;
      }
      // Cache previous event
      _previousEvent = LeagueEvent.fromJson(latest!);
      final DateTime? prevStart = latestDate;
      final DateTime? prevEnd = _previousEvent?.endDateTime;
      if (prevStart != null && prevEnd != null && prevEnd.isAfter(prevStart)) {
        _previousFlexLength = prevEnd.difference(prevStart.toLocal());
      }
      final EventFormat prevFormat = _previousEvent?.format ?? _eventFormat;
      final EventType prevType = _previousEvent?.eventType ?? _eventType;
      final PlayerMode prevPlayerMode =
          _previousEvent?.playerMode ?? _playerMode;
      final DoublesPairingMode prevDoublesPairingMode =
          _previousEvent?.doublesPairingMode ?? _doublesPairingMode;

      // If previous event used Stations, keep its config as default
      if (prevFormat == EventFormat.stations &&
          _previousEvent?.formatConfig != null) {
        void applyPrevStationsDefaults() {
          _hasPrevStationsCfg = true;
          _prevStationsCfg = _previousEvent!.formatConfig;
          _stationsConfig ??= _prevStationsCfg; // set as initial if not set
          _stationsDropdownValue ??= kStationsTemplateLastEventKey;
        }

        if (mounted) {
          setState(applyPrevStationsDefaults);
        } else {
          applyPrevStationsDefaults();
        }
      }

      // Compute StormPutt default (18/36) from previous event or fallback to 36
      if (prevFormat == EventFormat.stormputt) {
        final int prevPutts =
            _previousEvent?.stormPuttPutts ??
            _previousEvent?.totalPuttsRequired ??
            36;
        _stormPuttPutts = (prevPutts == 18) ? 18 : 36;
      }
      final bool prevDivisionsEnabled =
          (_previousEvent?.divisionsEnabled ?? false);
      final List<String> leagueDivisions = _normalizeDivisionsList(
        widget.standaloneMode
            ? const <String>[]
            : activeLeagueProvider.activeLeague?.divisions ?? const <String>[],
      );

      // Apply presets if fields are empty or default
      setState(() {
        _eventFormat = prevFormat;
        _eventType = prevType;
        _playerMode = prevPlayerMode;
        _doublesPairingMode = prevDoublesPairingMode;
        // The previous event can carry a float pairing that this one's format
        // or type does not offer, and the dropdown asserts on a value with no
        // matching item. Normalising here rather than leaving it to the next
        // edit, because nothing else runs between this and the first build.
        _normalizeDoublesPairingMode();
        // Check-in follows the previous event. No check-in is only the default
        // for a first event, which has nothing to follow.
        checkInMode = _previousEvent!.resolvedCheckInMode;
        if (isFlexEvent) {
          checkInMode = CheckInMode.none;
        }
        // Date: exactly 1 week later
        if (selectedDate == DateTime(1989, 01, 18, 18, 00) &&
            latestDate != null) {
          selectedDate = latestDate!.add(const Duration(days: 7));
        }
        _syncDefaultFlexEnd();
        // Title: increment trailing number if present
        final prevTitle = (latest!['title'] as String?)?.trim();
        if ((eventTitleController.text.isEmpty) &&
            prevTitle != null &&
            prevTitle.isNotEmpty) {
          eventTitleController.text = _suggestNextTitle(prevTitle);
        }
        final bool hasCurrentLocationSelection =
            locationController.text.trim().isNotEmpty || _locationData != null;
        final String prevLoc = (_previousEvent?.location ?? '').trim();
        final EventLocation? prevLocationData = _previousEvent?.locationData;
        if (!hasCurrentLocationSelection) {
          if (prevLoc.toLowerCase() == 'online' ||
              prevLoc.toLowerCase() == 'remote') {
            isOnline = true;
            _locationData = null;
            locationController.text = 'Online';
          } else {
            isOnline = false;
            _locationData = prevLocationData;
            final String locationText =
                prevLocationData?.displayName.isNotEmpty == true
                ? prevLocationData!.displayName
                : prevLoc;
            if (locationText.isNotEmpty) {
              locationController.text = locationText;
            }
          }
        }
        if (!divisionsEnabled &&
            divisions.isEmpty &&
            prevDivisionsEnabled &&
            leagueDivisions.isNotEmpty) {
          divisionsEnabled = true;
          divisions = leagueDivisions;
        }
      });
      if (prevFormat == EventFormat.stations) {
        await _loadStationsTemplates();
        await _loadStationsTags();
      }
    } catch (e) {
      // Best-effort presets only; ignore errors
    }
  }

  Future<void> _loadStationsTemplates() async {
    final String? uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;
    // Load global + user templates (new storage under /_leaguestations)
    final list = await _formatCfgService.loadAllVisibleTemplates(uid);
    if (!mounted) return;
    setState(() {
      _templates = list;
      final bool isTemplateSelection =
          _stationsDropdownValue != null &&
          _stationsDropdownValue != kStationsTemplateCreateNewKey &&
          _stationsDropdownValue != kStationsTemplateLastEventKey;

      if (isTemplateSelection) {
        final bool stillExists = _templates.any(
          (tpl) => tpl.id == _stationsDropdownValue,
        );
        if (stillExists) {
          _selectedTemplateId = _stationsDropdownValue;
        } else {
          _stationsDropdownValue = null;
          _selectedTemplateId = null;
        }
      }

      if (_stationsDropdownValue == null) {
        if (_hasPrevStationsCfg && _prevStationsCfg != null) {
          _stationsDropdownValue = kStationsTemplateLastEventKey;
          _selectedTemplateId = null;
          _stationsConfig ??= _prevStationsCfg;
        } else {
          _selectedTemplateId = null;
          _stationsConfig ??= FormatConfig.empty(name: 'Stations');
        }
      }
    });
  }

  Future<void> _loadStationsTags() async {
    final tags = await _formatCfgService.loadGlobalTags();
    if (!mounted) return;
    setState(() {
      _stationTags = tags;
    });
  }

  List<DropdownMenuItem<String>> _buildStationsDropdownItems() {
    final List<DropdownMenuItem<String>> items = [
      DropdownMenuItem<String>(
        value: kStationsTemplateCreateNewKey,
        child: Row(
          children: [
            Icon(Icons.add, size: 18, color: context.appColors.secondary),
            const HorizontalGap.small(),
            AppText.body('Create new format'),
          ],
        ),
      ),
    ];

    if (_hasPrevStationsCfg) {
      items.add(
        DropdownMenuItem<String>(
          value: kStationsTemplateLastEventKey,
          child: Row(
            children: [
              Icon(Icons.history, size: 18, color: context.appColors.secondary),
              const HorizontalGap.small(),
              AppText.body('Last event format'),
            ],
          ),
        ),
      );
    }

    if (_templates.isNotEmpty) {
      final sortedTemplates = List<FormatTemplate>.from(_templates)
        ..sort((a, b) {
          final tierA = a.isGlobal ? 0 : 1;
          final tierB = b.isGlobal ? 0 : 1;
          final tierCmp = tierA.compareTo(tierB);
          if (tierCmp != 0) return tierCmp;
          return a.name.toLowerCase().compareTo(b.name.toLowerCase());
        });

      for (final tpl in sortedTemplates) {
        final bool isGlobal = tpl.isGlobal;
        final String badge = isGlobal
            ? 'Global'
            : (tpl.isUser ? 'Your format' : 'League');
        items.add(
          DropdownMenuItem<String>(
            value: tpl.id,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Icon(
                      isGlobal ? Icons.public : Icons.person,
                      size: 18,
                      color: isGlobal
                          ? context.appColors.secondary
                          : context.appColors.success,
                    ),
                    const HorizontalGap.small(),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        AppText.body(tpl.name, overflow: TextOverflow.ellipsis),
                        AppText.bodySmall(
                          '${tpl.config.stations.length} stations • '
                          '${tpl.config.totalPutts} putts',
                        ),
                      ],
                    ),
                  ],
                ),
                const HorizontalGap.small(),
                AppText.label(badge),
              ],
            ),
          ),
        );
      }
    }

    return items;
  }

  FormatTemplate? _findTemplateById(String id) {
    for (final tpl in _templates) {
      if (tpl.id == id) return tpl;
    }
    return null;
  }

  void _handleStationsDropdownChange(String? value) {
    if (value == null) return;

    if (value == kStationsTemplateCreateNewKey) {
      setState(() {
        _stationsDropdownValue = value;
        _selectedTemplateId = null;
        _stationsConfig = FormatConfig.empty(name: 'Stations');
        _stationsFormatError = null;
      });
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _editStationsFormat(context);
        }
      });
      return;
    }

    if (value == kStationsTemplateLastEventKey) {
      if (_prevStationsCfg == null) {
        setState(() {
          _stationsDropdownValue = null;
          _stationsFormatError = 'No previous event format found.';
        });
        showErrorSnackbar(
          'Unavailable',
          'There are no earlier events to copy from yet.',
          context,
        );
        return;
      }
      setState(() {
        _stationsDropdownValue = value;
        _selectedTemplateId = null;
        _stationsConfig = _prevStationsCfg;
        _stationsFormatError = null;
      });
      return;
    }

    final template = _findTemplateById(value);
    if (template == null) {
      setState(() {
        _stationsDropdownValue = null;
        _stationsFormatError = 'The selected format is no longer available.';
      });
      showErrorSnackbar(
        'Missing format',
        'Please pick another format.',
        context,
      );
      return;
    }

    setState(() {
      _stationsDropdownValue = value;
      _selectedTemplateId = value;
      _stationsConfig = template.config;
      _stationsFormatError = null;
    });
  }

  Future<void> pickDateTime() async {
    DateTime? date = await pickDate();
    if (date == null) return;

    TimeOfDay? time = await pickTime();
    if (time == null) return;

    setState(() {
      selectedDate = DateTime(
        date.year,
        date.month,
        date.day,
        time.hour,
        time.minute,
      );
      _syncDefaultFlexEnd();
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
    initialTime: TimeOfDay(
      hour: selectedDate.hour,
      minute: selectedDate.minute,
    ),
  );

  /// The season a new event goes in: worked out from its date where the
  /// league keeps seasons automatically, otherwise the one picked.
  Future<String?> _seasonIdForNewEvent() async {
    if (widget.standaloneMode) return null;
    if (activeLeagueProvider.activeLeague?.seasonMode.isAuto ?? false) {
      return activeLeagueProvider.autoSeasonIdFor(selectedDate);
    }
    return _selectedSeasonId;
  }

  Future<void> createEvent() async {
    final List<String> normalizedDivisions = _normalizeDivisionsList(divisions);
    if (!widget.standaloneMode &&
        divisionsEnabled &&
        normalizedDivisions.isNotEmpty) {
      await activeLeagueProvider.updateLeagueDivisions(normalizedDivisions);
    }
    LeagueEvent newEvent = LeagueEvent(
      title: eventTitleController.text,
      date: selectedDate.toIso8601String(),
      endDate: isFlexEvent ? _flexEndDate?.toIso8601String() : null,
      description: descriptionController.text,
      location: locationController.text,
      locationData: _locationData,
      type: _eventType.name,
      limit: limitController.text.isEmpty
          ? 9999999
          : int.parse(limitController.text),
      players: {},
      rounds: 1,
      started: false,
      registration: true,
      finished: false,
      currentRound: 0,
      checkIn: _effectiveCheckInMode.requiresCheckIn,
      checkInMode: _effectiveCheckInMode,
      divisionsEnabled: divisionsEnabled,
      // Standalone events have no league to inherit divisions from, so they
      // must store the division list directly on the event itself.
      divisions: widget.standaloneMode ? normalizedDivisions : null,
      dstIndex: chosenDstIndex,
      ratingEnabled: _ratingEnabled && !_isDoublesEvent,
      allowDraws: _allowDraws && _canAllowDraws,
      // Left unset for other event types, which keep their own defaults.
      allowsGrouping: _canChooseGroups ? _useGroups : null,
      baskets: _eventFormat == EventFormat.cornhole
          ? int.tryParse(_basketsController.text.trim())
          : null,
      countsInAllFormats: widget.standaloneMode || _countsInAllFormats,
      format: _eventFormat,
      playerMode: _playerMode,
      doublesPairingMode: _doublesPairingMode,
      seasonId: _seasonsEnabledForLeague ? await _seasonIdForNewEvent() : null,
      stormPuttPutts: _eventFormat == EventFormat.stormputt
          ? _stormPuttPutts
          : null,
    );

    if (_eventFormat == EventFormat.stations) {
      try {
        (newEvent as dynamic).formatConfig =
            (_stationsConfig ?? FormatConfig.empty(name: 'Stations'));
      } catch (_) {
        // Fallback: write raw map if the typed assignment isn't supported
        try {
          (newEvent as dynamic).formatConfig =
              (_stationsConfig ?? FormatConfig.empty(name: 'Stations'))
                  .toJson();
        } catch (_) {}
      }
    }

    if (!mounted) return;
    showLoadingDialog(
      context: context,
      title: 'Creating Event',
      spinnerColor: context.appColors.success,
    );

    final Map<String, dynamic> payload = newEvent.toJson();
    if (widget.standaloneMode) {
      final User? currentUser = FirebaseAuth.instance.currentUser;
      final String uid = currentUser?.uid ?? '';
      if (uid.isEmpty) {
        if (mounted) {
          Navigator.of(context).pop();
          showErrorSnackbar(
            'Missing user',
            'Sign in again before creating a standalone event.',
            context,
          );
        }
        return;
      }
      payload['createdBy'] = uid;
      payload['admins'] = <String>[uid];
      payload['isFeatured'] = false;
      payload['archived'] = false;
      payload['usePin'] = _standaloneUsePin;
      payload['pin'] = _standaloneUsePin
          ? _standalonePinController.text.trim()
          : '';
      final String createdEventId = await _singleEventService
          .createSingleEventFromPayload(payload);
      // Admins read the PIN from /_pinSecrets; the copy on the event is for
      // older app versions.
      if (_standaloneUsePin) {
        await const EventPinService().save(
          PinScope.singleEvent(createdEventId),
          payload['pin'] as String,
        );
      }
      // Auto-follow the newly created event (best-effort, don't fail creation)
      _singleEventService.starEvent(createdEventId).catchError((_) {});
    } else {
      final league = activeLeagueProvider.activeLeague;
      final leagueId = league?.id;
      if (league == null || leagueId == null) {
        if (mounted) {
          // Dismiss the loading dialog before showing the error.
          Navigator.of(context).pop();
          showErrorSnackbar(
            'Missing league',
            'No active league is available. Please select a league and try again.',
            context,
          );
        }
        return;
      }
      final DatabaseReference eventsRef = FirebaseDatabase.instance
          .ref()
          .child('_leagues')
          .child(leagueId)
          .child('events');
      final DatabaseReference newEventRef = eventsRef.push();
      final String eventId = newEventRef.key!;

      // Attach generated id if your model supports it.
      try {
        (newEvent as dynamic).id = eventId;
      } catch (_) {}

      payload['id'] = eventId;
      // Event and summary in one root update, applied in full or not at all.
      // The league page lists events from their summaries alone, so an event
      // written without one is invisible: it cannot be opened, edited or
      // deleted from anywhere in the app. Writing them separately meant a
      // denied or dropped second write reported success and left exactly
      // that.
      final Map<String, Object?>? creation =
          EventSummaryMirror.creationUpdateFor(newEventRef, payload);
      try {
        if (creation == null) {
          await newEventRef.set(payload);
        } else {
          await FirebaseDatabase.instance.ref().update(creation);
        }
      } catch (error) {
        // Now that the write lands whole or not at all, a refusal has to be
        // said out loud. Unhandled it took the loading dialog down with it
        // and left the player watching a spinner.
        debugPrint('Could not create league event $eventId: $error');
        if (mounted) {
          Navigator.of(context).pop();
          showErrorSnackbar(
            'Could not create event',
            'The event was not saved. Check your connection and try again.',
            context,
          );
        }
        return;
      }

      // Cache the event on the league when it is the soonest upcoming one, so
      // followed leagues can show their next event without loading all events.
      await _leagueNextEventService.tryUpdateNextEventOnCreate(
        leagueId: leagueId,
        eventId: eventId,
        eventPayload: payload,
      );
    }

    if (!mounted) return;

    setState(() {
      selectedDate = selectedDate.add(const Duration(days: 7));
      _flexEndDate = _flexEndDate?.add(const Duration(days: 7));
      currentStep = 0;
      created = true;
    });

    if (!mounted) return;
    Navigator.of(context).pop();

    if (!mounted) return;
    showSuccessSnackbar(
      'Event Created',
      '${eventTitleController.text} was successfully created.',
      context,
    );
    Navigator.of(context).pop(true); // closes the Create Event sheet/page
  }

  Future<void> gotIt() async {
    setState(() {
      containerHeight = 0;
    });
    final prefs = await SharedPreferences.getInstance();
    prefs.setBool('create_event_got_it', true);
    await Future.delayed(const Duration(milliseconds: 1000));
    setState(() {
      created = false;
      containerHeight = 100;
      gotItClicked = true;
    });
  }

  Future<void> _loadGotItPreference() async {
    final prefs = await SharedPreferences.getInstance();
    final hasDismissed = prefs.getBool('create_event_got_it') ?? false;
    if (!mounted) return;
    setState(() {
      gotItClicked = hasDismissed;
    });
  }

  bool formValid() {
    bool base =
        selectedDate != DateTime(1989, 01, 18, 18, 00) &&
        locationController.text.isNotEmpty &&
        eventTitleController.text.isNotEmpty;
    if (divisionsEnabled && divisions.isEmpty) {
      setState(() => divisionsError = 'Add at least one division');
      return false;
    } else {
      divisionsError = '';
    }
    if (widget.standaloneMode && _standaloneUsePin) {
      final String p = _standalonePinController.text.trim();
      final bool pinOk =
          p.length == 4 && p.codeUnits.every((c) => c >= 48 && c <= 57);
      if (!pinOk) {
        setState(() => _standalonePinError = 'PIN must be exactly 4 digits');
        return false;
      }
    }
    if (isFlexEvent &&
        FlexEndDateField.errorFor(selectedDate, _flexEndDate) != null) {
      return false;
    }
    if (_eventFormat == EventFormat.cornhole) {
      return base && chosenDstIndex != 99;
    }
    return base;
  }

  void onStepContinue() {
    final bool isStationsEvent = _eventFormat == EventFormat.stations;
    final bool isCornholeEvent = _eventFormat == EventFormat.cornhole;
    String location = locationController.text;
    String title = eventTitleController.text;
    if (currentStep == 0) {
      if (selectedDate == DateTime(1989, 01, 18, 18, 00)) {
        setState(() {
          dateError = 'Please select a date';
        });
        return;
      }
      setState(() {
        dateError = '';
        currentStep += 1;
      });
    } else if (currentStep == 1) {
      if (title.isEmpty) {
        setState(() {
          titleError = 'Please enter a title';
        });
        return;
      }
      setState(() {
        titleError = '';
        currentStep += 1;
      });
    } else if (currentStep == _whereStepIndex - 1 &&
        isFlexEvent &&
        FlexEndDateField.errorFor(selectedDate, _flexEndDate) != null) {
      // The Ends field says why; stay on the step until it is fixed.
      return;
    } else if (currentStep == _whereStepIndex) {
      if (location.isEmpty && !isOnline) {
        setState(() {
          locationError = 'Please enter a location';
        });
        return;
      }
      setState(() {
        locationError = '';
        currentStep += 1;
      });
    } else if (isStationsEvent && currentStep == _formatSpecificStepIndex) {
      if (_stationsDropdownValue == null) {
        setState(() {
          _stationsFormatError = 'Please choose a format before continuing.';
        });
        showErrorSnackbar(
          'Select format',
          'Pick a stations format before moving on.',
          context,
        );
        return;
      }
      final FormatConfig cfg =
          _stationsConfig ??
          _prevStationsCfg ??
          FormatConfig.empty(name: 'Stations');
      if (cfg.stations.isEmpty) {
        showErrorSnackbar(
          'Missing format',
          'Please configure at least one station before continuing.',
          context,
        );
        return;
      }
      // The format editor streams edits here live, so a station whose points
      // field was cleared (weight -1) can arrive without Apply being pressed.
      final int emptyPoints = cfg.stations.indexWhere((s) => s.weight < 0);
      if (emptyPoints != -1) {
        showErrorSnackbar(
          'Points required',
          'Enter points per hit for station ${emptyPoints + 1} in Edit format.',
          context,
        );
        return;
      }
      setState(() {
        currentStep += 1;
      });
    } else if (isCornholeEvent && currentStep == _formatSpecificStepIndex) {
      if (chosenDstIndex == 99) {
        setState(() {
          dstError = 'Please select a distance';
        });
        return;
      }
      setState(() {
        dstError = '';
        currentStep += 1;
      });
    } else {
      setState(() {
        currentStep += 1;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return buildForm();
  }

  Widget buildForm() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        created && !gotItClicked
            ? AnimatedContainer(
                duration: const Duration(milliseconds: 300),
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: context.appColors.secondary.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                height: containerHeight,
                child: containerHeight == 100
                    ? Column(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          AppText.bodySmall(
                            'Create another one?',
                            fontWeight: FontWeight.bold,
                          ),
                          AppText.bodySmall(
                            'We\'ve set the date one week forward for you.\n'
                            'Maybe changing the title is all you need to do?',
                          ),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: [
                              InkWell(
                                onTap: () {
                                  gotIt();
                                },
                                child: Text(
                                  'Got it',
                                  style: context.appText.bodySmall
                                      .copyWith(fontWeight: FontWeight.bold)
                                      .copyWith(
                                        color: context.appColors.secondary,
                                      ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      )
                    : const SizedBox(),
              )
            : const SizedBox(),
        buildStepper(),
      ],
    );
  }

  Stepper buildStepper() {
    final stepsList = steps();
    final lastStepIndex = stepsList.length - 1;
    final int safeCurrent = currentStep.clamp(0, lastStepIndex);
    // Stepper wraps every step's content in an AnimatedCrossFade, which keeps
    // both children in the tree - so all steps would be inflated and laid out
    // up front, making the form slow to open. Only the visible step gets real
    // content; the rest are empty until they become current. All form state
    // lives in this State (controllers, _locationData, _stationsConfig), so
    // nothing is lost by not keeping the hidden steps mounted.
    final List<Step> visibleSteps = List<Step>.generate(stepsList.length, (
      index,
    ) {
      final Step step = stepsList[index];
      if (index == safeCurrent) {
        return step;
      }
      return Step(
        title: step.title,
        subtitle: step.subtitle,
        label: step.label,
        content: const SizedBox.shrink(),
        isActive: step.isActive,
        state: step.state,
      );
    });
    return Stepper(
      key: ValueKey<int>(stepsList.length),
      physics: const NeverScrollableScrollPhysics(),
      controlsBuilder: (context, details) {
        return buildStepperButtons(details, lastStepIndex);
      },
      connectorColor: WidgetStatePropertyAll(context.appColors.secondary),
      type: StepperType.vertical,
      currentStep: safeCurrent,
      onStepTapped: (value) => setState(() => currentStep = value),
      onStepContinue: () => onStepContinue(),
      onStepCancel: () =>
          setState(() => currentStep == 0 ? currentStep = 0 : currentStep -= 1),
      steps: visibleSteps,
    );
  }

  Row buildStepperButtons(ControlsDetails details, int lastStepIndex) {
    return Row(
      children: [
        if (currentStep != 0) const VerticalGap.medium(),
        AppButton.primary(
          label: currentStep == lastStepIndex ? 'Create Event' : 'Continue',
          onPressed: () async {
            if (currentStep == lastStepIndex) {
              if (formValid()) {
                createEvent();
              } else {
                showErrorSnackbar(
                  'Missing fields',
                  'You have Required fields missing.',
                  context,
                );
              }
            } else {
              final bool isStationsStep =
                  _eventFormat == EventFormat.stations &&
                  currentStep == _formatSpecificStepIndex;
              if (isStationsStep) {
                final FormatConfig cfg =
                    _stationsConfig ??
                    _prevStationsCfg ??
                    FormatConfig.empty(name: 'Stations');
                if (cfg.stations.isEmpty) {
                  showErrorSnackbar(
                    'Missing format',
                    'Please configure at least one station before continuing.',
                    context,
                  );
                  return;
                }
              }
              onStepContinue();
            }
          },
        ),
        if (currentStep != 0)
          AppButton.text(label: 'Back', onPressed: details.onStepCancel),
      ],
    );
  }

  /// Stations setup step for EventFormat.stations
  Step stationsSetupStep() {
    return Step(
      title: Row(
        children: [AppText.body('Stations setup', fontWeight: FontWeight.bold)],
      ),
      subtitle: AppText.bodySmall('Review and edit your format'),
      content: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Card(
            child: DropdownButton<String>(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              borderRadius: BorderRadius.circular(8),
              elevation: 1,
              underline: Container(),
              value: _stationsDropdownValue,
              isExpanded: true,
              hint: const Text('Select a stations format'),
              items: _buildStationsDropdownItems(),
              onChanged: _handleStationsDropdownChange,
            ),
          ),
          if (_stationsFormatError != null) ...[
            const VerticalGap.tiny(),
            AppText.label(
              _stationsFormatError!,
              color: context.appColors.error,
            ),
          ],
          const VerticalGap.medium(),
          Builder(
            builder: (_) {
              final FormatConfig cfg =
                  _stationsConfig ??
                  _prevStationsCfg ??
                  FormatConfig.empty(name: 'Stations');
              final int count = cfg.stations.length;
              final String label = count == 1 ? 'station' : 'stations';
              final int totalPutts = cfg.totalPutts;
              final String puttLabel = totalPutts == 1 ? 'putt' : 'putts';
              final String nameTrimmed = cfg.name.trim();
              final String displayName = nameTrimmed.isNotEmpty
                  ? nameTrimmed
                  : 'Stations';
              return Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: context.appColors.secondary.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    AppText.body(displayName, fontWeight: FontWeight.bold),
                    AppText.bodySmall('$count $label • $totalPutts $puttLabel'),
                  ],
                ),
              );
            },
          ),
          Align(
            alignment: Alignment.centerLeft,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                AppButton.text(
                  onPressed: () => _editStationsFormat(context),
                  icon: Icons.edit,
                  label: 'Edit',
                ),
                const HorizontalGap.small(),
                AppButton.text(
                  onPressed: () => _viewStationsFormat(context),
                  icon: Icons.visibility,
                  label: 'View',
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Step 1: When will the event take place?
  List<Step> steps() {
    final String loc = Platform.localeName;
    return [
      Step(
        title: AppText.body('When?', fontWeight: FontWeight.bold),
        subtitle: AppText.bodySmall('When will the event take place?'),
        content: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const VerticalGap.tiny(),
            TextFormField(
              readOnly: true,
              controller: TextEditingController(
                text: selectedDate == DateTime(1989, 01, 18, 18, 00)
                    ? ''
                    : !loc.endsWith('US')
                    ? DateFormat('E MMM d y, ').add_jm().format(selectedDate)
                    : DateFormat('dd.MMM.y HH:mm').format(selectedDate),
              ),
              decoration: const InputDecoration(
                labelText: 'Event Date*',
                suffixIcon: Icon(Icons.calendar_today),
              ),
              onTap: () async {
                await pickDateTime();
                setState((() {}));
              },
              validator: (value) {
                if (selectedDate == DateTime(2022, 01, 01, 00, 00)) {
                  return 'Please select a date';
                }
                return null;
              },
            ),
            AppText.bodySmall(dateError, color: context.appColors.error),
          ],
        ),
      ),
      whatStep(),
      formatStep(),
      whereStep(),
      if (_eventFormat == EventFormat.stations) stationsSetupStep(),
      if (_eventFormat == EventFormat.cornhole) dstStep(),
      optionalInfoStep(),
      previewAndFinishStep(),
    ];
  }

  /// Step 2: What will the event be called?
  Step whereStep() {
    return Step(
      title: Row(
        children: [AppText.body('Where?', fontWeight: FontWeight.bold)],
      ),
      subtitle: AppText.bodySmall('What is the location of the event?'),
      content: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const VerticalGap.tiny(),

          // ── Location / Online toggle ──────────────────────────────────────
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
                  // Stored as the location so the event is recognised as
                  // online when it is read back.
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

          // ── Content based on toggle ───────────────────────────────────────
          if (isOnline)
            AppText.bodySmall(
              'The event does not have a physical location. Players join from where they are.',
              color: context.appColors.textMuted,
            )
          else
            // Physical location picker with search + current location.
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

          AppText.bodySmall(locationError, color: context.appColors.error),
        ],
      ),
    );
  }

  /// Step 3: Where will the event take place?
  Step whatStep() {
    return Step(
      title: AppText.body('What?', fontWeight: FontWeight.bold),
      subtitle: AppText.bodySmall('What will you call the event?'),
      content: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const VerticalGap.tiny(),
          TextFormField(
            keyboardType: TextInputType.text,
            controller: eventTitleController,
            decoration: const InputDecoration(
              labelText: 'Event Title* (ex. MyLeague #1)',
            ),
            validator: (value) {
              if (value == null || value.isEmpty) {
                return 'Please enter a title';
              }
              return null;
            },
          ),
          AppText.bodySmall(titleError, color: context.appColors.error),
          const VerticalGap.tiny(),
          TextFormField(
            enableSuggestions: false,
            maxLength: 150,
            maxLines: 3,
            minLines: 3,
            controller: descriptionController,
            keyboardType: TextInputType.text,
            decoration: const InputDecoration(
              labelText: 'Description/Notes (Optional)',
              contentPadding: EdgeInsets.symmetric(
                vertical: 16,
                horizontal: 16,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Step formatStep() {
    return Step(
      title: AppText.body('Format & Type', fontWeight: FontWeight.bold),
      subtitle: AppText.bodySmall('Pick how this event should run'),
      content: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const VerticalGap.tiny(),
          DropdownButtonFormField<EventType>(
            initialValue: _eventType,
            decoration: const InputDecoration(labelText: 'Competition Type'),
            items: const [
              DropdownMenuItem(
                value: EventType.classic,
                child: Text('Classic (everyone together)'),
              ),
              DropdownMenuItem(
                value: EventType.flex,
                child: Text('Flex (play anytime)'),
              ),
              DropdownMenuItem(
                value: EventType.bracket,
                child: Text('Bracket (single elimination)'),
              ),
            ],
            onChanged: (EventType? value) {
              if (value != null) {
                _updateEventType(value);
              }
            },
          ),
          if (isFlexEvent) ...[
            const VerticalGap.medium(),
            FlexEndDateField(
              start: selectedDate,
              end: _flexEndDate,
              onChanged: (DateTime? value) => setState(() {
                _flexEndTouched = true;
                _flexEndDate = value;
              }),
            ),
          ],
          const VerticalGap.medium(),
          DropdownButtonFormField<EventFormat>(
            decoration: const InputDecoration(labelText: 'Game Format'),
            initialValue: _eventFormat,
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
                enabled: _eventType != EventType.flex,
                child: Text(
                  'Cornhole',
                  style: TextStyle(
                    color: _eventType == EventType.flex
                        ? context.appColors.textMuted
                        : context.appColors.textPrimary,
                  ),
                ),
              ),
            ],
            onChanged: (EventFormat? value) {
              if (value != null) {
                _updateEventFormat(value);
              }
            },
          ),
          const VerticalGap.medium(),
          // Same picker as Location / Online.
          ToggleButtons(
            isSelected: [
              _playerMode == PlayerMode.singles,
              _playerMode == PlayerMode.doubles,
            ],
            onPressed: (int i) => setState(() {
              _playerMode = PlayerMode.values[i];
              _normalizeDoublesPairingMode();
            }),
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
          if (_playerMode == PlayerMode.doubles) ...[
            const VerticalGap.medium(),
            DropdownButtonFormField<DoublesPairingMode>(
              initialValue: _doublesPairingMode,
              // The labels are longer than the field is wide on a phone, so
              // the menu takes the full width and each label may wrap.
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Pairing Mode'),
              items: [
                const DropdownMenuItem(
                  value: DoublesPairingMode.manual,
                  child: Text('Players choose partners'),
                ),
                const DropdownMenuItem(
                  value: DoublesPairingMode.random,
                  child: Text('Admin pairing'),
                ),
                if (_floatingTeamsAvailable)
                  const DropdownMenuItem(
                    value: DoublesPairingMode.float,
                    child: Text('Floating teams'),
                  ),
              ],
              onChanged: (DoublesPairingMode? value) {
                if (value == null) return;
                setState(() {
                  _doublesPairingMode = value;
                });
              },
            ),
            if (_doublesPairingMode == DoublesPairingMode.random) ...[
              const VerticalGap.small(),
              AppText.label(
                'The admin sets up the pairs, either drawing them at random or '
                'balancing them by putting rating. Players do not pick '
                'partners.',
              ),
            ],
            if (_doublesPairingMode == DoublesPairingMode.float) ...[
              const VerticalGap.small(),
              AppText.label(
                'Teams are drawn fresh for every round and nobody partners the '
                'same player twice until all combinations are used. The '
                'leaderboard is per player.',
              ),
            ],
          ],
          const VerticalGap.medium(),
        ],
      ),
    );
  }

  /// Step 4: Choose the distance for the event?
  Step dstStep() {
    return Step(
      title: Row(
        children: [AppText.body('Distance', fontWeight: FontWeight.bold)],
      ),
      subtitle: AppText.bodySmall('Choose the distance for the event'),
      content: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const VerticalGap.tiny(),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: List.generate(
              dst.length,
              (index) => InkWell(
                onTap: () => chooseDst(index),
                child: Chip(
                  backgroundColor: chosenDstIndex == index
                      ? context.appColors.successMutedStrong
                      : context.appColors.onSurface.withValues(alpha: 0.1),
                  label: AppText.body(
                    dst[index],
                    fontWeight: index == chosenDstIndex
                        ? FontWeight.bold
                        : FontWeight.normal,
                  ),
                ),
              ),
            ),
          ),
          AppText.body(dstError, color: context.appColors.error),
        ],
      ),
    );
  }

  bool get _venueHasCoordinates =>
      !isOnline && _locationData?.hasCoordinates == true;

  CheckInMode get _effectiveCheckInMode => CheckInModePicker.effectiveMode(
    checkInMode,
    venueHasCoordinates: _venueHasCoordinates,
  );

  /// Step 4/5: Player limit and check-in
  Step optionalInfoStep() {
    return Step(
      title: Row(
        children: [AppText.body('Optional info', fontWeight: FontWeight.bold)],
      ),
      subtitle: AppText.bodySmall(
        isFlexEvent ? 'Player limit' : 'Player limit and check-in',
      ),
      content: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const VerticalGap.tiny(),
          if (_seasonsEnabledForLeague &&
              _availableSeasons.isNotEmpty &&
              !(activeLeagueProvider.activeLeague?.seasonMode.isAuto ??
                  false)) ...[
            DropdownButtonFormField<String>(
              initialValue: _selectedSeasonId,
              decoration: const InputDecoration(labelText: 'Season (optional)'),
              items: _availableSeasons
                  .map(
                    (s) => DropdownMenuItem(value: s.id, child: Text(s.title)),
                  )
                  .toList(),
              onChanged: (val) => setState(() {
                _selectedSeasonId = val;
              }),
            ),
            const VerticalGap.medium(),
          ],
          TextFormField(
            controller: limitController,
            validator: (value) {
              if (value == 0.toString()) {
                return 'Please enter a number higher than 0';
              }
              return null;
            },
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(label: Text('Max Players')),
          ),
          if (_eventFormat == EventFormat.stormputt) ...[
            const VerticalGap.medium(),
            Align(
              alignment: Alignment.centerLeft,
              child: AppText.bodySmall(
                'StormPutt Putts',
                fontWeight: FontWeight.bold,
              ),
            ),
            const VerticalGap.tiny(),
            DropdownButtonFormField<int>(
              initialValue: (_stormPuttPutts == 18) ? 18 : 36,
              items: const [
                DropdownMenuItem(value: 18, child: Text('18 putts')),
                DropdownMenuItem(value: 36, child: Text('36 putts')),
              ],
              onChanged: (val) {
                if (val == null) return;
                setState(() => _stormPuttPutts = (val == 18) ? 18 : 36);
              },
              decoration: const InputDecoration(hintText: 'Select total putts'),
            ),
          ],
          if (!isFlexEvent) ...[
            const VerticalGap.medium(),
            AppText.bodySmall('Player check-in', fontWeight: FontWeight.bold),
            CheckInModePicker(
              value: checkInMode,
              venueHasCoordinates: _venueHasCoordinates,
              onChanged: (mode) => setState(() => checkInMode = mode),
            ),
          ],
          if (_eventFormat == EventFormat.cornhole) ...[
            const VerticalGap.medium(),
            TextFormField(
              controller: _basketsController,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              autovalidateMode: AutovalidateMode.onUserInteraction,
              validator: validateBaskets,
              decoration: const InputDecoration(
                label: Text('Number of baskets (optional)'),
                helperText:
                    'With 4 baskets, matches 1-4 start and the rest wait. '
                    'Empty starts every match at once.',
                helperMaxLines: 2,
              ),
            ),
          ],
          if (_canChooseGroups) ...[
            const VerticalGap.medium(),
            SwitchListTile.adaptive(
              contentPadding: EdgeInsets.zero,
              value: _useGroups,
              onChanged: (value) => setState(() => _useGroups = value),
              title: AppText.bodySmall('Groups', fontWeight: FontWeight.bold),
              subtitle: AppText.label(
                _useGroups
                    ? 'You set up groups before each round, and players score '
                          'their whole group'
                    : 'No groups. Every player scores their own card',
              ),
              activeTrackColor: context.appColors.secondary,
            ),
          ],
          if (_canAllowDraws) ...[
            const VerticalGap.medium(),
            SwitchListTile.adaptive(
              contentPadding: EdgeInsets.zero,
              value: _allowDraws,
              onChanged: (value) {
                setState(() {
                  _allowDraws = value;
                });
              },
              title: AppText.bodySmall(
                'Allow draws',
                fontWeight: FontWeight.bold,
              ),
              subtitle: AppText.label(
                _allowDraws
                    ? 'Level at the points to win is a draw. Win 2 points, '
                          'draw 1, loss 0'
                    : 'Every match plays on until there is a winner',
              ),
              activeTrackColor: context.appColors.secondary,
            ),
          ],
          const VerticalGap.medium(),
          SwitchListTile.adaptive(
            contentPadding: EdgeInsets.zero,
            // A doubles result is a team's, so it never moves a player rating.
            value: _ratingEnabled && !_isDoublesEvent,
            onChanged: _isDoublesEvent
                ? null
                : (value) {
                    setState(() {
                      _ratingEnabled = value;
                    });
                  },
            title: AppText.bodySmall(
              'Putting rating',
              fontWeight: FontWeight.bold,
            ),
            subtitle: AppText.label(
              _isDoublesEvent
                  ? 'Doubles events are never rated'
                  : 'Update player ratings when results are saved and finished',
            ),
            activeTrackColor: context.appColors.secondary,
          ),
          // A standalone event has no league leaderboard to be counted in.
          if (!widget.standaloneMode) ...[
            const VerticalGap.medium(),
            SwitchListTile.adaptive(
              contentPadding: EdgeInsets.zero,
              value: _countsInAllFormats,
              onChanged: (value) {
                setState(() {
                  _countsInAllFormats = value;
                });
              },
              title: AppText.bodySmall(
                'Count in Overall',
                fontWeight: FontWeight.bold,
              ),
              subtitle: AppText.label(
                _countsInAllFormats
                    ? 'Points count on the Overall league leaderboard as well '
                          'as this format\'s own'
                    : 'Points count only on this format\'s own league '
                          'leaderboard, not Overall',
              ),
              activeTrackColor: context.appColors.secondary,
            ),
          ],
          _buildDivisionsEditor(),
          if (widget.standaloneMode) _buildStandalonePinEditor(),
        ],
      ),
    );
  }

  Widget _buildStandalonePinEditor() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const VerticalGap.medium(),
        SwitchListTile.adaptive(
          contentPadding: EdgeInsets.zero,
          value: _standaloneUsePin,
          onChanged: (val) {
            setState(() {
              _standaloneUsePin = val;
              _standalonePinError = '';
            });
          },
          title: AppText.bodySmall(
            'Require PIN to join',
            fontWeight: FontWeight.bold,
          ),
          subtitle: AppText.label(
            'Players must enter a 4-digit code to register',
          ),
          activeTrackColor: context.appColors.secondary,
        ),
        if (_standaloneUsePin) ...[
          const VerticalGap.tiny(),
          TextFormField(
            controller: _standalonePinController,
            keyboardType: TextInputType.number,
            maxLength: 4,
            decoration: const InputDecoration(labelText: 'PIN (4 digits)'),
            onChanged: (_) => setState(() => _standalonePinError = ''),
          ),
          if (_standalonePinError.isNotEmpty)
            AppText.bodySmall(
              _standalonePinError,
              color: context.appColors.error,
            ),
        ],
      ],
    );
  }

  Widget _buildDivisionsEditor() {
    final bool isDoubles = _playerMode == PlayerMode.doubles;
    final String divisionSubtitle = isDoubles
        ? 'Teams set their division in the team name menu'
        : 'Let players register into divisions';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SwitchListTile.adaptive(
          contentPadding: EdgeInsets.zero,
          value: divisionsEnabled,
          onChanged: (value) {
            setState(() {
              divisionsEnabled = value;
              if (!divisionsEnabled) {
                divisionsError = '';
              } else if (divisions.isEmpty) {
                divisions = _normalizeDivisionsList(
                  widget.standaloneMode
                      ? const <String>[]
                      : activeLeagueProvider.activeLeague?.divisions ??
                            const <String>[],
                );
              }
            });
          },
          title: AppText.bodySmall(
            'Enable divisions',
            fontWeight: FontWeight.bold,
          ),
          subtitle: AppText.label(divisionSubtitle),
          activeTrackColor: context.appColors.secondary,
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
          if (divisionsError.isNotEmpty) ...[
            AppText.bodySmall(divisionsError, color: context.appColors.error),
            const VerticalGap.tiny(),
          ],
          if (divisions.isNotEmpty)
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
    );
  }

  Future<void> _editStationsFormat(BuildContext context) async {
    final settings = Provider.of<SettingsProvider>(context, listen: false);
    final List<String> meterDistances = List<String>.from(
      settings.meterDstFull,
      growable: false,
    );
    final List<String> feetDistances = List<String>.from(
      settings.feetDstFull,
      growable: false,
    );

    final FormatConfig initial =
        _stationsConfig ??
        _prevStationsCfg ??
        FormatConfig.empty(name: 'Stations');

    await showStationsFormatManager(
      context: context,
      title: 'Edit format',
      meterDistances: meterDistances,
      feetDistances: feetDistances,
      availableTags: _stationTags,
      initialConfig: initial,
      templates: _templates,
      hasPreviousConfig: _hasPrevStationsCfg,
      previousConfig: _prevStationsCfg,
      selectedTemplateId: _selectedTemplateId,
      startWithCreateNew:
          _stationsDropdownValue == kStationsTemplateCreateNewKey,
      onTemplateSelected: (templateId, cfg) {
        setState(() {
          _selectedTemplateId = templateId;
          if (templateId == null) {
            if (identical(cfg, _prevStationsCfg)) {
              _stationsDropdownValue = kStationsTemplateLastEventKey;
            } else {
              _stationsDropdownValue = kStationsTemplateCreateNewKey;
            }
          } else {
            _stationsDropdownValue = templateId;
          }
          _stationsConfig = cfg;
          _stationsFormatError = null;
        });
      },
      onConfigChanged: (cfg) {
        setState(() => _stationsConfig = cfg);
      },
      onSaveTemplate: (cfg, {existingTemplateId}) =>
          _saveTemplateFromManager(cfg, existingTemplateId: existingTemplateId),
      onDeleteTemplate: _deleteTemplateFromManager,
      onApply: (cfg) async {
        setState(() => _stationsConfig = cfg);
      },
    );
  }

  Future<void> _viewStationsFormat(BuildContext context) async {
    String name;
    FormatConfig cfg;
    if (_selectedTemplateId != null && _templates.isNotEmpty) {
      final tpl = _templates.firstWhere(
        (e) => e.id == _selectedTemplateId,
        orElse: () => _templates.first,
      );
      name = tpl.name;
      cfg = tpl.config;
    } else {
      name = _stationsConfig?.name ?? 'Stations';
      cfg = _stationsConfig ?? FormatConfig.empty(name: 'Stations');
    }

    await showStationsViewerSheet(
      context,
      title: 'View format',
      templateName: name,
      templateConfig: cfg,
      availableTags: _stationTags,
    );
  }

  /// Step 5/6: Preview and Finish
  Step previewAndFinishStep() {
    return Step(
      title: AppText.body('Preview and Finish', fontWeight: FontWeight.bold),
      subtitle: AppText.bodySmall(
        'Let\'s see how it looks and create the event!',
      ),
      content: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: double.infinity,
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(12.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    AppText.body(
                      eventTitleController.text,
                      fontWeight: FontWeight.bold,
                    ),
                    Row(
                      children: [
                        Icon(
                          Icons.date_range,
                          size: 18,
                          color: context.appColors.onBackground,
                        ),
                        const VerticalDivider(width: 4),
                        Flexible(
                          child: AppText.bodySmall(
                            selectedDate == DateTime(2022, 01, 01, 00, 00)
                                ? ''
                                : isFlexEvent
                                ? FlexWindowFormat.window(
                                    selectedDate,
                                    _flexEndDate,
                                  )
                                : DateFormat('yyyy-MM-dd').format(selectedDate),
                          ),
                        ),
                      ],
                    ),
                    Row(
                      children: [
                        Icon(
                          Icons.location_on,
                          size: 18,
                          color: context.appColors.onBackground,
                        ),
                        const VerticalDivider(width: 4),
                        AppText.bodySmall(locationController.text),
                      ],
                    ),
                    Row(
                      children: [
                        Icon(
                          Icons.event_available,
                          size: 18,
                          color: context.appColors.onBackground,
                        ),
                        const VerticalDivider(width: 4),
                        AppText.bodySmall(
                          _eventType == EventType.flex ? 'Flex' : 'Classic',
                        ),
                      ],
                    ),
                    Row(
                      children: [
                        Icon(
                          Icons.group,
                          size: 18,
                          color: context.appColors.onBackground,
                        ),
                        const VerticalDivider(width: 4),
                        // The floating-teams label is the longest of these, so
                        // it gives way rather than running off a narrow card.
                        Flexible(
                          child: AppText.bodySmall(
                            _playerMode == PlayerMode.doubles
                                ? switch (_doublesPairingMode) {
                                    DoublesPairingMode.random =>
                                      'Doubles (admin pairing)',
                                    DoublesPairingMode.float =>
                                      'Doubles (floating teams)',
                                    DoublesPairingMode.manual =>
                                      'Doubles (manual)',
                                  }
                                : 'Singles',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                    Row(
                      children: [
                        Icon(
                          Icons.sports,
                          size: 18,
                          color: context.appColors.onBackground,
                        ),
                        const VerticalDivider(width: 4),
                        AppText.bodySmall(
                          _eventFormat.name[0].toUpperCase() +
                              _eventFormat.name.substring(1),
                        ),
                      ],
                    ),
                    if (_eventFormat == EventFormat.cornhole)
                      Row(
                        children: [
                          Icon(
                            Icons.straighten,
                            size: 18,
                            color: context.appColors.onBackground,
                          ),
                          const VerticalDivider(width: 4),
                          AppText.bodySmall(
                            chosenDstIndex == 99 ? '' : dst[chosenDstIndex],
                          ),
                        ],
                      ),
                    Row(
                      children: [
                        Icon(
                          Icons.comment,
                          size: 18,
                          color: context.appColors.onBackground,
                        ),
                        const VerticalDivider(width: 4),
                        AppText.bodySmall(descriptionController.text),
                      ],
                    ),
                    Row(
                      children: [
                        Icon(
                          Icons.flag,
                          size: 18,
                          color: context.appColors.onBackground,
                        ),
                        const VerticalDivider(width: 4),
                        AppText.bodySmall(
                          divisionsEnabled && divisions.isNotEmpty
                              ? 'Divisions: ${_normalizeDivisionsList(divisions).join(', ')}'
                              : 'Divisions: Off',
                        ),
                      ],
                    ),
                    Row(
                      children: [
                        Icon(
                          Icons.person,
                          size: 18,
                          color: context.appColors.onBackground,
                        ),
                        const VerticalDivider(width: 4),
                        AppText.bodySmall(
                          limitController.text.isEmpty
                              ? 'Max Players: No limit'
                              : 'Max Players: ${limitController.text}',
                        ),
                      ],
                    ),
                    if (_eventFormat == EventFormat.stormputt)
                      Row(
                        children: [
                          Icon(
                            Icons.sports_golf,
                            size: 18,
                            color: context.appColors.onBackground,
                          ),
                          const VerticalDivider(width: 4),
                          AppText.bodySmall(
                            'StormPutt: $_stormPuttPutts putts',
                          ),
                        ],
                      ),
                    !isFlexEvent
                        ? Row(
                            children: [
                              Icon(
                                Icons.check,
                                size: 18,
                                color: context.appColors.onBackground,
                              ),
                              const VerticalDivider(width: 4),
                              AppText.bodySmall(
                                "Check-in: ${_effectiveCheckInMode.label}",
                              ),
                            ],
                          )
                        : const SizedBox.shrink(),
                  ],
                ),
              ),
            ),
          ),
          const VerticalGap.medium(),
        ],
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
