import 'package:dgputt/components/bottomsheet_scrollcontrolled.dart';
import 'package:dgputt/models/round/course.dart';
import 'package:dgputt/models/round/course_layout.dart';
import 'package:dgputt/providers/round/course_layout_provider.dart';
import 'package:dgputt/models/round/round.dart';
import 'package:dgputt/models/settings/round_type_def.dart';
import 'package:dgputt/providers/round/course_provider.dart';
import 'package:dgputt/providers/round/round_provider.dart';
import 'package:dgputt/providers/setting_provider.dart';
import 'package:dgputt/providers/round/round_type_provider.dart';
import 'package:dgputt/services/time/time_service.dart';
import 'package:dgputt/screens/round/views/courses/courses.dart';
import 'package:dgputt/screens/round/views/rounds/rounds.dart';
import 'package:dgputt/screens/round/components/putt_settings_sheet.dart';
import 'package:dgputt/screens/round/components/start_round_sheet.dart';

import 'components/round_types_sheet.dart';
import 'components/round_type_card.dart';
import 'components/about_round.dart' show showAboutRound;
import 'components/round_tour.dart' show showRoundTour;

import 'package:dgputt/screens/round/views/round_page_view/components/scorecard/scorecard.dart';
import 'package:dgputt/screens/round/views/round_page_view/round_page_view.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:provider/provider.dart';

import 'components/about_round.dart';

import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/horizontal_gap.dart';

class RoundView extends StatefulWidget {
  const RoundView({super.key});

  @override
  State<RoundView> createState() => _RoundViewState();
}

class _RoundViewState extends State<RoundView> {
  @override
  void initState() {
    super.initState();
    final roundProvider = Provider.of<RoundProvider>(context, listen: false);
    final courseProvider = Provider.of<CourseProvider>(context, listen: false);
    final user = FirebaseAuth.instance.currentUser;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (user != null) {
        roundProvider.fetchUserRounds(user.uid).then((_) {
          final allRounds = [
            ...roundProvider.ongoingRounds,
            ...roundProvider.finishedRounds,
          ];
          final courseIds = allRounds
              .map((r) => r.courseId)
              .whereType<String>()
              .toSet();
          for (var id in courseIds) {
            if (!courseProvider.courses.any((c) => c.id == id)) {
              courseProvider.getCourseById(id);
            }
          }
        });
      }
      _checkAndShowTour();
    });
  }

  @override
  Widget build(BuildContext context) {
    final roundProvider = Provider.of<RoundProvider>(context);
    final courseProvider = Provider.of<CourseProvider>(context);
    final ongoing = [...roundProvider.ongoingRounds]
      ..sort((a, b) => b.startTime.compareTo(a.startTime));

    return Scaffold(
      appBar: AppBar(
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: () async {
              final user = FirebaseAuth.instance.currentUser;
              if (user != null) {
                await roundProvider.fetchUserRounds(user.uid);
              }
            },
          ),
          PopupMenuButton<String>(
            icon: const Icon(Icons.more_vert),
            onSelected: (val) {
              switch (val) {
                case 'courses':
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const CoursesView()),
                  );
                  break;
                case 'settings':
                  showPuttSettingsSheet(context);
                  break;
                case 'roundtypes':
                  showRoundTypeSettingsSheet(context);
                  break;
                case 'about':
                  showAboutRound(context);
                  break;
              }
            },
            itemBuilder: (context) => [
              PopupMenuItem(
                value: 'courses',
                child: Row(
                  children: [
                    Icon(Icons.location_pin, color: context.appColors.success),
                    const HorizontalGap.small(),
                    AppText.bodySmall('Courses', fontWeight: FontWeight.bold),
                  ],
                ),
              ),
              PopupMenuItem(
                value: 'settings',
                child: Row(
                  children: [
                    Icon(Icons.settings, color: context.gameColors.jyly),
                    const HorizontalGap.small(),
                    AppText.bodySmall('Settings', fontWeight: FontWeight.bold),
                  ],
                ),
              ),
              PopupMenuItem(
                value: 'roundtypes',
                child: Row(
                  children: [
                    Icon(Icons.category, color: context.gameColors.stormputt),
                    const HorizontalGap.small(),
                    AppText.bodySmall(
                      'Round Types',
                      fontWeight: FontWeight.bold,
                    ),
                  ],
                ),
              ),
              PopupMenuItem(
                value: 'about',
                child: Row(
                  children: [
                    Icon(Icons.info, color: context.appColors.primary),
                    const HorizontalGap.small(),
                    AppText.bodySmall('About', fontWeight: FontWeight.bold),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
      body: roundProvider.isLoading
          ? const Center(child: CircularProgressIndicator.adaptive())
          : SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              child: Padding(
                padding: const EdgeInsets.all(8.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    AppText.heading2('Start New Round'),
                    Consumer<RoundTypeProvider>(
                      builder: (context, rtp, _) {
                        final visible = rtp.visibleTypes;
                        return GridView.count(
                          crossAxisCount: 2,
                          crossAxisSpacing: 8,
                          mainAxisSpacing: 8,
                          childAspectRatio: 2.2,
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          children: visible
                              .map(
                                (def) => RoundTypeCard(
                                  icon: def.icon,
                                  title: def.title,
                                  colors: [def.color1, def.color2],
                                  onTap: () => showStartRoundBottomSheet(
                                    context,
                                    preselectedRoundType: _mapToEnum(def.id),
                                    customTypeId:
                                        _mapToEnum(def.id) == RoundType.custom
                                        ? def.id
                                        : null,
                                  ),
                                ),
                              )
                              .toList(),
                        );
                      },
                    ),
                    const VerticalGap.medium(),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        AppText.heading2(
                          'Ongoing Round${ongoing.length == 1 ? '' : 's'}',
                        ),
                        TextButton.icon(
                          iconAlignment: IconAlignment.end,
                          onPressed: () => Navigator.push(
                            context,
                            MaterialPageRoute(builder: (_) => const Rounds()),
                          ),
                          icon: Icon(
                            Icons.arrow_forward_ios,
                            size: 16,
                            color: context.appColors.secondary,
                          ),
                          label: Text(
                            'All rounds',
                            style: context.appText.body
                                .copyWith(fontWeight: FontWeight.bold)
                                .copyWith(color: context.appColors.secondary),
                          ),
                        ),
                      ],
                    ),
                    if (ongoing.isNotEmpty)
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxHeight: 250),
                        child: ListView.builder(
                          shrinkWrap: true,
                          itemCount: ongoing.length,
                          itemBuilder: (context, index) => _roundTile(
                            ongoing[index],
                            roundProvider,
                            courseProvider,
                          ),
                        ),
                      )
                    else
                      AppText.bodySmall('No ongoing rounds'),
                  ],
                ),
              ),
            ),
    );
  }

  Widget _roundTile(Round r, RoundProvider roundProvider, CourseProvider cp) {
    String titleText;
    final layoutProvider = Provider.of<CourseLayoutProvider>(context);
    final match = cp.courses.where((c) => c.id == r.courseId).toList();
    if (match.isNotEmpty) {
      titleText = match.first.name;
    } else {
      titleText = r.courseId;
    }

    CourseLayout? layout = layoutProvider.getLayout(r.layoutId);
    if (layout == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        layoutProvider.fetchLayoutById(r.layoutId);
      });
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 16.0),
        child: Center(child: CircularProgressIndicator.adaptive()),
      );
    }

    final layoutName = layout.name;
    final typeProvider = Provider.of<RoundTypeProvider>(context, listen: false);

    RoundTypeDef? def;
    if (r.type == RoundType.custom && r.customTypeId != null) {
      try {
        def = typeProvider.types.firstWhere((t) => t.id == r.customTypeId);
      } catch (_) {}
    } else if (r.type != null) {
      try {
        def = typeProvider.types.firstWhere((t) => t.id == r.type!.name);
      } catch (_) {}
    }

    final colors = def != null
        ? [def.color1, def.color2]
        : [context.appColors.secondary, context.appColors.ctaPrimary];
    final icon = def?.icon ?? Icons.sports_golf;
    final typeTitle = def?.title ?? (r.type?.name ?? '');
    final timeService = TimeService();
    final startDate = timeService.returnDate(r.startTime);

    // The margin stays on a Container; the colour moves to a Material so the
    // tile's ink is not hidden by a coloured box.
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      child: Material(
        color: context.appColors.surface,
        borderRadius: BorderRadius.circular(10),
        clipBehavior: Clip.antiAlias,
        child: ListTile(
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AppText.body(titleText, fontWeight: FontWeight.bold),
              AppText.bodySmall(layoutName),
            ],
          ),
          subtitle: AppText.bodySmall(startDate),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: colors,
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    Icon(icon, color: context.appColors.surface, size: 14),
                    const HorizontalGap.tiny(),
                    AppText.bodySmall(
                      typeTitle,
                      fontWeight: FontWeight.bold,
                      color: context.appColors.onSecondary,
                    ),
                  ],
                ),
              ),
              const HorizontalGap.small(),
              const Icon(Icons.arrow_forward_ios),
            ],
          ),
          onTap: () async {
            final user = FirebaseAuth.instance.currentUser;
            if (user == null) return;
            await roundProvider.fetchRoundById(user.uid, r.id);
            if (r.isFinished) {
              Course? course;
              final match = cp.courses
                  .where((c) => c.id == r.courseId)
                  .toList();
              if (match.isNotEmpty) {
                course = match.first;
              } else {
                course = await cp.getCourseById(r.courseId);
              }
              course ??= Course(
                id: r.courseId,
                name: titleText,
                nameLc: titleText.toLowerCase(),
                creator: r.uid,
                createdAt: r.startTime,
              );
              if (!mounted) return;
              final layoutProvider = Provider.of<CourseLayoutProvider>(
                context,
                listen: false,
              );
              CourseLayout? layout = layoutProvider.getLayout(r.layoutId);
              layout ??= await layoutProvider.fetchLayoutById(r.layoutId);
              layout ??= CourseLayout(
                id: '',
                courseId: course.id,
                name: r.layoutId,
                holes: {
                  for (var e in (r.holeParsSnapshot).entries)
                    e.key: HoleSpec(par: e.value),
                },
                holeCount: r.holeCountSnapshot,
                parTotal: r.totalParSnapshot,
                validFrom: course.createdAt,
                status: 'active',
                version: 1,
                createdBy: course.creator,
                createdAt: course.createdAt,
              );
              if (!mounted) return;
              final settings = Provider.of<SettingsProvider>(
                context,
                listen: false,
              );
              final dst = settings.roundDst;
              bottomSheetScrollcontrolled(
                context: context,
                height: 0.92,
                header: 'Scorecard',
                content: [
                  ScorecardUI(
                    layout: layout,
                    round: roundProvider.currentRound!,
                    dst: dst,
                  ),
                ],
              );
            } else {
              if (!mounted) return;
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => const RoundPageViewScreen(startBasket: 1),
                ),
              );
            }
          },
        ),
      ),
    );
  }

  Future<void> _checkAndShowTour() async {
    final prefs = await SharedPreferences.getInstance();
    final seen = prefs.getBool('roundTourSeen') ?? false;
    if (!seen && mounted) {
      prefs.setBool('roundTourSeen', true);
      showRoundTour(context);
    }
  }

  RoundType _mapToEnum(String id) {
    switch (id) {
      case 'casual':
        return RoundType.casual;
      case 'weekly':
        return RoundType.weekly;
      case 'nonPDGA':
        return RoundType.nonPDGA;
      case 'pdga':
        return RoundType.pdga;
      default:
        return RoundType.custom;
    }
  }
}
