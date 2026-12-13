import 'dart:io';

import 'package:dgputt/components/error_snackbar.dart';
import 'package:dgputt/components/info_header.dart';
import 'package:dgputt/components/loading_dialog.dart';
import 'package:dgputt/components/success_snackbar.dart';
import 'package:dgputt/components/points_system_picker.dart';
import 'package:dgputt/models/league_models.dart';
import 'package:dgputt/models/points_system.dart';
import 'package:dgputt/providers/league/active_league/active_league_provider.dart';
import 'package:dgputt/providers/league/leagues_provider.dart';
import 'package:dgputt/screens/league/views/league/league.dart';
import 'package:dgputt/services/countries/countries.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/app_button.dart';

class CreateLeagueForm extends StatefulWidget {
  const CreateLeagueForm({super.key});

  @override
  State<CreateLeagueForm> createState() => _CreateLeagueFormState();
}

class _CreateLeagueFormState extends State<CreateLeagueForm> {
  static const Map<String, String> _countryCodeToName = {
    '': '',
    'GLOBAL': 'Global',
    'US': 'United States',
    'USA': 'United States',
    'NO': 'Norway',
    'SE': 'Sweden',
    'CA': 'Canada',
    'FI': 'Finland',
    'DE': 'Germany',
    'AO': 'Angola',
    'AR': 'Argentina',
    'AU': 'Australia',
    'AT': 'Austria',
    'BE': 'Belgium',
    'BR': 'Brazil',
    'BG': 'Bulgaria',
    'CN': 'China',
    'CO': 'Colombia',
    'CD': 'Congo - Kinshasa',
    'CR': 'Costa Rica',
    'CY': 'Cyprus',
    'CZ': 'Czechia',
    'DK': 'Denmark',
    'DO': 'Dominican Republic',
    'EE': 'Estonia',
    'FR': 'France',
    'GR': 'Greece',
    'HK': 'Hong Kong',
    'HU': 'Hungary',
    'IS': 'Iceland',
    'IN': 'India',
    'ID': 'Indonesia',
    'IQ': 'Iraq',
    'IE': 'Ireland',
    'IL': 'Israel',
    'IT': 'Italy',
    'JP': 'Japan',
    'KZ': 'Kazakhstan',
    'KE': 'Kenya',
    'XK': 'Kosovo',
    'LV': 'Latvia',
    'LT': 'Lithuania',
    'LU': 'Luxembourg',
    'MY': 'Malaysia',
    'MX': 'Mexico',
    'NL': 'Netherlands',
    'NZ': 'New Zealand',
    'PK': 'Pakistan',
    'PL': 'Poland',
    'RU': 'Russia',
    'SG': 'Singapore',
    'SI': 'Slovenia',
    'ZA': 'South Africa',
    'KR': 'South Korea',
    'ES': 'Spain',
    'CH': 'Switzerland',
    'SY': 'Syria',
    'TW': 'Taiwan',
    'TH': 'Thailand',
    'TR': 'Türkiye',
    'VI': 'U.S. Virgin Islands',
    'UA': 'Ukraine',
  };

  /// Controllers that hold form input values
  final TextEditingController titleController = TextEditingController();

  /// Stepper-specific
  int currentStep = 0;

  /// We store errors separately to display them near the input fields
  String titleError = '';

  /// For location, default to 'Global' or any key from [countryFlagEmojis].
  /// The user can choose a location or leave it as 'Global'.
  String selectedCountry = '';

  final String uid = FirebaseAuth.instance.currentUser!.uid;

  PointsSystem pointsSystem = PointsSystem.standard;

  File? pickedImageFile; // or XFile if you’re on web

  // We’ll use an ImagePicker instance:
  final ImagePicker _picker = ImagePicker();

  @override
  void initState() {
    super.initState();
    _setDefaultCountryFromLocale();
  }

  bool formValidated() {
    return titleController.text.isNotEmpty;
  }

  void _setDefaultCountryFromLocale() {
    final Locale deviceLocale =
        WidgetsBinding.instance.platformDispatcher.locale;
    final String? codeFromLocale = deviceLocale.countryCode;
    String code = (codeFromLocale?.trim().toUpperCase() ?? '');
    if (code.isEmpty) {
      code = _extractCountryCode(Platform.localeName);
    }
    final String? defaultCountry = _countryCodeToName[code];
    if (defaultCountry != null && defaultCountry.isNotEmpty) {
      selectedCountry = defaultCountry;
    }
  }

  String _extractCountryCode(String localeString) {
    if (localeString.isEmpty) return '';
    final parts = localeString.replaceAll('-', '_').split('_');
    if (parts.length < 2) return '';
    return parts.last.toUpperCase();
  }

  Future<void> createLeague(BuildContext context) async {
    final leaguesProvider = Provider.of<LeaguesProvider>(
      context,
      listen: false,
    );
    final activeLeagueProvider = Provider.of<ActiveLeagueProvider>(
      context,
      listen: false,
    );

    LeagueInstance newLeague = LeagueInstance(
      title: titleController.text,
      pin: '',
      location: selectedCountry,
      contactEmail: '',
      admins: [uid],
      events: [],
      seasonsEnabled: false,
      seasons: [],
      activeSeasonId: null,
      usePin: false,
      pointsSystem: pointsSystem,
    );

    showLoadingDialog(
      context: context,
      title: 'Creating league',
      spinnerColor: context.appColors.success,
    );

    // 1) Create league and get ID
    String newLeagueId = await leaguesProvider.createAndAddLeague(newLeague);

    newLeague.id = newLeagueId;

    // 2) (Optional) Upload logo if user selected one
    if (pickedImageFile != null) {
      try {
        await leaguesProvider.uploadLeagueLogo(newLeagueId, pickedImageFile!);
      } catch (e) {
        // Optionally show a warning or do error handling
        debugPrint('Error uploading logo: $e');
      }
    }

    // 3) Set as active league
    activeLeagueProvider.setActiveLeague(newLeague);

    // 4) Clear controllers
    titleController.clear();

    // 5) Dismiss the loading dialog
    if (!context.mounted) return;
    Navigator.of(context).pop();
    Navigator.of(context).pop();

    if (context.mounted) {
      // 6) Show success
      showSuccessSnackbar(
        'Success!',
        '"${newLeague.title}" has been created.',
        context,
      );
    }

    // 7) Navigate away if desired
    if (context.mounted) {
      Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const League()),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<LeaguesProvider>(
      builder: (context, leagueProvider, _) {
        return leagueProvider.isLoading
            ? SizedBox(
                width: double.infinity,
                child: AppButton.primary(
                  label: '',
                  onPressed: null,
                  isLoading: true,
                ),
              )
            : buildStepper(context);
      },
    );
  }

  @override
  void dispose() {
    titleController.dispose();
    super.dispose();
  }

  Widget buildStepper(BuildContext context) {
    final steps = _buildSteps(context);
    final isLast = currentStep == steps.length - 1;

    return Stepper(
      physics: const NeverScrollableScrollPhysics(),
      connectorColor: WidgetStatePropertyAll(
        context.appColors.secondary.withValues(alpha: 0.5),
      ),
      type: StepperType.vertical,
      currentStep: currentStep,
      onStepTapped: (step) => setState(() => currentStep = step),
      onStepCancel: () {
        setState(() {
          currentStep = currentStep == 0 ? 0 : currentStep - 1;
        });
      },
      onStepContinue: () => handleStepContinue(context),
      controlsBuilder: (context, details) {
        return Row(
          children: [
            AppButton.primary(
              onPressed: () {
                if (isLast) {
                  if (formValidated()) {
                    createLeague(context);
                  } else {
                    showErrorSnackbar(
                      'Missing fields',
                      'Please fill in all required fields correctly.',
                      context,
                    );
                  }
                } else {
                  handleStepContinue(context);
                }
              },
              label: isLast ? 'Create League' : 'Continue',
            ),
            if (currentStep != 0)
              AppButton.text(onPressed: details.onStepCancel, label: 'Back'),
          ],
        );
      },
      steps: steps,
    );
  }

  List<Step> _buildSteps(BuildContext context) {
    return [
      /// Step 1: Title
      Step(
        title: const InfoHeader(
          text: 'Name',
          dialogContent:
              'The title of the Competition.\nThis is visible to everyone.\nPlease keep it appropriate.\nMax 20 characters.',
        ),
        subtitle: AppText.body(
          'What do you want to name your league?',
          context: context,
        ),
        isActive: currentStep >= 0,
        content: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const VerticalGap.tiny(),
            TextFormField(
              maxLength: 20,
              keyboardType: TextInputType.text,
              controller: titleController,
              decoration: const InputDecoration(labelText: 'League Name*'),
            ),
            if (titleError.isNotEmpty)
              Text(
                titleError,
                style: context.appText.bodySmall.copyWith(
                  color: context.appColors.error,
                ),
              ),
          ],
        ),
      ),

      /// Step 2: Location (Optional)
      Step(
        title: AppText.body('Location', fontWeight: FontWeight.bold),
        subtitle: AppText.body(
          'Where will the competition be located? (Optional)',
          context: context,
        ),
        isActive: currentStep >= 1,
        content: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const VerticalGap.tiny(),
            DropdownButtonFormField<String>(
              initialValue: selectedCountry.isEmpty ? null : selectedCountry,
              decoration: const InputDecoration(labelText: 'Country'),
              items: countryFlagEmojis.keys.map((countryName) {
                return DropdownMenuItem<String>(
                  value: countryName,
                  child: Text('${getCountryFlag(countryName)} $countryName'),
                );
              }).toList(),
              onChanged: (String? value) {
                if (value != null) {
                  setState(() => selectedCountry = value);
                }
              },
            ),
            const VerticalGap.small(),
          ],
        ),
      ),

      /// Step 3: Logo (Optional)
      Step(
        title: AppText.body('Logo', fontWeight: FontWeight.bold),
        subtitle: AppText.body(
          'Upload a custom logo for your competition. (Optional)',
          context: context,
        ),
        isActive: currentStep >= 2,
        content: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AppText.bodySmall(
              'Be respectful! If your logo gets reported it may result in deletion without notice.',
              fontWeight: FontWeight.bold,
            ),
            const VerticalGap.small(),
            // Show a preview if we have one
            if (pickedImageFile != null)
              ClipRRect(
                borderRadius: BorderRadius.circular(50),
                child: Image.file(
                  pickedImageFile!,
                  width: 69,
                  height: 69,
                  fit: BoxFit.cover,
                  errorBuilder: (context, error, stackTrace) {
                    return const Icon(Icons.error);
                  },
                ),
              ),

            Row(
              children: [
                TextButton.icon(
                  style: TextButton.styleFrom(
                    backgroundColor: context.appColors.secondary.withValues(
                      alpha: 0.2,
                    ),
                  ),
                  icon: Icon(Icons.image, color: context.appColors.secondary),
                  label: AppText.bodySmall(
                    'Pick from Gallery',
                    fontWeight: FontWeight.bold,
                  ),
                  onPressed: () async {
                    final XFile? pickedFile = await _picker.pickImage(
                      source: ImageSource.gallery,
                    );
                    if (pickedFile != null) {
                      setState(() {
                        pickedImageFile = File(pickedFile.path);
                      });
                    }
                  },
                ),
              ],
            ),
            const VerticalGap.small(),
          ],
        ),
      ),

      /// Step 4: Points system
      Step(
        title: AppText.body('Points', fontWeight: FontWeight.bold),
        subtitle: AppText.body(
          'How do events award standings points?',
          context: context,
        ),
        isActive: currentStep >= 3,
        content: PointsSystemPicker(
          value: pointsSystem,
          showHeader: false,
          onChanged: (PointsSystem next) => setState(() => pointsSystem = next),
        ),
      ),

      /// Step 5: Preview & Finish
      Step(
        title: AppText.body('Review', fontWeight: FontWeight.bold),
        subtitle: AppText.body('Double-check your details!', context: context),
        isActive: currentStep >= 4,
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
                      Row(
                        children: [
                          if (pickedImageFile != null)
                            Padding(
                              padding: const EdgeInsets.only(right: 4.0),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(50),
                                child: Image.file(
                                  pickedImageFile!,
                                  width: 30,
                                  height: 30,
                                  fit: BoxFit.cover,
                                  errorBuilder: (context, error, stackTrace) {
                                    return const Icon(Icons.error);
                                  },
                                ),
                              ),
                            ),
                          AppText.body(
                            titleController.text,
                            fontWeight: FontWeight.bold,
                          ),
                        ],
                      ),
                      const VerticalGap.small(),
                      AppText.bodySmall(
                        'Location: ${selectedCountry.isEmpty ? 'No Location' : getCountryFlag(selectedCountry) + selectedCountry}',
                      ),
                      AppText.bodySmall('Points: ${pointsSystem.summary}'),
                    ],
                  ),
                ),
              ),
            ),
            const VerticalGap.small(),
          ],
        ),
      ),
    ];
  }

  void handleStepContinue(BuildContext context) {
    if (currentStep == 0) {
      // Validate Title
      if (titleController.text.isEmpty) {
        setState(() => titleError = 'Please enter a title');
        return;
      } else {
        setState(() => titleError = '');
      }
      setState(() => currentStep += 1);
    } else {
      // rest of the fields are optional, so no validation needed
      setState(() => currentStep += 1);
    }
    // If currentStep == last, it's handled by the "Create League" button
  }
}
