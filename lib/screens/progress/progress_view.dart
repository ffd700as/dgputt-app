import 'package:dgputt/components/bottomsheet_scrollcontrolled.dart';
import 'package:dgputt/providers/progress_provider.dart';
import 'package:dgputt/screens/more/components/list_header.dart';
import 'package:dgputt/screens/progress/components/no_data_messages.dart';
import 'package:dgputt/screens/progress/views/games.dart';
import 'package:dgputt/screens/progress/views/goals.dart';
import 'package:dgputt/screens/progress/views/totals.dart';
import 'package:dgputt/screens/progress/views/round.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:dgputt/services/data/db_service.dart';
import 'package:flutter/foundation.dart';
import 'package:dgputt/utils/string_extensions.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/app_button.dart';

class ProgressView extends StatefulWidget {
  const ProgressView({super.key});

  @override
  State<ProgressView> createState() => _ProgressViewState();
}

class _ProgressViewState extends State<ProgressView> {
  late String uid;
  late DbService dbService;
  late String? totalsDefaultView;
  late String? progressDefaultView;
  late String? gamesDefaultGame;
  int tabIndex = 0;

  @override
  void initState() {
    super.initState();
    dbService = DbService();
    uid = FirebaseAuth.instance.currentUser!.uid;
    // Trigger the initial fetch of progress data
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final provider = Provider.of<ProgressProvider>(context, listen: false);
      provider.fetchProgressData();
    });
  }

  @override
  void didChangeDependencies() {
    ProgressProvider progressProvider = Provider.of<ProgressProvider>(context);
    totalsDefaultView = progressProvider.totalsDefaultView;
    progressDefaultView = progressProvider.progressDefaultView;
    gamesDefaultGame = progressProvider.gamesDefaultGame;
    tabIndex = progressDefaultViewIndex();
    super.didChangeDependencies();
  }

  int progressDefaultViewIndex() {
    switch (progressDefaultView) {
      case 'totals':
        return 0;
      case 'games':
        return 1;
      case 'goals':
        return 2;
      case 'round':
        return 3;
      default:
        return 0;
    }
  }

  final List<String> _views = ['totals', 'games', 'goals', 'round'];

  final List<String> _totalsViews = ['graph', 'table'];

  final List<String> _games = [
    'stormputt',
    'twenty',
    'fifty',
    'jyly',
    'jylylong',
    'hundred',
    'shuffle',
    'runsjo',
    'survival',
    'froysa',
    'aim',
    'cornhole',
    'sevens',
    'streak',
  ];

  @override
  Widget build(BuildContext context) {
    final progressProvider = Provider.of<ProgressProvider>(context);
    final totalUserData = progressProvider.totalUserData;
    // final allRounds = progressProvider.allRounds;
    // final jylyList = progressProvider.jylyList;
    final isLoading = progressProvider.loading;
    final error = progressProvider.error;

    if (isLoading) {
      return Scaffold(
        backgroundColor: context.appColors.background,
        body: const Center(child: CircularProgressIndicator.adaptive()),
      );
    }
    if (error != null) {
      return Center(child: Text('Oops! Something happened...\n$error'));
    }
    if (totalUserData == null) {
      return Scaffold(
        backgroundColor: context.appColors.background,
        body: const Center(child: NoPuttingYetMessage()),
      );
    }
    return DefaultTabController(
      length: 4,
      initialIndex: tabIndex,
      child: Scaffold(
        appBar: AppBar(
          leading: IconButton(
            tooltip: 'Restart Progress',
            onPressed: () {
              final provider = Provider.of<ProgressProvider>(
                context,
                listen: false,
              );
              provider.fetchProgressData();
            },
            icon: const Icon(Icons.refresh),
          ),
          actions: [
            IconButton(
              onPressed: viewSettingsSheet,
              icon: const Icon(Icons.settings),
            ),
          ],
        ),
        bottomNavigationBar: TabBar(
          onTap: (i) {
            setState(() {
              tabIndex = i;
              if (kDebugMode) {
                print(tabIndex);
              }
            });
          },
          indicatorColor: context.appColors.secondary,
          indicatorSize: TabBarIndicatorSize.label,
          indicatorWeight: 4,
          overlayColor: WidgetStatePropertyAll(context.appColors.surfaceMuted),
          labelColor: context.appColors.secondary,
          labelStyle: context.appText.bodySmall.copyWith(
            fontWeight: FontWeight.bold,
          ),
          unselectedLabelColor: context.appColors.textPrimary.withValues(
            alpha: 0.69,
          ),
          unselectedLabelStyle: context.appText.bodySmall,
          tabs: List.generate(
            4,
            (index) => Tab(text: _views[index].capitalize),
          ),
        ),
        body: const SafeArea(
          child: TabBarView(children: [Totals(), Games(), Goals(), Round()]),
        ),
      ),
    );
  }

  viewSettingsSheet() {
    ProgressProvider progressProvider = Provider.of<ProgressProvider>(
      context,
      listen: false,
    );
    return bottomSheetScrollcontrolled(
      context: context,
      header: 'Progress Settings',
      height: 0.9,
      content: [
        StatefulBuilder(
          builder: (context, setState) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const ListHeader(text: 'Default View'),
                Wrap(
                  children: List.generate(
                    4,
                    (index) => Padding(
                      padding: const EdgeInsets.all(8.0),
                      child: SizedBox(
                        height: 30,
                        child: ElevatedButton(
                          style: TextButton.styleFrom(
                            backgroundColor:
                                progressDefaultView == _views[index]
                                ? context.appColors.ctaPrimary
                                : context.appColors.surfaceMuted,
                          ),
                          onPressed: () {
                            progressProvider.changeProgressDefaultView(
                              _views[index],
                            );
                            setState(() => progressDefaultView = _views[index]);
                          },
                          child: AppText.bodySmall(
                            _views[index].capitalize,
                            fontWeight: FontWeight.bold,
                            color: progressDefaultView == _views[index]
                                ? context.appColors.onCtaPrimary
                                : context.appColors.textPrimary,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                const VerticalGap.small(),
                const ListHeader(text: 'Default Totals View'),
                Wrap(
                  children: List.generate(
                    2,
                    (index) => Padding(
                      padding: const EdgeInsets.all(8.0),
                      child: SizedBox(
                        height: 30,
                        child: ElevatedButton(
                          style: TextButton.styleFrom(
                            backgroundColor:
                                totalsDefaultView == _totalsViews[index]
                                ? context.appColors.ctaPrimary
                                : context.appColors.surfaceMuted,
                          ),
                          onPressed: () {
                            progressProvider.changeTotalsDefaultView(
                              _totalsViews[index],
                            );
                            setState(
                              () => totalsDefaultView = _totalsViews[index],
                            );
                          },
                          child: AppText.bodySmall(
                            _totalsViews[index].capitalize,
                            fontWeight: FontWeight.bold,
                            color: totalsDefaultView == _totalsViews[index]
                                ? context.appColors.onCtaPrimary
                                : context.appColors.textPrimary,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                const ListHeader(text: 'Default Game in Games View'),
                Wrap(
                  children: List.generate(
                    _games.length,
                    (index) => Padding(
                      padding: const EdgeInsets.all(8.0),
                      child: SizedBox(
                        height: 30,
                        child: ElevatedButton(
                          style: TextButton.styleFrom(
                            backgroundColor: gamesDefaultGame == _games[index]
                                ? context.appColors.ctaPrimary
                                : context.appColors.surfaceMuted,
                          ),
                          onPressed: () {
                            progressProvider.changeGamesDefaultGame(
                              _games[index],
                            );
                            setState(() => gamesDefaultGame = _games[index]);
                          },
                          child: AppText.bodySmall(
                            _games[index].capitalize,
                            fontWeight: FontWeight.bold,
                            color: gamesDefaultGame == _games[index]
                                ? context.appColors.onCtaPrimary
                                : context.appColors.textPrimary,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                const VerticalGap.medium(),
                Center(
                  child: SizedBox(
                    width: double.infinity,
                    child: AppButton.primary(
                      label: 'Save & Return to Progress',
                      onPressed:
                          (() {
                                final provider = Provider.of<ProgressProvider>(
                                  context,
                                  listen: false,
                                );
                                provider.fetchProgressData();
                                Navigator.of(context).pop();
                              })
                              as void Function()?,
                      icon: Icons.save,
                      isLoading: false,
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ],
    );
  }
}
