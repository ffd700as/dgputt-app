import 'package:dgputt/components/bottomsheet_scrollcontrolled.dart';
import 'package:dgputt/constants/constants.dart';
import 'package:dgputt/models/round/course_layout.dart';
import 'package:dgputt/models/round/round.dart';
import 'package:dgputt/models/round/course.dart';
import 'package:dgputt/models/settings/round_type_def.dart';
import 'package:dgputt/screens/round/views/round_page_view/components/scorecard/basket_overlay.dart';
import 'package:dgputt/services/countries/countries.dart';
import 'package:dgputt/services/share/share_destinations.dart';
import 'package:dgputt/utils/putt_points.dart';
import 'package:provider/provider.dart';
import 'package:dgputt/providers/aim_point_provider.dart';
import 'package:dgputt/providers/profile_provider.dart';
import 'package:dgputt/providers/pdga_provider.dart';
import 'package:dgputt/providers/round/course_provider.dart';
import 'package:dgputt/utils/shot_stats.dart';
import 'package:material_ui/material_ui.dart';
import 'package:screenshot/screenshot.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/horizontal_gap.dart';
import 'package:dgputt/design_system/app_button.dart';

class ShareRoundSheet extends StatefulWidget {
  final Round round;
  final CourseLayout? layout;
  final RoundTypeDef? typeDef;
  const ShareRoundSheet({
    super.key,
    required this.round,
    this.layout,
    this.typeDef,
  });

  static void open(
    BuildContext context,
    Round round, {
    CourseLayout? layout,
    RoundTypeDef? typeDef,
  }) {
    bottomSheetScrollcontrolled(
      context: context,
      header: 'Share Round',
      height: 0.93,
      content: [
        ShareRoundSheet(round: round, layout: layout, typeDef: typeDef),
      ],
    );
  }

  @override
  State<ShareRoundSheet> createState() => _ShareRoundSheetState();
}

class _ShareRoundSheetState extends State<ShareRoundSheet> {
  final ScreenshotController _minimalController = ScreenshotController();
  final ScreenshotController _detailedController = ScreenshotController();

  Future<void> _shareMinimal() async {
    final profile = context.read<ProfileProvider>();
    final pdga = context.read<PdgaProvider>();
    final courseProvider = context.read<CourseProvider>();
    final bytes = await _minimalController.captureFromWidget(
      ChangeNotifierProvider.value(
        value: courseProvider,
        child: _MinimalRoundCard(
          round: widget.round,
          layout: widget.layout,
          def: widget.typeDef,
          displayName: profile.displayName,
          pdgaNumber: pdga.pdgaNumber,
          country: profile.country ?? '',
        ),
      ),
    );
    if (!mounted) return;
    final box = context.findRenderObject() as RenderBox?;
    await const ShareDestinations().shareComposite(
      bytes,
      fileName: 'round.png',
      sharePositionOrigin: box == null
          ? null
          : box.localToGlobal(Offset.zero) & box.size,
    );
  }

  Future<void> _shareDetailed() async {
    final profile = context.read<ProfileProvider>();
    final pdga = context.read<PdgaProvider>();
    final courseProvider = context.read<CourseProvider>();
    final bytes = await _detailedController.captureFromWidget(
      ChangeNotifierProvider.value(
        value: courseProvider,
        child: _DetailedRoundCard(
          round: widget.round,
          layout: widget.layout,
          def: widget.typeDef,
          aimPoint:
              widget.round.aimPointSnapshot ??
              context.read<AimPointProvider>().aimPoint,
          displayName: profile.displayName,
          pdgaNumber: pdga.pdgaNumber,
          country: profile.country ?? '',
        ),
      ),
    );
    if (!mounted) return;
    final box = context.findRenderObject() as RenderBox?;
    await const ShareDestinations().shareComposite(
      bytes,
      fileName: 'round_detailed.png',
      sharePositionOrigin: box == null
          ? null
          : box.localToGlobal(Offset.zero) & box.size,
    );
  }

  @override
  Widget build(BuildContext context) {
    final profile = context.watch<ProfileProvider>();
    final pdga = context.watch<PdgaProvider>();
    final colors = context.appColors;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: colors.background,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
      ),
      child: Column(
        children: [
          _MinimalRoundCard(
            round: widget.round,
            layout: widget.layout,
            def: widget.typeDef,
            displayName: profile.displayName,
            pdgaNumber: pdga.pdgaNumber,
            country: profile.country ?? '',
          ),
          const VerticalGap.tiny(),
          AppButton.primary(
            label: 'Share',
            icon: Icons.share,
            onPressed: _shareMinimal,
          ),
          const VerticalGap.small(),
          _DetailedRoundCard(
            round: widget.round,
            layout: widget.layout,
            def: widget.typeDef,
            aimPoint:
                widget.round.aimPointSnapshot ??
                context.watch<AimPointProvider>().aimPoint,
            displayName: profile.displayName,
            pdgaNumber: pdga.pdgaNumber,
            country: profile.country ?? '',
          ),
          const VerticalGap.tiny(),
          AppButton.primary(
            label: 'Share',
            icon: Icons.share,
            onPressed: _shareDetailed,
          ),
        ],
      ),
    );
  }
}

class _DetailedRoundCard extends StatelessWidget {
  final Round round;
  final CourseLayout? layout;
  final RoundTypeDef? def;
  final Offset? aimPoint;
  final String displayName;
  final String pdgaNumber;
  final String country;

  const _DetailedRoundCard({
    required this.round,
    this.layout,
    this.def,
    this.aimPoint,
    required this.displayName,
    required this.pdgaNumber,
    required this.country,
  });

  @override
  Widget build(BuildContext context) {
    final colors = [context.appColors.primary, context.appColors.secondary];
    final icon = def?.icon ?? Icons.sports_golf;
    final typeTitle = def?.title ?? (round.type?.name ?? '');
    final courseProvider = context.read<CourseProvider>();
    final courseObj = courseProvider.courses.firstWhere(
      (c) => c.id == round.courseId,
      orElse: () => Course(
        id: round.courseId,
        name: round.courseId,
        nameLc: round.courseId.toLowerCase(),
        creator: round.uid,
        createdAt: round.startTime,
      ),
    );
    final layoutName = layout?.name ?? round.layoutId;
    final courseName = courseObj.name;
    final coursePar = layout?.parTotal ?? round.totalParSnapshot;
    final putts = round.putts?.values.expand((l) => l) ?? <RoundPutt>[];
    final c1xPutts = putts.where((p) => p.dstIndex >= 2 && p.dstIndex <= 4);
    final c1x = c1xPutts.length;
    final c1xHits = c1xPutts.where((p) => p.hit).length;
    final c2Putts = putts.where((p) => p.dstIndex == 5 || p.dstIndex == 6);
    final c2 = c2Putts.length;
    final c2Hits = c2Putts.where((p) => p.hit).length;
    int puttingScore = 0;
    for (final p in putts) {
      puttingScore += p.hit ? hitPoints(p.dstIndex) : missPenalty(p.dstIndex);
    }
    // Calculate total score
    final holes = List<int>.generate(
      layout?.holeCount ?? round.holeCountSnapshot,
      (i) => i + 1,
    );
    final scores = holes.map((h) {
      final putts = round.putts?[h];
      PuttFor? pf;
      if (putts != null && putts.isNotEmpty) {
        pf = putts.last.puttFor;
      } else {
        pf = round.scores?[h];
        if (pf == null) return null;
      }
      final holePar = layout?.holes[h]?.par ?? (round.holeParsSnapshot[h] ?? 3);
      return pf.strokesForPar(holePar);
    }).toList();
    final throws = scores.fold<int>(0, (sum, s) => sum + (s ?? 0));
    final score = throws - coursePar;

    return Card(
      margin: EdgeInsets.zero,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(10),
          gradient: LinearGradient(
            colors: colors,
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: context.appColors.surfaceMutedStrong,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(icon, size: 20),
                      const HorizontalGap.tiny(),
                      AppText.bodySmall(typeTitle, fontWeight: FontWeight.bold),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: context.appColors.surfaceMutedStrong,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: AppText.bodySmall(
                    'Score: $throws ($score)',
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2.0),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      AppText.bodySmall(
                        courseName,
                        fontWeight: FontWeight.bold,
                      ),
                      AppText.bodySmall(layoutName),
                    ],
                  ),
                  AppText.bodySmall('Par $coursePar'),
                ],
              ),
            ),
            const VerticalGap.small(),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _stat(
                  context,
                  '${c1x == 0 ? 0 : ((c1xHits / c1x) * 100).round()}%',
                  'C1x',
                ),
                _stat(
                  context,
                  '${c2 == 0 ? 0 : ((c2Hits / c2) * 100).round()}%',
                  'C2',
                ),
                _stat(context, '$puttingScore', 'PUTT SCORE'),
              ],
            ),
            const VerticalGap.small(),
            _BasketStats(putts: putts.toList(), aimPoint: aimPoint),
            const VerticalGap.small(),
            Align(
              alignment: Alignment.center,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  AppText.bodySmall(
                    displayName,
                    fontWeight: FontWeight.bold,
                    color: context.appColors.onSecondary,
                  ),
                  if (country.isNotEmpty) ...[
                    const HorizontalGap.small(),
                    AppText.heading2(getCountryFlag(country)),
                  ],
                  if (pdgaNumber.isNotEmpty) ...[
                    const HorizontalGap.small(),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 4,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(50),
                        gradient: const LinearGradient(
                          colors: [kPdgaBlueC, kPdgaGreenC],
                        ),
                      ),
                      child: AppText.bodySmall(
                        '#$pdgaNumber',
                        fontWeight: FontWeight.bold,
                        color: context.appColors.onSecondary,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const VerticalGap.small(),
            Align(
              alignment: Alignment.center,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(50),
                    child: Image.asset(
                      'assets/images/dgp_logo.png',
                      height: 24,
                    ),
                  ),
                  const HorizontalGap.tiny(),
                  AppText.bodySmall(
                    'dgputt.app',
                    fontWeight: FontWeight.bold,
                    color: context.appColors.onSecondary,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _stat(BuildContext context, String v, String l) {
    return Container(
      width: 80,
      padding: const EdgeInsets.symmetric(vertical: 2),
      decoration: BoxDecoration(
        color: context.appColors.surfaceMutedStrong,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          AppText.body(v, fontWeight: FontWeight.bold),
          AppText.label(l),
        ],
      ),
    );
  }
}

class _BasketStats extends StatelessWidget {
  final List<RoundPutt> putts;
  final Offset? aimPoint;
  const _BasketStats({required this.putts, this.aimPoint});

  @override
  Widget build(BuildContext context) {
    final aim = aimPoint ?? context.watch<AimPointProvider>().aimPoint;
    final hits = putts
        .where((p) => p.hitPoint != null)
        .map((p) => p.hitPoint!)
        .toList();
    final misses = putts
        .where((p) => p.missPoint != null)
        .map((p) => p.missPoint!)
        .toList();
    final hitOffsets = putts
        .where((p) => p.hitX != null && p.hitY != null)
        .map((p) => Offset(p.hitX!, p.hitY!))
        .toList();
    final missOffsets = putts
        .where((p) => p.missX != null && p.missY != null)
        .map((p) => Offset(p.missX!, p.missY!))
        .toList();

    final shots = putts
        .where(
          (p) =>
              (p.hitX != null && p.hitY != null) ||
              (p.missX != null && p.missY != null),
        )
        .map((p) => Shot(p.hitX ?? p.missX!, p.hitY ?? p.missY!))
        .toList();

    double accuracy = 0.0;
    double precision = 0.0;
    if (aim != null && shots.isNotEmpty) {
      accuracy = ShotStats.accuracyScore(shots, aim, 0.33);
      precision = ShotStats.precisionScore(shots, 0.33);
    }

    return Column(
      children: [
        Container(
          decoration: BoxDecoration(
            color: context.appColors.surfaceMutedStrong,
            borderRadius: BorderRadius.circular(8),
          ),
          height: 300,
          child: BasketOverlay(
            hits: hits,
            misses: misses,
            hitOffsets: hitOffsets,
            missOffsets: missOffsets,
            showGrid: false,
            grouped: false,
            showAverage: false,
            aimPoint: aim,
            showAimPoint: false,
          ),
        ),
        const VerticalGap.tiny(),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            _statBox('ACCURACY', '${accuracy.toStringAsFixed(0)}%'),
            _statBox('PRECISION', '${precision.toStringAsFixed(0)}%'),
          ],
        ),
      ],
    );
  }

  Widget _statBox(String label, String value) {
    return Expanded(
      child: Card(
        elevation: 0.1,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Column(
            children: [
              AppText.body(value, fontWeight: FontWeight.bold),
              AppText.label(label),
            ],
          ),
        ),
      ),
    );
  }
}

class _MinimalRoundCard extends StatelessWidget {
  final Round round;
  final CourseLayout? layout;
  final RoundTypeDef? def;
  final String displayName;
  final String pdgaNumber;
  final String country;

  const _MinimalRoundCard({
    required this.round,
    this.layout,
    this.def,
    required this.displayName,
    required this.pdgaNumber,
    required this.country,
  });

  List<int?> _holeScores(List<int> holes) {
    return holes.map((h) {
      final putts = round.putts?[h];
      PuttFor? pf;
      if (putts != null && putts.isNotEmpty) {
        pf = putts.last.puttFor;
      } else {
        pf = round.scores?[h];
        if (pf == null) return null;
      }
      final holePar = layout?.holes[h]?.par ?? (round.holeParsSnapshot[h] ?? 3);
      return pf.strokesForPar(holePar);
    }).toList();
  }

  Widget _stat(BuildContext context, String v, String l) {
    return Container(
      width: 80,
      padding: const EdgeInsets.symmetric(vertical: 2),
      decoration: BoxDecoration(
        color: context.appColors.surface,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          AppText.body(v, fontWeight: FontWeight.bold),
          AppText.label(l),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = [context.appColors.primary, kLightPurpleC];
    final icon = def?.icon ?? Icons.sports_golf;
    final typeTitle = def?.title ?? (round.type?.name ?? '');
    final courseProvider = context.read<CourseProvider>();
    final courseObj = courseProvider.courses.firstWhere(
      (c) => c.id == round.courseId,
      orElse: () => Course(
        id: round.courseId,
        name: round.courseId,
        nameLc: round.courseId.toLowerCase(),
        creator: round.uid,
        createdAt: round.startTime,
      ),
    );
    final layoutName = layout?.name ?? round.layoutId;
    final courseName = courseObj.name;
    final coursePar = layout?.parTotal ?? round.totalParSnapshot;

    final holes = List<int>.generate(
      layout?.holeCount ?? round.holeCountSnapshot,
      (i) => i + 1,
    );
    final scores = _holeScores(holes);
    final putts = round.putts?.values.expand((l) => l) ?? <RoundPutt>[];
    final c1xPutts = putts.where((p) => p.dstIndex >= 2 && p.dstIndex <= 4);
    final c1x = c1xPutts.length;
    final c1xHits = c1xPutts.where((p) => p.hit).length;
    final c2Putts = putts.where((p) => p.dstIndex == 5 || p.dstIndex == 6);
    final c2 = c2Putts.length;
    final c2Hits = c2Putts.where((p) => p.hit).length;
    int puttingScore = 0;
    for (final p in putts) {
      puttingScore += p.hit ? hitPoints(p.dstIndex) : missPenalty(p.dstIndex);
    }
    final throws = scores.fold<int>(0, (sum, s) => sum + (s ?? 0));
    final score = throws - coursePar;

    final segments = <List<int>>[];
    for (var i = 0; i < holes.length; i += 9) {
      segments.add(holes.skip(i).take(9).toList());
    }

    return Card(
      margin: EdgeInsets.zero,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(10),
          gradient: LinearGradient(
            colors: colors,
            begin: Alignment.center,
            end: Alignment.bottomCenter,
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: context.appColors.surfaceMutedStrong,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(icon, size: 20),
                      const HorizontalGap.tiny(),
                      AppText.bodySmall(typeTitle, fontWeight: FontWeight.bold),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: context.appColors.surfaceMutedStrong,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: AppText.bodySmall(
                    'Score: $throws ($score)',
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2.0),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      AppText.bodySmall(
                        courseName,
                        fontWeight: FontWeight.bold,
                      ),
                      AppText.bodySmall(layoutName),
                    ],
                  ),
                  AppText.bodySmall('Par $coursePar'),
                ],
              ),
            ),
            const VerticalGap.small(),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _stat(
                  context,
                  '${c1x == 0 ? 0 : ((c1xHits / c1x) * 100).round()}%',
                  'C1x',
                ),
                _stat(
                  context,
                  '${c2 == 0 ? 0 : ((c2Hits / c2) * 100).round()}%',
                  'C2',
                ),
                _stat(context, '$puttingScore', 'PUTT SCORE'),
              ],
            ),
            const VerticalGap.small(),
            Align(
              alignment: Alignment.center,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  AppText.bodySmall(
                    displayName,
                    fontWeight: FontWeight.bold,
                    color: context.appColors.onSecondary,
                  ),
                  if (country.isNotEmpty) ...[
                    const HorizontalGap.small(),
                    AppText.heading2(getCountryFlag(country)),
                  ],
                  if (pdgaNumber.isNotEmpty) ...[
                    const HorizontalGap.small(),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 4,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(50),
                        gradient: const LinearGradient(
                          colors: [kPdgaBlueC, kPdgaGreenC],
                        ),
                      ),
                      child: AppText.bodySmall(
                        '#$pdgaNumber',
                        fontWeight: FontWeight.bold,
                        color: context.appColors.onSecondary,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const VerticalGap.small(),
            Align(
              alignment: Alignment.center,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(50),
                    child: Image.asset(
                      'assets/images/dgp_logo.png',
                      height: 24,
                    ),
                  ),
                  const HorizontalGap.tiny(),
                  AppText.bodySmall(
                    'dgputt.app',
                    fontWeight: FontWeight.bold,
                    color: context.appColors.onSecondary,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
