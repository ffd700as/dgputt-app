import 'package:dgputt/components/progress/monthly_recap_dialog.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/horizontal_gap.dart';
import 'package:dgputt/models/monthly_recap.dart';
import 'package:dgputt/providers/progress_provider.dart';
import 'package:dgputt/services/data/monthly_recap_trigger.dart';
import 'package:dgputt/utils/monthly_recap_format.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// Entry point to the monthly recap from the progress tab - the way back to a
/// popup that only appears on its own once a month.
///
/// Covers the last completed month, the same one the popup shows. Renders
/// nothing at all when that month has too little putting to recap, so the tab
/// never carries a link to an empty screen.
class MonthlyRecapLink extends StatefulWidget {
  const MonthlyRecapLink({super.key});

  @override
  State<MonthlyRecapLink> createState() => _MonthlyRecapLinkState();
}

class _MonthlyRecapLinkState extends State<MonthlyRecapLink> {
  MonthlyRecap? _recap;

  /// The totals tree the current [_recap] was built from, so a tree that
  /// arrives later is recognised as something to rebuild against.
  Map<String, dynamic>? _builtFrom;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    if (!mounted) return;
    final recap = await const MonthlyRecapTrigger().load(
      context,
      month: MonthlyRecapTrigger.recapMonth(DateTime.now()),
    );
    if (!mounted) return;
    setState(() {
      _recap = recap;
      _builtFrom = context.read<ProgressProvider>().totalUserData;
    });
  }

  @override
  Widget build(BuildContext context) {
    // Watching the totals is what carries this on the free plan, where no
    // progress screen loads them: the month-turn popup and this link both read
    // on startup, and whichever one comes back empty needs the other's result
    // to rebuild against. Only a non-empty tree counts, so an account with no
    // stats settles instead of reloading on every notification.
    final totals = context.watch<ProgressProvider>().totalUserData;
    if (totals != null && totals.isNotEmpty && !identical(totals, _builtFrom)) {
      _builtFrom = totals;
      WidgetsBinding.instance.addPostFrameCallback((_) => _load());
    }

    final recap = _recap;
    if (recap == null) return const SizedBox.shrink();

    final colors = context.appColors;
    final dimensions = context.appDimensions;
    return Padding(
      padding: const EdgeInsets.all(8),
      child: Material(
        color: colors.primary.withValues(alpha: 0.2),
        borderRadius: BorderRadius.circular(dimensions.radiusCard),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => MonthlyRecapDialog.show(context, recap),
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
                        '${monthName(recap.month)} recap',
                        fontWeight: FontWeight.bold,
                      ),
                      AppText.bodySmall(
                        '${recap.putts} putts over ${recap.days} days',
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
