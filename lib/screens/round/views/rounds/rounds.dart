import 'package:dgputt/components/bottomsheet_scrollcontrolled.dart';
import 'package:dgputt/models/round/course.dart';
import 'package:dgputt/models/round/course_layout.dart';
import 'package:dgputt/models/round/round.dart';
import 'package:dgputt/providers/round/course_provider.dart';
import 'package:dgputt/providers/round/course_layout_provider.dart';
import 'package:dgputt/providers/round/round_provider.dart';
import 'package:dgputt/providers/setting_provider.dart';
import 'package:dgputt/screens/round/views/round_page_view/components/scorecard/scorecard.dart';
import 'package:dgputt/services/time/time_service.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:dgputt/screens/round/views/round_page_view/round_page_view.dart';
import 'package:dgputt/providers/round/round_type_provider.dart';

import 'components/round_tile.dart';

import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/horizontal_gap.dart';

class Rounds extends StatefulWidget {
  const Rounds({super.key});

  @override
  State<Rounds> createState() => _RoundsState();
}

class _RoundsState extends State<Rounds> {
  int _selectedYear = -1;
  int _selectedMonth = -1;
  String _selectedType = 'all';
  String _sort = 'date_desc';
  @override
  void initState() {
    super.initState();
    final roundProvider = Provider.of<RoundProvider>(context, listen: false);
    final courseProvider = Provider.of<CourseProvider>(context, listen: false);
    final layoutProvider = Provider.of<CourseLayoutProvider>(
      context,
      listen: false,
    );
    final user = FirebaseAuth.instance.currentUser;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (user != null) {
        roundProvider.fetchUserRounds(user.uid).then((_) {
          final allRounds = roundProvider.allRounds;
          final courseIds = allRounds
              .map((r) => r.courseId)
              .whereType<String>()
              .toSet();
          for (var id in courseIds) {
            if (!courseProvider.courses.any((c) => c.id == id)) {
              courseProvider.getCourseById(id);
            }
            layoutProvider.fetchLayouts(id);
          }
        });
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final roundProvider = Provider.of<RoundProvider>(context);
    var finished = [...roundProvider.finishedRounds]
      ..sort((a, b) => b.startTime.compareTo(a.startTime));

    final years = finished.map((r) => r.startTime.year).toSet().toList()
      ..sort();
    years.insert(0, -1);
    final monthsSource = _selectedYear > 0
        ? finished
              .where((r) => r.startTime.year == _selectedYear)
              .map((r) => r.startTime.month)
              .toSet()
              .toList()
        : finished.map((r) => r.startTime.month).toSet().toList();
    final months = monthsSource..sort();
    months.insert(0, -1);

    if (_selectedYear > 0) {
      finished = finished
          .where((r) => r.startTime.year == _selectedYear)
          .toList();
    }
    if (_selectedMonth > 0) {
      finished = finished
          .where((r) => r.startTime.month == _selectedMonth)
          .toList();
    }

    if (_selectedType != 'all') {
      bool matchType(Round r) {
        final id = r.type == RoundType.custom ? r.customTypeId : r.type?.name;
        return id == _selectedType;
      }

      finished = finished.where(matchType).toList();
    }

    _sortRounds(finished);

    return Scaffold(
      appBar: AppBar(
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: () {
              final user = FirebaseAuth.instance.currentUser;
              if (user != null) {
                roundProvider.fetchUserRounds(user.uid);
              }
            },
          ),
        ],
      ),
      body: roundProvider.isLoading
          ? const Center(child: CircularProgressIndicator.adaptive())
          : ListView(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    vertical: 8,
                    horizontal: 12,
                  ),
                  margin: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: context.appColors.surface,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      AppText.body(
                        'Finished Rounds (${finished.length})',
                        fontWeight: FontWeight.bold,
                      ),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceAround,
                        children: [
                          Expanded(child: _buildYearMonthFilter(years, months)),
                          Consumer<RoundTypeProvider>(
                            builder: (context, rtp, _) => Card(
                              elevation: 0.5,
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(10),
                                child: DropdownButton<String>(
                                  value: _selectedType,
                                  borderRadius: BorderRadius.circular(10),
                                  dropdownColor: context.appColors.surface,
                                  icon: Icon(
                                    Icons.category,
                                    color: context.appColors.textPrimary,
                                  ),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 0,
                                  ),
                                  elevation: 1,
                                  style: context.appText.bodySmall.copyWith(
                                    fontWeight: FontWeight.bold,
                                  ),
                                  underline: Container(),
                                  onChanged: (val) {
                                    if (val == null) return;
                                    setState(() => _selectedType = val);
                                  },
                                  items: [
                                    const DropdownMenuItem(
                                      value: 'all',
                                      child: Text('All Types'),
                                    ),
                                    ...rtp.visibleTypes.map(
                                      (t) => DropdownMenuItem(
                                        value: t.id,
                                        child: Text(t.title),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const VerticalGap.small(),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Card(
                            elevation: 0.5,
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(10),
                              child: DropdownButton<String>(
                                value: _sort,
                                borderRadius: BorderRadius.circular(10),
                                dropdownColor: context.appColors.surface,
                                icon: Icon(
                                  Icons.sort,
                                  color: context.appColors.textPrimary,
                                ),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 0,
                                ),
                                elevation: 1,
                                style: context.appText.bodySmall.copyWith(
                                  fontWeight: FontWeight.bold,
                                ),
                                underline: Container(),
                                onChanged: (val) {
                                  if (val == null) return;
                                  setState(() => _sort = val);
                                },
                                items: const [
                                  DropdownMenuItem(
                                    value: 'date_desc',
                                    child: Text('Newest First'),
                                  ),
                                  DropdownMenuItem(
                                    value: 'date_asc',
                                    child: Text('Oldest First'),
                                  ),
                                  DropdownMenuItem(
                                    value: 'c1x_desc',
                                    child: Text('C1x High-Low'),
                                  ),
                                  DropdownMenuItem(
                                    value: 'c1x_asc',
                                    child: Text('C1x Low-High'),
                                  ),
                                  DropdownMenuItem(
                                    value: 'course_asc',
                                    child: Text('Course A-Z'),
                                  ),
                                  DropdownMenuItem(
                                    value: 'course_desc',
                                    child: Text('Course Z-A'),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                      _buildRoundsList(finished, finished: true),
                    ],
                  ),
                ),
              ],
            ),
    );
  }

  Widget _buildRoundsList(List<Round> rounds, {required bool finished}) {
    final roundProvider = Provider.of<RoundProvider>(context);

    final items = <_RoundItem>[];
    String? lastDate;
    final timeService = TimeService();
    for (final r in rounds) {
      final d = timeService.returnDate(r.startTime);
      if (finished && d != lastDate) {
        items.add(_RoundItem.header(d));
        lastDate = d;
      }
      items.add(_RoundItem.round(r));
    }

    return ListView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: items.length,
      itemBuilder: (ctx, i) {
        final item = items[i];
        if (item.isHeader) {
          return Padding(
            padding: const EdgeInsets.only(top: 8),
            child: AppText.bodySmall(item.header!, fontWeight: FontWeight.bold),
          );
        }
        final r = item.round!;
        return RoundTile(
          round: r,
          onTap: () async {
            final user = FirebaseAuth.instance.currentUser;
            if (user == null) return;
            await roundProvider.fetchRoundById(user.uid, r.id);
            if (finished) {
              if (!mounted) return;
              final courseProvider = Provider.of<CourseProvider>(
                context,
                listen: false,
              );
              Course? course;
              final match = courseProvider.courses
                  .where((c) => c.id == r.courseId)
                  .toList();
              if (match.isNotEmpty) {
                course = match.first;
              } else {
                course = await courseProvider.getCourseById(r.courseId);
              }
              course ??= Course(
                id: r.courseId,
                name: r.courseId,
                nameLc: (r.courseId).toLowerCase(),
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
        );
      },
    );
  }

  void _sortRounds(List<Round> list) {
    int compareDateAsc(Round a, Round b) => a.startTime.compareTo(b.startTime);
    int compareDateDesc(Round a, Round b) => b.startTime.compareTo(a.startTime);

    double c1xPct(Round r) {
      final putts = r.putts?.values.expand((l) => l) ?? <RoundPutt>[];
      final c1xPutts = putts.where((p) => p.dstIndex >= 2 && p.dstIndex <= 4);
      final c1x = c1xPutts.length;
      if (c1x == 0) return 0;
      final hits = c1xPutts.where((p) => p.hit).length;
      return hits / c1x;
    }

    final courseProvider = Provider.of<CourseProvider>(context, listen: false);

    String courseName(Round r) {
      final match = courseProvider.courses
          .where((c) => c.id == r.courseId)
          .toList();
      return match.isNotEmpty ? match.first.name.toLowerCase() : '';
    }

    switch (_sort) {
      case 'date_asc':
        list.sort(compareDateAsc);
        break;
      case 'c1x_desc':
        list.sort((a, b) => c1xPct(b).compareTo(c1xPct(a)));
        break;
      case 'c1x_asc':
        list.sort((a, b) => c1xPct(a).compareTo(c1xPct(b)));
        break;
      case 'course_asc':
        list.sort((a, b) => courseName(a).compareTo(courseName(b)));
        break;
      case 'course_desc':
        list.sort((a, b) => courseName(b).compareTo(courseName(a)));
        break;
      default:
        list.sort(compareDateDesc);
    }
  }

  Widget _buildYearMonthFilter(List<int> years, List<int> months) {
    return Card(
      elevation: 0.5,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Row(
            children: [
              Expanded(
                child: DropdownButton<int>(
                  isExpanded: true,
                  borderRadius: BorderRadius.circular(10),
                  dropdownColor: context.appColors.surface,
                  icon: Icon(
                    Icons.calendar_today,
                    color: context.appColors.textPrimary,
                  ),
                  padding: const EdgeInsets.symmetric(vertical: 0),
                  elevation: 1,
                  style: context.appText.bodySmall.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                  underline: Container(),
                  value: _selectedYear,
                  onChanged: (val) {
                    if (val == null) return;
                    setState(() {
                      _selectedYear = val;
                      _selectedMonth = -1;
                    });
                  },
                  items: years
                      .map(
                        (y) => DropdownMenuItem<int>(
                          value: y,
                          child: Text(y == -1 ? 'All Years' : y.toString()),
                        ),
                      )
                      .toList(),
                ),
              ),
              const HorizontalGap.small(),
              Expanded(
                child: DropdownButton<int>(
                  isExpanded: true,
                  value: _selectedMonth,
                  borderRadius: BorderRadius.circular(10),
                  dropdownColor: context.appColors.surface,
                  icon: Icon(
                    Icons.calendar_month,
                    color: context.appColors.textPrimary,
                  ),
                  padding: const EdgeInsets.symmetric(vertical: 0),
                  elevation: 1,
                  style: context.appText.bodySmall.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                  underline: Container(),
                  onChanged: (val) {
                    if (val == null) return;
                    setState(() => _selectedMonth = val);
                  },
                  items: months
                      .map(
                        (m) => DropdownMenuItem<int>(
                          value: m,
                          child: Text(
                            m == -1
                                ? 'All Months'
                                : DateFormat('MMMM').format(DateTime(0, m)),
                          ),
                        ),
                      )
                      .toList(),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RoundItem {
  final String? header;
  final Round? round;
  _RoundItem.header(this.header) : round = null;
  _RoundItem.round(this.round) : header = null;
  bool get isHeader => header != null;
}
