import 'dart:async';

import 'package:cloud_functions/cloud_functions.dart';
import 'package:dgputt/providers/league/active_league/active_league_provider.dart';
import 'package:dgputt/screens/league/views/league/components/edit_league/components/admins/edit_league_admin_user_list_tile.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';

class AddAdminSheet extends StatefulWidget {
  const AddAdminSheet({super.key});

  @override
  State<AddAdminSheet> createState() => _AddAdminSheetState();
}

class _AddAdminSheetState extends State<AddAdminSheet> {
  String searchWord = '';
  Timer? _debounce;

  /// Controllers
  final TextEditingController searchController = TextEditingController();

  Future<List<dynamic>> searchUsers(String searchTerm) async {
    if (searchTerm.length < 3) {
      return [];
    }

    HttpsCallable callable = FirebaseFunctions.instance.httpsCallable(
      'searchUsers',
    );
    final results = await callable.call({'searchTerm': searchTerm});
    List users = results.data['users'];
    return List.from(users);
  }

  bool isAlreadyAdded(String id) {
    final provider = Provider.of<ActiveLeagueProvider>(context, listen: false);
    if (provider.activeLeague!.admins!.isEmpty) {
      return false;
    }
    final addedPlayerIds = provider.activeLeague!.admins!;

    return addedPlayerIds.any(
      (addedId) => addedId.toLowerCase() == id.toLowerCase(),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      color: context.appColors.background,
      child: Column(
        children: [
          const VerticalGap.small(),
          TextField(
            controller: searchController,
            decoration: InputDecoration(
              fillColor: context.appColors.surface,
              filled: true,
              labelText: 'Search for displayName or email',
              prefixIcon: const Icon(Icons.search),
            ),
            onChanged: (String val) {
              if (_debounce?.isActive ?? false) _debounce!.cancel();
              _debounce = Timer(const Duration(milliseconds: 500), () {
                setState(() => searchWord = val);
              });
            },
          ),
          const VerticalGap.medium(),
          FutureBuilder<List<dynamic>>(
            future: searchUsers(searchWord),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(child: Text('Searching...'));
              }
              if (snapshot.hasData && (snapshot.data!.isNotEmpty)) {
                List users = snapshot.data!;
                return ListView.builder(
                  physics: const NeverScrollableScrollPhysics(),
                  shrinkWrap: true,
                  itemCount: users.length,
                  itemBuilder: (context, index) {
                    return EditLeagueAdminUserListTile(user: users[index]);
                  },
                );
              } else if (snapshot.hasData &&
                  (snapshot.data!.isEmpty) &&
                  searchWord.isNotEmpty) {
                return const Center(child: Text('No users found.'));
              } else if (snapshot.hasError) {
                return Center(
                  child: Text(
                    'An error occurred while searching.\n${snapshot.error}',
                  ),
                );
              }
              return Container();
            },
          ),
        ],
      ),
    );
  }
}
