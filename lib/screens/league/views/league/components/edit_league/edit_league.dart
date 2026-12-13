import 'package:dgputt/models/valid_rounds_share.dart';
import 'package:dgputt/models/points_system.dart';
import 'package:dgputt/components/points_system_picker.dart';
import 'dart:io';
import 'package:dgputt/components/full_width_toggle_buttons.dart';
import 'package:dgputt/components/info_header.dart';
import 'package:dgputt/components/error_snackbar.dart';
import 'package:dgputt/components/loading_dialog.dart';
import 'package:dgputt/components/success_snackbar.dart';
import 'package:dgputt/models/league_models.dart';
import 'package:dgputt/models/season_mode.dart';
import 'package:dgputt/services/league/season_service.dart';
import 'package:dgputt/providers/league/active_league/active_league_provider.dart';
import 'package:dgputt/providers/league/leagues_provider.dart';
import 'package:dgputt/screens/league/views/league/components/edit_league/components/admins/edit_league_admins.dart';
import 'package:dgputt/services/countries/countries.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'components/edit_league_logo_picker.dart';
import 'components/transfer_events_sheet.dart';
import 'package:dgputt/design_system/horizontal_gap.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/app_button.dart';
import 'package:uuid/uuid.dart';

class EditLeagueForm extends StatefulWidget {
  const EditLeagueForm({super.key});

  @override
  State<EditLeagueForm> createState() => _EditLeagueFormState();
}

class _EditLeagueFormState extends State<EditLeagueForm> {
  final _formKey = GlobalKey<FormState>();

  // Controllers
  final TextEditingController leagueTitleController = TextEditingController();
  final TextEditingController pinController = TextEditingController();
  ValidRoundsShare validRoundsShare = ValidRoundsShare.defaultShare;
  PointsSystem pointsSystem = PointsSystem.standard;
  final TextEditingController contactController = TextEditingController();
  String selectedCountry = '';
  final TextEditingController seasonTitleController = TextEditingController();
  String seasonError = '';
  bool seasonsEnabled = false;
  List<LeagueSeason> seasons = [];
  String? activeSeasonId;
  SeasonMode seasonMode = SeasonMode.manual;

  bool usePin = true;
  List<dynamic> admins = [];

  late LeagueInstance league;

  File? _pickedImageFile;

  void _addSeason() {
    final title = seasonTitleController.text.trim();
    if (title.isEmpty) {
      setState(() => seasonError = 'Enter a season title (max 16 chars)');
      return;
    }
    if (title.length > 16) {
      setState(() => seasonError = 'Max 16 characters');
      return;
    }
    final id = const Uuid().v4();
    setState(() {
      seasons.add(LeagueSeason(id: id, title: title));
      seasonTitleController.clear();
      seasonError = '';
      activeSeasonId ??= id;
    });
  }

  /// Puts the seasons and events in line with the chosen mode: see
  /// [SeasonService.plan]. Always shown for an automatic mode. Warns first,
  /// since it deletes seasons and overrides tags, and applies at once rather
  /// than with Save Changes, since it writes to the events themselves.
  Widget _autoAssignButton(
    BuildContext context,
    ActiveLeagueProvider leagueProvider,
  ) {
    return SizedBox(
      width: double.infinity,
      child: AppButton.primary(
        icon: Icons.auto_fix_high,
        label: 'Auto-assign season',
        onPressed: () async {
          final SeasonAssignmentPlan plan = SeasonService.plan(
            mode: seasonMode,
            seasons: seasons,
            events: leagueProvider.eventSummaries ?? const <LeagueEvent>[],
          );
          final bool confirmed = await _confirmAutoAssign(context, plan);
          if (!confirmed || !context.mounted) return;
          showLoadingDialog(
            context: context,
            title: 'Assigning seasons',
            spinnerColor: context.appColors.success,
          );
          final NavigatorState navigator = Navigator.of(context);
          try {
            await leagueProvider.applyAutoSeasons(seasonMode, plan);
            if (!mounted) return;
            setState(() {
              seasonsEnabled = true;
              seasons = List<LeagueSeason>.from(plan.seasons);
              activeSeasonId = plan.activeSeasonId ?? activeSeasonId;
            });
          } catch (e) {
            if (context.mounted) {
              showErrorSnackbar(
                'Could not assign seasons',
                'Check your connection and try again.',
                context,
              );
            }
          } finally {
            navigator.pop();
          }
        },
      ),
    );
  }

  Future<bool> _confirmAutoAssign(
    BuildContext context,
    SeasonAssignmentPlan plan,
  ) async {
    final bool? result = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Auto-assign seasons?'),
        content: Text(
          'This will:\n'
          '- create missing seasons (${plan.createdSeasons.length})\n'
          '- delete seasons not named like ${seasonMode.label.toLowerCase()} '
          'seasons (${plan.removedSeasons.length})\n'
          '- set every event\'s season from its date, replacing any season '
          'you set by hand (${plan.assignments.length} events change)\n\n'
          'This cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(
              'Auto-assign',
              style: TextStyle(color: dialogContext.appColors.error),
            ),
          ),
        ],
      ),
    );
    return result ?? false;
  }

  String? get _activeSeasonTitle => seasons
      .where((s) => s.id == activeSeasonId)
      .map((s) => s.title)
      .firstOrNull;

  void _removeSeason(String id) {
    setState(() {
      seasons.removeWhere((s) => s.id == id);
      if (activeSeasonId == id) {
        activeSeasonId = seasons.isNotEmpty ? seasons.first.id : null;
      }
    });
  }

  @override
  void initState() {
    super.initState();
    final leagueProvider = Provider.of<ActiveLeagueProvider>(
      context,
      listen: false,
    );

    if (leagueProvider.activeLeague != null) {
      league = leagueProvider.activeLeague!;
      leagueTitleController.text = league.title ?? '';
      pinController.text = league.pin ?? '';
      _loadPin(leagueProvider);
      validRoundsShare =
          league.validRoundsShare ?? ValidRoundsShare.defaultShare;
      pointsSystem = league.pointsSystem ?? PointsSystem.standard;
      contactController.text = league.contactEmail ?? '';
      selectedCountry = league.location ?? '';
      seasonsEnabled = league.seasonsEnabled ?? false;
      seasons = List<LeagueSeason>.from(league.seasons ?? const []);
      activeSeasonId = league.activeSeasonId;
      seasonMode = league.seasonMode;

      usePin = league.usePin ?? false;
      admins = league.admins ?? [];
    }
  }

  /// Shows the PIN admins keep in /_pinSecrets, unless the admin has
  /// already started editing it.
  Future<void> _loadPin(ActiveLeagueProvider leagueProvider) async {
    final String shown = pinController.text;
    final String pin = await leagueProvider.loadPinForAdmin();
    if (!mounted || pinController.text != shown) return;
    pinController.text = pin;
  }

  @override
  void dispose() {
    leagueTitleController.dispose();
    pinController.dispose();
    contactController.dispose();
    seasonTitleController.dispose();
    super.dispose();
  }

  /// The outline every boxed control in this form uses. It matches the text
  /// field outline (lib/theme/widgets/input_decoration.dart) so the form
  /// reads as one set of fields.
  ShapeBorder _fieldShape(BuildContext context) => RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(8),
    side: BorderSide(
      color: context.appColors.textPrimary.withValues(alpha: 0.2),
    ),
  );

  @override
  Widget build(BuildContext context) {
    return Consumer<ActiveLeagueProvider>(
      builder: (context, leagueProvider, child) {
        if (leagueProvider.loadingLeague) {
          return const Center(child: CircularProgressIndicator.adaptive());
        }

        return Form(
          key: _formKey,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              // Main content (scrollable)
              buildEditLeagueFormFields(context, leagueProvider),
              // Action buttons (Save, Delete)
              buildActionButtons(context, leagueProvider),
            ],
          ),
        );
      },
    );
  }

  Widget buildEditLeagueFormFields(
    BuildContext context,
    ActiveLeagueProvider leagueProvider,
  ) {
    return SingleChildScrollView(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // TITLE
            const InfoHeader(
              text: 'Title',
              dialogContent:
                  'The title of the League.\nThis is visible to everyone.\nPlease keep it appropriate.',
            ),
            const VerticalGap.tiny(),
            TextFormField(
              maxLength: 20,
              controller: leagueTitleController,
              validator: (value) {
                if (value == null || value.trim().isEmpty) {
                  return 'Please enter a league title';
                }
                return null;
              },
            ),
            const VerticalGap.small(),

            // PIN
            const InfoHeader(
              text: 'PIN',
              dialogContent:
                  '4-digit code used when players register for events.\nTurn off PIN if you don\'t want to use it.',
            ),
            const VerticalGap.tiny(),
            TextFormField(
              keyboardType: TextInputType.number,
              controller: pinController,
              validator: (value) {
                if (value == null || value.trim().isEmpty) {
                  return 'Please enter a PIN';
                }
                if (value.length != 4) {
                  return 'PIN must be exactly 4 digits';
                }
                final bool allDigits = value.codeUnits.every(
                  (code) => code >= 48 && code <= 57,
                );
                if (!allDigits) {
                  return 'PIN must contain only numbers';
                }
                return null;
              },
            ),
            const VerticalGap.small(),

            // USE PIN CHECKBOX
            const InfoHeader(
              text: 'Require PIN for events',
              dialogContent:
                  'If enabled, players must enter this 4-digit code to join any event in the league.',
            ),
            const VerticalGap.tiny(),
            // A Material rather than a decorated Container: the tile paints
            // its ink on the nearest Material ancestor, so a coloured box in
            // between would hide it.
            Material(
              color: context.appColors.surface,
              shape: _fieldShape(context),
              clipBehavior: Clip.antiAlias,
              child: SwitchListTile.adaptive(
                contentPadding: const EdgeInsets.symmetric(horizontal: 16),
                title: AppText.body(
                  usePin ? 'PIN required' : 'PIN not required',
                ),
                value: usePin,
                onChanged: (bool val) => setState(() => usePin = val),
              ),
            ),
            const VerticalGap.small(),

            // VALID ROUNDS
            const InfoHeader(
              text: 'Rounds counting in the total',
              dialogContent:
                  'How many of the rounds played in the league count in a player\'s total. Each player\'s best rounds are added up.\nWith 2/3 and 12 rounds played, the best 8 count. The number grows as more events finish.',
            ),
            const VerticalGap.tiny(),
            FullWidthToggleButtons<ValidRoundsShare>(
              values: ValidRoundsShare.values,
              selected: validRoundsShare,
              labelOf: (ValidRoundsShare share) => share.label,
              onChanged: (ValidRoundsShare picked) =>
                  setState(() => validRoundsShare = picked),
            ),
            const VerticalGap.small(),

            // POINTS SYSTEM
            PointsSystemPicker(
              value: pointsSystem,
              onChanged: (PointsSystem next) =>
                  setState(() => pointsSystem = next),
            ),

            // Seasons
            const InfoHeader(
              text: 'Seasons',
              dialogContent:
                  'Enable seasons to group events. Add seasons (max 16 chars) and pick the active one.',
            ),
            const VerticalGap.tiny(),
            // A Material rather than a decorated Container, so the tile's ink
            // is not hidden by a coloured box.
            Material(
              color: context.appColors.surface,
              shape: _fieldShape(context),
              clipBehavior: Clip.antiAlias,
              child: SwitchListTile.adaptive(
                contentPadding: const EdgeInsets.symmetric(horizontal: 16),
                value: seasonsEnabled,
                activeTrackColor: context.appColors.secondary,
                onChanged: (v) {
                  setState(() {
                    seasonsEnabled = v;
                    if (!seasonsEnabled) {
                      seasonError = '';
                    } else if (seasons.isNotEmpty) {
                      activeSeasonId ??= seasons.first.id;
                    }
                  });
                },
                title: AppText.body(
                  seasonsEnabled ? 'Seasons on' : 'Seasons off',
                ),
                subtitle: AppText.bodySmall(
                  'Tag events to seasons and mark one active.',
                  color: context.appColors.textMuted,
                ),
              ),
            ),
            if (seasonsEnabled) ...[
              const VerticalGap.small(),
              FullWidthToggleButtons<SeasonMode>(
                values: SeasonMode.values,
                selected: seasonMode,
                labelOf: (SeasonMode mode) => mode.label,
                onChanged: (SeasonMode next) =>
                    setState(() => seasonMode = next),
              ),
              const VerticalGap.tiny(),
              AppText.bodySmall(
                seasonMode.example,
                color: context.appColors.textMuted,
              ),
              const VerticalGap.small(),
              if (seasonMode.isAuto) ...[
                _autoAssignButton(context, leagueProvider),
                const VerticalGap.small(),
              ],
              // The seasons themselves sit in an expandable, closed by
              // default, to keep this form short.
              Material(
                color: context.appColors.surface,
                shape: _fieldShape(context),
                clipBehavior: Clip.antiAlias,
                child: ExpansionTile(
                  shape: const Border(),
                  collapsedShape: const Border(),
                  tilePadding: const EdgeInsets.symmetric(horizontal: 16),
                  childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                  expandedCrossAxisAlignment: CrossAxisAlignment.start,
                  title: AppText.body(
                    'Seasons (${seasons.length})',
                    fontWeight: FontWeight.bold,
                  ),
                  subtitle: _activeSeasonTitle == null
                      ? null
                      : AppText.bodySmall(
                          'Active: $_activeSeasonTitle',
                          color: context.appColors.textMuted,
                        ),
                  children: [
                    if (!seasonMode.isAuto) ...[
                      TextFormField(
                        controller: seasonTitleController,
                        maxLength: 16,
                        decoration: const InputDecoration(
                          labelText: 'Season title (max 16 chars)',
                        ),
                      ),
                      if (seasonError.isNotEmpty)
                        Text(
                          seasonError,
                          style: context.appText.bodySmall.copyWith(
                            color: context.appColors.error,
                          ),
                        ),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: AppButton.text(
                          icon: Icons.add,
                          label: 'Add season',
                          onPressed: _addSeason,
                        ),
                      ),
                    ],
                    if (seasons.isNotEmpty)
                      RadioGroup<String>(
                        groupValue: activeSeasonId,
                        onChanged: (val) =>
                            setState(() => activeSeasonId = val),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            AppText.bodySmall(
                              'Seasons',
                              fontWeight: FontWeight.bold,
                            ),
                            const VerticalGap.tiny(),
                            ...seasons.map((s) {
                              final isActive = activeSeasonId == s.id;
                              return Container(
                                margin: const EdgeInsets.only(bottom: 8),
                                padding: const EdgeInsets.only(left: 4),
                                decoration: BoxDecoration(
                                  color: context.appColors.surface,
                                  border: Border.all(
                                    color: isActive
                                        ? context.appColors.secondary
                                        : context.appColors.textPrimary
                                              .withValues(alpha: 0.2),
                                  ),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: InkWell(
                                        onTap: () => setState(
                                          () => activeSeasonId = s.id,
                                        ),
                                        child: Row(
                                          children: [
                                            Radio<String>(value: s.id),
                                            AppText.body(s.title),
                                          ],
                                        ),
                                      ),
                                    ),
                                    IconButton(
                                      onPressed: () => _removeSeason(s.id),
                                      icon: Icon(
                                        Icons.delete,
                                        color: context.appColors.textMuted,
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            }),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ],
            // After the seasons block whether it is open or not, so the
            // next header never sits right against it.
            const VerticalGap.small(),

            // CONTACT EMAIL
            const InfoHeader(
              text: 'Contact Email',
              dialogContent:
                  'A contact email for players to get in touch with you regarding the league.',
            ),
            const VerticalGap.tiny(),
            TextFormField(
              keyboardType: TextInputType.emailAddress,
              controller: contactController,
              validator: (value) {
                if (value == null || value.trim().isEmpty) {
                  return null;
                }
                // basic validation
                final String email = value.trim();
                final int at = email.indexOf('@');
                final bool valid =
                    at > 0 &&
                    at == email.lastIndexOf('@') &&
                    at < email.length - 3 &&
                    email.substring(at + 1).contains('.');
                if (!valid) {
                  return 'Please enter a valid email';
                }
                return null;
              },
            ),
            const VerticalGap.small(),

            // LOCATION
            const InfoHeader(
              text: 'Location',
              dialogContent:
                  'Where is your league based? Select a country or leave blank.',
            ),
            const VerticalGap.tiny(),
            DropdownButtonFormField<String>(
              initialValue: selectedCountry.isEmpty ? null : selectedCountry,
              hint: AppText.body(
                'Select a country (optional)',
                context: context,
              ),
              items: countryFlagEmojis.keys.map((countryName) {
                return DropdownMenuItem<String>(
                  value: countryName,
                  child: Text('${getCountryFlag(countryName)} $countryName'),
                );
              }).toList(),
              onChanged: (value) {
                setState(() => selectedCountry = value ?? '');
              },
            ),
            const VerticalGap.small(),

            // LOGO - Replace with LeagueLogoPicker
            const InfoHeader(
              text: 'Logo',
              dialogContent:
                  'Upload a logo for your league.\nThis will be displayed on the league page.',
            ),
            const VerticalGap.tiny(),
            LeagueLogoPicker(
              currentImagePath: league.imagePath,
              onImagePicked: (pickedFile) {
                setState(() {
                  _pickedImageFile = pickedFile;
                });
              },
            ),
            const VerticalGap.large(),

            // SAVE CHANGES BUTTON
            SizedBox(
              width: double.infinity,
              child: AppButton.primary(
                label: 'Save Changes',
                onPressed:
                    (() async {
                          if (_formKey.currentState?.validate() ?? false) {
                            showLoadingDialog(
                              context: context,
                              title: 'Saving Changes',
                              spinnerColor: context.appColors.success,
                            );
                            await leagueProvider.updateLeagueFields(
                              title: leagueTitleController.text,
                              pin: pinController.text,
                              usePin: usePin,
                              validRoundsShare: validRoundsShare,
                              pointsSystem: pointsSystem,
                              contactEmail: contactController.text,
                              location: selectedCountry,
                              seasonsEnabled: seasonsEnabled,
                              seasons: seasonsEnabled ? seasons : [],
                              activeSeasonId: seasonsEnabled
                                  ? activeSeasonId
                                  : null,
                              seasonMode: seasonsEnabled
                                  ? seasonMode
                                  : SeasonMode.manual,
                            );
                            if (_pickedImageFile != null) {
                              try {
                                if (context.mounted) {
                                  await context
                                      .read<LeaguesProvider>()
                                      .uploadLeagueLogo(
                                        league.id!,
                                        _pickedImageFile!,
                                      );
                                }
                              } catch (e) {
                                debugPrint(
                                  'Error uploading new league logo: $e',
                                );
                              }
                            }
                            await leagueProvider.refreshLeagueData(false);
                            if (context.mounted) {
                              await context
                                  .read<LeaguesProvider>()
                                  .initLeagues();
                            }
                            if (context.mounted) {
                              Navigator.of(context).pop();
                              Navigator.of(context).pop();
                              showSuccessSnackbar(
                                'League Updated',
                                'Your league was successfully updated',
                                context,
                              );
                            }
                          }
                        })
                        as void Function()?,
                icon: Icons.check,
                isLoading: false,
              ),
            ),

            const VerticalGap.xLarge(),

            // ADMINS
            EditLeagueAdmins(admins: admins),
            const VerticalGap.large(),
          ],
        ),
      ),
    );
  }

  Widget buildActionButtons(
    BuildContext context,
    ActiveLeagueProvider leagueProvider,
  ) {
    // Same side inset as the form above, so the edges line up.
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Divider(color: context.appColors.textPrimary.withValues(alpha: 0.2)),
          const VerticalGap.medium(),
          Row(
            children: [
              Icon(Icons.warning_amber_rounded, color: context.appColors.error),
              const HorizontalGap.tiny(),
              AppText.body(
                'Danger zone',
                fontWeight: FontWeight.bold,
                color: context.appColors.error,
              ),
            ],
          ),
          const VerticalGap.tiny(),
          AppText.bodySmall(
            'Moving events puts every event of this league into another league '
            'you run, then deletes this one. Deleting removes the league and '
            'all its data for good.',
            color: context.appColors.textMuted,
          ),
          const VerticalGap.medium(),
          Row(
            children: [
              Expanded(
                child: AppButton.outlined(
                  label: 'Move events',
                  onPressed: () => showTransferEventsSheet(context),
                ),
              ),
              const HorizontalGap.small(),
              Expanded(
                child: AppButton.destructive(
                  label: 'Delete league',
                  onPressed: () => confirmDeleteLeague(context),
                ),
              ),
            ],
          ),
          const VerticalGap.large(),
        ],
      ),
    );
  }

  void confirmDeleteLeague(BuildContext screenContext) {
    showDialog(
      context: screenContext,
      builder: (ctx) => AlertDialog(
        title: AppText.body('Delete League', context: context),
        content: AppText.body(
          'By confirming, you will delete the entire league and all its data.\nThis action cannot be undone.',
          context: context,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: AppText.body('Cancel', fontWeight: FontWeight.bold),
          ),
          Consumer<ActiveLeagueProvider>(
            builder: (context, leagueProvider, child) {
              return TextButton(
                style: TextButton.styleFrom(
                  backgroundColor: context.appColors.error,
                ),
                onPressed: () async {
                  // The builder's context belongs to the alert dialog, which
                  // is gone once popped. The navigator and messenger are
                  // taken from the screen's context before anything is
                  // awaited, so the loading dialog can always be closed.
                  final NavigatorState navigator = Navigator.of(screenContext);
                  Navigator.of(ctx).pop(); // close alert dialog

                  showLoadingDialog(
                    context: screenContext,
                    title: 'Deleting League',
                    spinnerColor: context.appColors.error,
                  );

                  final bool deleted = await leagueProvider.deleteLeague();

                  navigator.pop(); // close loading dialog

                  if (!deleted) {
                    if (screenContext.mounted) {
                      showErrorSnackbar(
                        'Could not delete league',
                        'Check your connection and try again',
                        screenContext,
                      );
                    }
                    return;
                  }

                  navigator.pop(); // close bottom sheet
                  navigator.pop(); // close edit league bottom sheet
                  navigator.pop(); // close the League widget
                  WidgetsBinding.instance.addPostFrameCallback(
                    (_) => leagueProvider.clearDeletedLeague(),
                  );

                  if (screenContext.mounted) {
                    showSuccessSnackbar(
                      'League Deleted',
                      'The league was successfully deleted',
                      screenContext,
                    );
                  }
                },
                child: AppText.body(
                  'Delete league',
                  fontWeight: FontWeight.bold,
                  color: context.appColors.onSecondary,
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}
