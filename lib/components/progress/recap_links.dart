import 'dart:async';

import 'package:dgputt/components/progress/recap_dialog.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/horizontal_gap.dart';
import 'package:dgputt/models/recap.dart';
import 'package:dgputt/providers/progress_provider.dart';
import 'package:dgputt/services/data/recap_trigger.dart';
import 'package:dgputt/utils/recap_format.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// Entry points to the recaps from the progress tab - the way back to popups
/// that only appear on their own once per period.
///
/// Offers the same recaps the popups show (see [RecapTrigger]): today's, then
/// last year's through January, then last month's. Renders nothing
/// for a period with too little putting to recap, so the tab never carries a
/// link to an empty screen.
class RecapLinks extends StatefulWidget {
  const RecapLinks({super.key});

  @override
  State<RecapLinks> createState() => _RecapLinksState();
}

class _RecapLinksState extends State<RecapLinks> with WidgetsBindingObserver {
  Recap? _today;
  List<Recap> _finished = const [];

  /// The day the recaps were loaded for. They are only good for that day.
  DateTime _day = RecapPeriod.day.startOf(DateTime.now());
  Timer? _midnight;

  /// The totals tree the current recaps were built from, so a tree that
  /// arrives later is recognised as something to rebuild against.
  Map<String, dynamic>? _builtFrom;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _midnight?.cancel();
    super.dispose();
  }

  /// A timer doesn't run while the app is suspended, so a day that turned in
  /// the background is caught here.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _loadIfDayTurned();
  }

  void _loadIfDayTurned() {
    if (RecapPeriod.day.startOf(DateTime.now()) != _day) _load();
  }

  Future<void> _load() async {
    if (!mounted) return;
    final now = DateTime.now();
    final day = RecapPeriod.day.startOf(now);
    if (day != _day) {
      // Yesterday's recaps go at once, not when their replacements arrive.
      setState(() {
        _day = day;
        _today = null;
        _finished = const [];
      });
    }
    _midnight?.cancel();
    _midnight = Timer(
      RecapPeriod.day.before(now, back: -1).difference(now),
      _loadIfDayTurned,
    );

    const trigger = RecapTrigger();
    // Side by side, so a slow read of today's rounds doesn't hold the others.
    await Future.wait([
      trigger.loadToday(context, now: now).then((recap) {
        if (mounted && day == _day) setState(() => _today = recap);
      }),
      trigger.loadFinished(context, now: now).then((recaps) {
        if (!mounted || day != _day) return;
        setState(() {
          _finished = recaps;
          _builtFrom = context.read<ProgressProvider>().totalUserData;
        });
      }),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    // Watching the totals is what carries this on the free plan, where no
    // progress screen loads them: the popups and these links both read on
    // startup, and whichever one comes back empty needs the other's result to
    // rebuild against. Only a non-empty tree counts, so an account with no
    // stats settles instead of reloading on every notification.
    final totals = context.watch<ProgressProvider>().totalUserData;
    if (totals != null && totals.isNotEmpty && !identical(totals, _builtFrom)) {
      _builtFrom = totals;
      WidgetsBinding.instance.addPostFrameCallback((_) => _load());
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final recap in [?_today, ..._finished]) RecapLink(recap: recap),
      ],
    );
  }
}

/// One tappable recap in [RecapLinks].
class RecapLink extends StatelessWidget {
  const RecapLink({super.key, required this.recap});

  final Recap recap;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final dimensions = context.appDimensions;
    return Padding(
      padding: const EdgeInsets.all(8),
      child: Material(
        color: colors.primary.withValues(alpha: 0.2),
        borderRadius: BorderRadius.circular(dimensions.radiusCard),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => RecapDialog.show(context, recap),
          child: Padding(
            padding: dimensions.paddingCard,
            child: Row(
              children: [
                Icon(Icons.calendar_month, color: colors.secondary),
                const HorizontalGap.medium(),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      AppText.body(
                        recap.period == RecapPeriod.day
                            ? "Today's recap"
                            : recap.title,
                        fontWeight: FontWeight.bold,
                      ),
                      AppText.bodySmall(
                        '${recap.putts} putts over ${recap.activityCount}',
                      ),
                    ],
                  ),
                ),
                Icon(Icons.chevron_right, color: colors.textMuted),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
