import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/providers/league/leagues_provider.dart';
import 'package:dgputt/screens/league/views/leagues/components/active_leagues.dart';
import 'package:dgputt/screens/league/views/leagues/components/all_leagues.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

class FindLeagueScreen extends StatefulWidget {
  const FindLeagueScreen({super.key});

  @override
  State<FindLeagueScreen> createState() => _FindLeagueScreenState();
}

class _FindLeagueScreenState extends State<FindLeagueScreen> {
  late final TextEditingController _searchController;
  final FocusNode _searchFocusNode = FocusNode();
  late final LeaguesProvider _provider;

  @override
  void initState() {
    super.initState();
    // Held for dispose(): the context can no longer look up ancestors once
    // this element is deactivated.
    _provider = context.read<LeaguesProvider>();
    _searchController = TextEditingController(text: _provider.searchTerm);
    _searchController.addListener(() {
      _provider.setSearchTerm(_searchController.text);
    });
  }

  @override
  void dispose() {
    // Defer notifyListeners() until after the frame so we don't call it
    // while the framework is still tearing down the widget tree.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _provider.setSearchTerm('');
    });
    _searchController.dispose();
    _searchFocusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<LeaguesProvider>();
    final dimensions = context.appDimensions;
    final pagePadding = dimensions.paddingPage;

    return Scaffold(
      appBar: AppBar(
        title: AppText.heading2('Find League'),
        actions: [
          IconButton(
            onPressed: () => provider.initLeagues(),
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: ListView(
        padding: pagePadding,
        children: [
          TextField(
            controller: _searchController,
            focusNode: _searchFocusNode,
            decoration: const InputDecoration(
              labelText: 'Search leagues',
              prefixIcon: Icon(Icons.search),
            ),
          ),
          const VerticalGap.medium(),
          const ActiveLeagues(),
          const VerticalGap.small(),
          const AllLeagues(),
          const VerticalGap.small(),
        ],
      ),
    );
  }
}
