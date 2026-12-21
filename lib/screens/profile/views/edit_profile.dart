import 'package:dgputt/providers/profile_provider.dart';
import 'package:dgputt/screens/more/components/list_header.dart';
import 'package:dgputt/screens/more/components/more_tile.dart';
import 'package:dgputt/screens/profile/components/pdga_link.dart';
import 'package:dgputt/services/auth/auth_service.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
// import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:dgputt/services/countries/countries.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';

class EditProfile extends StatefulWidget {
  const EditProfile({super.key});

  @override
  State<EditProfile> createState() => _EditProfileState();
}

class _EditProfileState extends State<EditProfile> {
  bool isLoading = false;
  bool isLoading2 = false;

  TextEditingController displayNameController = TextEditingController();

  String newDisplayName = '';

  String? selectedCountry;
  bool isSavingCountry = false;

  dynamic updateDisplayName() async {
    FocusScope.of(context).unfocus();
    final ProfileProvider profile = context.read<ProfileProvider>();
    setState(() {
      isLoading = true;
    });
    await Provider.of<AuthService>(
      context,
      listen: false,
    ).changeDisplayName(newDisplayName, context);
    // The profile page behind this one shows its own copy of the name.
    await profile.fetchProfileData();
    if (!mounted) return;
    displayNameController.clear();
    setState(() {
      isLoading = false;
      newDisplayName = '';
    });
  }

  @override
  void initState() {
    super.initState();
    final uid = FirebaseAuth.instance.currentUser!.uid;
    // Load the country from Realtime Database
    FirebaseDatabase.instance.ref('_users/$uid/country').once().then((
      DatabaseEvent event,
    ) {
      final country = event.snapshot.value;
      if (country != null && country is String) {
        setState(() {
          selectedCountry = country;
        });
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: AppText.heading2('Edit Profile')),
      body: Padding(
        padding: const EdgeInsets.all(8.0),
        child: ListView(
          children: [
            const ListHeader(text: 'Change Display Name'),
            Card(
              elevation: 0,
              child: Padding(
                padding: const EdgeInsets.all(8.0),
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: displayNameController,
                        maxLength: 15,
                        keyboardType: TextInputType.name,
                        decoration: InputDecoration(
                          labelText:
                              FirebaseAuth.instance.currentUser!.displayName,
                          suffixIcon: const Icon(Icons.person),
                        ),
                        onChanged: ((value) {
                          setState(() {
                            newDisplayName = value;
                          });
                        }),
                        onSubmitted: (value) {
                          newDisplayName.trim().isEmpty
                              // ignore: unnecessary_statements
                              ? null
                              : updateDisplayName();
                        },
                      ),
                    ),
                    SizedBox(
                      width: 40,
                      child: isLoading
                          ? const CircularProgressIndicator.adaptive()
                          : IconButton(
                              splashRadius: 1,
                              onPressed: newDisplayName.trim().isEmpty
                                  ? null
                                  : updateDisplayName,
                              icon: Icon(
                                Icons.check,
                                color: newDisplayName.trim().isEmpty
                                    ? Colors.grey.withValues(alpha: 0.4)
                                    : context.appColors.success,
                              ),
                            ),
                    ),
                  ],
                ),
              ),
            ),
            // Inserted Nationality section here
            const VerticalGap.medium(),
            const ListHeader(text: 'Country'),
            Card(
              elevation: 0,
              child: Padding(
                padding: const EdgeInsets.all(8.0),
                child: DropdownButtonFormField<String>(
                  initialValue: selectedCountry,
                  items: countryFlagEmojis.keys.map((countryName) {
                    return DropdownMenuItem<String>(
                      value: countryName,
                      child: Text(
                        '${getCountryFlag(countryName)} $countryName',
                      ),
                    );
                  }).toList(),
                  onChanged: (String? value) async {
                    setState(() {
                      selectedCountry = value;
                      isSavingCountry = true;
                    });
                    await Provider.of<AuthService>(
                      context,
                      listen: false,
                    ).updateCountry(value!, context);
                    setState(() {
                      isSavingCountry = false;
                    });
                  },
                ),
              ),
            ),
            if (isSavingCountry)
              const Center(child: CircularProgressIndicator.adaptive()),
            const VerticalGap.small(),
            const ListHeader(text: 'PDGA info'),
            MoreTile(
              leading: Icon(
                Icons.person,
                size: 20,
                color: context.appColors.onSecondary,
              ),
              title: 'PDGA',
              trailing: Icons.adaptive.arrow_forward,
              press: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const PdgaLink()),
                );
              },
              color: context.appColors.secondary,
            ),
          ],
        ),
      ),
    );
  }
}
