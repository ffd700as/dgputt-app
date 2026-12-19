import 'package:dgputt/providers/setting_provider.dart';
import 'package:dgputt/screens/admin/global_stats/views/global_rounds.dart';
import 'package:dgputt/screens/admin/global_stats/views/global_totals.dart';
import 'package:dgputt/services/data/db_service.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:dgputt/utils/string_extensions.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/app_text.dart';

class GlobalNumbers extends StatefulWidget {
  const GlobalNumbers({super.key});

  @override
  State<GlobalNumbers> createState() => _GlobalNumbers();
}

class _GlobalNumbers extends State<GlobalNumbers> {
  late DbService dbService;
  late String isoDateYesterday;

  dynamic globalData;
  dynamic lastDaysRounds;

  DateTime yesterday = DateTime.now().subtract(const Duration(days: 1));
  Future<void>? loadDataFuture;
  List<String?> dst = [];
  bool isLoading = false;
  int tabIndex = 0;

  @override
  void initState() {
    super.initState();

    DateTime yesterday = DateTime.now().subtract(const Duration(days: 1));
    isoDateYesterday = yesterday.toIso8601String();
    dbService = DbService();
    loadDataFuture = _loadData();
  }

  @override
  void didChangeDependencies() {
    SettingsProvider settingsProvider = Provider.of<SettingsProvider>(context);
    dst = settingsProvider.dst;
    super.didChangeDependencies();
  }

  Future<void> _loadData() async {
    setState(() {
      isLoading = true;
    });
    DatabaseEvent globalDataDbEvent = await dbService.fetchGlobalData();
    DatabaseEvent lastDaysRoundsDbEvent = await dbService.fetchLastDaysRounds(
      isoDateYesterday,
    );

    setState(() {
      globalData = globalDataDbEvent.snapshot.value;
      lastDaysRounds = lastDaysRoundsDbEvent.snapshot.value;
      isLoading = false;
    });
  }

  final List<String> _views = [
    'totalar',
    'rundar',
    'spel',
    'brukarar',
    'merke',
  ];

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<void>(
      future: loadDataFuture,
      builder: (BuildContext context, AsyncSnapshot snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting || isLoading) {
          return Scaffold(
            backgroundColor: context.appColors.background,
            body: const Center(child: CircularProgressIndicator.adaptive()),
          );
        }
        return DefaultTabController(
          length: 5,
          initialIndex: 0,
          child: Scaffold(
            appBar: AppBar(toolbarHeight: 40),
            bottomNavigationBar: TabBar(
              onTap: (i) {
                setState(() {
                  tabIndex = i;
                });
              },
              padding: const EdgeInsets.only(bottom: 24),
              indicatorColor: context.appColors.secondary,
              indicatorSize: TabBarIndicatorSize.label,
              indicatorWeight: 4,
              labelColor: context.appColors.secondary,
              labelStyle: context.appText.bodySmall.copyWith(
                fontWeight: FontWeight.bold,
              ),
              unselectedLabelColor: context.appColors.textPrimary.withValues(
                alpha: 0.69,
              ),
              unselectedLabelStyle: context.appText.bodySmall,
              tabs: List.generate(
                5,
                (index) => Tab(text: _views[index].capitalize),
              ),
            ),
            body: SafeArea(
              child: TabBarView(
                children: [
                  GlobalTotals(
                    key: UniqueKey(),
                    dst: dst,
                    globalData: globalData,
                  ),
                  GlobalRounds(
                    key: UniqueKey(),
                    lastDaysRounds: lastDaysRounds,
                  ),
                  AppText.body('Spel', context: context),
                  AppText.body('Brukarar', context: context),
                  AppText.body('Merke', context: context),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
