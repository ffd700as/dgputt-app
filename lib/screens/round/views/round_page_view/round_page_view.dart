import 'package:dgputt/components/bottomsheet_scrollcontrolled.dart';
import 'package:dgputt/models/round/course.dart';
import 'package:dgputt/models/round/course_layout.dart';
import 'package:dgputt/providers/round/course_provider.dart';
import 'package:dgputt/providers/round/course_layout_provider.dart';
import 'package:dgputt/providers/round/round_provider.dart';
import 'package:dgputt/providers/setting_provider.dart';
import 'package:dgputt/providers/aim_point_provider.dart';
import 'package:dgputt/screens/round/views/round_page_view/components/hole_page.dart';
import 'package:dgputt/screens/round/views/round_page_view/components/scorecard/scorecard.dart';
import 'package:dgputt/screens/round/components/putt_settings_sheet.dart';
import 'package:dgputt/screens/round/views/round_page_view/components/routine_sheet.dart';
import 'package:dgputt/services/time/time_service.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/horizontal_gap.dart';

class RoundPageViewScreen extends StatefulWidget {
  final int startBasket;
  const RoundPageViewScreen({super.key, required this.startBasket});

  @override
  State<RoundPageViewScreen> createState() => _RoundPageViewScreenState();
}

class _RoundPageViewScreenState extends State<RoundPageViewScreen> {
  late PageController _pageController;
  final ScrollController _indicatorController = ScrollController();
  int currentPage = 0;
  late int _totalHoles;
  List<String> dst = [];
  Course? _course;
  CourseLayout? _layout;
  final Set<int> _dirtyHoles = {};
  final Map<int, GlobalKey<HolePageState>> _holeKeys = {};

  @override
  void initState() {
    super.initState();
    final roundProvider = Provider.of<RoundProvider>(context, listen: false);
    final courseProvider = Provider.of<CourseProvider>(context, listen: false);
    final settingProvider = Provider.of<SettingsProvider>(
      context,
      listen: false,
    );

    dst = settingProvider.roundDst;

    final currentRound = roundProvider.currentRound;
    _totalHoles = currentRound?.holeCountSnapshot ?? 18;

    final courseId = currentRound?.courseId;
    if (courseId != null) {
      Course? local;
      try {
        local = courseProvider.courses.firstWhere((c) => c.id == courseId);
      } catch (_) {}
      if (local != null) {
        _course = local;
      } else {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          courseProvider.getCourseById(courseId).then((f) {
            if (f != null) setState(() => _course = f);
          });
        });
      }
      final layoutProv = Provider.of<CourseLayoutProvider>(
        context,
        listen: false,
      );
      WidgetsBinding.instance.addPostFrameCallback((_) {
        layoutProv.fetchLayouts(courseId).then((_) {
          final list = layoutProv.layoutsByCourse[courseId];
          if (list != null && list.isNotEmpty) {
            final match = list.firstWhere(
              (l) => l.id == currentRound?.layoutId,
              orElse: () => list.first,
            );
            setState(() => _layout = match);
          }
        });
      });
    }

    var initialHole = widget.startBasket;

    // If there are already saved putts or scores for this round, jump to the
    // first hole without data starting from [startBasket] and wrapping around.
    final puttHoles = (currentRound?.putts ?? {}).entries
        .where((e) => e.value.isNotEmpty)
        .map((e) => e.key)
        .toSet();
    final scoreHoles = (currentRound?.scores ?? {}).keys.toSet();
    final savedHoles = {...puttHoles, ...scoreHoles};
    if (savedHoles.isNotEmpty) {
      var checkHole = widget.startBasket;
      for (var i = 0; i < _totalHoles; i++) {
        if (!savedHoles.contains(checkHole)) {
          initialHole = checkHole;
          break;
        }
        checkHole = checkHole < _totalHoles ? checkHole + 1 : 1;
      }
    }

    _pageController = PageController(initialPage: initialHole - 1);
    currentPage = initialHole - 1;
  }

  @override
  void dispose() {
    _pageController.dispose();
    _indicatorController.dispose();
    super.dispose();
  }

  void _scrollToIndicator(int index) {
    const itemWidth = 30.0 + 2 * 2.0; // width + horizontal margins
    final screenWidth = MediaQuery.of(context).size.width;
    final targetOffset = index * itemWidth - (screenWidth - itemWidth) / 2;
    final max = _indicatorController.position.maxScrollExtent;
    final min = _indicatorController.position.minScrollExtent;
    final clamped = targetOffset.clamp(min, max);
    _indicatorController.animateTo(
      clamped,
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeInOut,
    );
  }

  Future<void> _navigateToHole(int hole) async {
    final currentHole = currentPage + 1;
    if (currentHole == hole) return;
    if (_dirtyHoles.contains(currentHole)) {
      final action = await showDialog<String>(
        context: context,
        builder: (context) => AlertDialog(
          title: AppText.body('Unsaved Data', context: context),
          content: AppText.body(
            'You have unsaved data on this hole. Would you like to save before leaving?',
            context: context,
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop('stay'),
              child: Text(
                'Stay',
                style: context.appText.body
                    .copyWith(fontWeight: FontWeight.bold)
                    .copyWith(color: context.appColors.error),
              ),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop('discard'),
              child: AppText.body('Discard', fontWeight: FontWeight.bold),
            ),
            TextButton(
              style: TextButton.styleFrom(
                backgroundColor: context.appColors.success,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                ),
              ),
              onPressed: () => Navigator.of(context).pop('save'),
              child: AppText.body(
                'Save',
                fontWeight: FontWeight.bold,
                color: context.appColors.onSecondary,
              ),
            ),
          ],
        ),
      );

      if (action == 'save') {
        final key = _holeKeys[currentHole];
        if (key?.currentState != null) {
          await key!.currentState!.saveHolePutts(jumpNext: false);
        }
        _pageController.jumpToPage(hole - 1);
      } else if (action == 'discard') {
        _pageController.jumpToPage(hole - 1);
      }
    } else {
      _pageController.jumpToPage(hole - 1);
    }
  }

  Widget _buildPageIndicators() {
    final round = Provider.of<RoundProvider>(context).currentRound!;
    return SizedBox(
      height: 69,
      child: ListView.builder(
        controller: _indicatorController,
        scrollDirection: Axis.horizontal,
        itemCount: _totalHoles,
        itemBuilder: (_, idx) {
          final hole = idx + 1;
          final hasSaved =
              round.putts?[hole]?.isNotEmpty == true ||
              round.scores?[hole] != null;
          final isDirty = _dirtyHoles.contains(hole);
          final isCurrent = idx == currentPage;

          Color bg;
          if (isDirty) {
            bg = context.appColors.primary;
          } else if (hasSaved) {
            bg = context.appColors.success;
          } else {
            bg = context.gameColors.stormputt.withValues(alpha: 0.3);
          }

          return GestureDetector(
            onTap: () => _navigateToHole(hole),
            child: Container(
              margin: const EdgeInsets.symmetric(horizontal: 2),
              width: 35,
              height: 35,
              decoration: BoxDecoration(
                color: bg,
                shape: BoxShape.circle,
                border: isCurrent
                    ? Border.all(color: context.appColors.ctaPrimary, width: 3)
                    : null,
              ),
              alignment: Alignment.center,
              child: Text(
                '$hole',
                style: context.appText.bodySmall
                    .copyWith(
                      fontWeight: FontWeight.bold,
                      color: context.appColors.onSecondary,
                    )
                    .copyWith(
                      color: !hasSaved && !isDirty && !isCurrent
                          ? context.appColors.onBackground
                          : hasSaved
                          ? context.appColors.surface
                          : isCurrent || isDirty
                          ? context.appColors.onBackground
                          : context.appColors.surface,
                    ),
              ),
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final roundProvider = Provider.of<RoundProvider>(context);
    final round = roundProvider.currentRound;
    final timeService = TimeService();

    if (round == null) {
      return const Scaffold(
        body: Center(child: Text('No active round found.')),
      );
    }
    if (_course == null || _layout == null) {
      return Scaffold(
        backgroundColor: context.appColors.background,
        body: const Center(child: CircularProgressIndicator.adaptive()),
      );
    }

    final layoutLabel = _layout!.name;

    return Scaffold(
      appBar: AppBar(
        elevation: 0,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            FittedBox(
              child: AppText.body(
                _course != null ? _course!.name : 'Round',
                fontWeight: FontWeight.bold,
              ),
            ),
            FittedBox(child: AppText.bodySmall(layoutLabel)),
            AppText.bodySmall(
              '${timeService.returnDateAndTime(round.startTime)}',
            ),
          ],
        ),
        actions: [
          // textbutton for scorecard
          TextButton(
            style: TextButton.styleFrom(
              backgroundColor: context.gameColors.stormputt.withValues(
                alpha: 0.3,
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
            ),
            onPressed: () {
              if (_layout == null) return;
              bottomSheetScrollcontrolled(
                header: 'Scorecard',
                height: 0.92,
                context: context,
                content: [
                  ScorecardUI(layout: _layout!, round: round, dst: dst),
                ],
              );
            },
            child: AppText.bodySmall('Scorecard', fontWeight: FontWeight.bold),
          ),
          PopupMenuButton<String>(
            icon: const Icon(Icons.more_vert),
            onSelected: (value) async {
              if (value == 'finish') {
                final confirmed = await showDialog<bool>(
                  context: context,
                  builder: (context) => AlertDialog(
                    title: AppText.body('Finish Round', context: context),
                    content: AppText.body(
                      'Are you sure you want to finish this round?\nIf you want register more putts, tap Cancel.\nIf you are finished, tap Finish.',
                      context: context,
                    ),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.of(context).pop(false),
                        child: Text(
                          'Cancel',
                          style: context.appText.body
                              .copyWith(fontWeight: FontWeight.bold)
                              .copyWith(color: context.appColors.error),
                        ),
                      ),
                      TextButton(
                        style: TextButton.styleFrom(
                          backgroundColor: context.appColors.success,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(20),
                          ),
                        ),
                        onPressed: () => Navigator.of(context).pop(true),
                        child: AppText.body(
                          'Finish',
                          fontWeight: FontWeight.bold,
                          color: context.appColors.onSecondary,
                        ),
                      ),
                    ],
                  ),
                );
                if (confirmed == true) {
                  if (context.mounted) {
                    final aim = context.read<AimPointProvider>().aimPoint;
                    await roundProvider.finishRound(aimPointSnapshot: aim);
                    final finished = roundProvider.currentRound;
                    if (finished != null) {
                      if (context.mounted) {
                        final cp = context.read<CourseProvider>();
                        await cp.addRoundStats(
                          finished.courseId,
                          finished.totalPutts,
                          finished.totalHits,
                        );
                      }
                    }
                    if (context.mounted) {
                      Navigator.of(context).pop();
                    }
                  }
                }
              } else if (value == 'delete') {
                final confirmed = await showDialog<bool>(
                  context: context,
                  builder: (context) => AlertDialog(
                    title: AppText.body('Delete Round', context: context),
                    content: AppText.body(
                      'Are you sure you want to delete this round? This action cannot be undone.',
                      context: context,
                    ),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.of(context).pop(false),
                        child: Text(
                          'Cancel',
                          style: context.appText.body
                              .copyWith(fontWeight: FontWeight.bold)
                              .copyWith(color: context.appColors.error),
                        ),
                      ),
                      TextButton(
                        style: TextButton.styleFrom(
                          backgroundColor: context.appColors.error,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(20),
                          ),
                        ),
                        onPressed: () => Navigator.of(context).pop(true),
                        child: AppText.body(
                          'Delete',
                          fontWeight: FontWeight.bold,
                          color: context.appColors.onSecondary,
                        ),
                      ),
                    ],
                  ),
                );
                if (confirmed == true) {
                  await roundProvider.deleteCurrentRound();
                  if (context.mounted) {
                    Navigator.of(context).pop();
                  }
                }
              } else if (value == 'settings') {
                showPuttSettingsSheet(context);
              } else if (value == 'routine') {
                showRoutineSheet(context);
              }
            },
            itemBuilder: (context) => [
              PopupMenuItem(
                value: 'settings',
                child: Row(
                  children: [
                    const Icon(Icons.settings, color: Colors.blueGrey),
                    const HorizontalGap.small(),
                    AppText.bodySmall('Settings', fontWeight: FontWeight.bold),
                  ],
                ),
              ),
              PopupMenuItem(
                value: 'routine',
                child: Row(
                  children: [
                    Icon(
                      Icons.format_list_numbered,
                      color: context.appColors.secondary,
                    ),
                    const HorizontalGap.small(),
                    AppText.bodySmall('Routine', fontWeight: FontWeight.bold),
                  ],
                ),
              ),
              PopupMenuItem(
                value: 'finish',
                child: Row(
                  children: [
                    Icon(Icons.check, color: context.appColors.success),
                    const HorizontalGap.small(),
                    AppText.bodySmall(
                      'Finish Round',
                      fontWeight: FontWeight.bold,
                    ),
                  ],
                ),
              ),
              PopupMenuItem(
                value: 'delete',
                child: Row(
                  children: [
                    Icon(Icons.delete, color: context.appColors.error),
                    const HorizontalGap.small(),
                    AppText.bodySmall(
                      'Delete Round',
                      fontWeight: FontWeight.bold,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
      body: Column(
        children: [
          _buildPageIndicators(),
          Expanded(
            child: PageView.builder(
              controller: _pageController,
              itemCount: _totalHoles,
              onPageChanged: (idx) {
                setState(() => currentPage = idx);
                _scrollToIndicator(idx);
              },
              itemBuilder: (_, idx) {
                final holeNumber = idx + 1;
                final putts = round.putts?[holeNumber] ?? [];
                final score = round.scores?[holeNumber];
                final key = _holeKeys.putIfAbsent(
                  holeNumber,
                  () => GlobalKey<HolePageState>(),
                );
                return HolePage(
                  key: key,
                  holeNumber: holeNumber,
                  totalHoles: _totalHoles,
                  existingPutts: putts,
                  existingScore: score,
                  roundProvider: roundProvider,
                  dst: dst,
                  course: _course,
                  layout: _layout,
                  pageController: _pageController,
                  onDirty: (h, dirty) {
                    setState(() {
                      if (dirty) {
                        _dirtyHoles.add(h);
                      } else {
                        _dirtyHoles.remove(h);
                      }
                    });
                  },
                  onNavigate: _navigateToHole,
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
