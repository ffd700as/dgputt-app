import 'package:dgputt/components/games/share/recap_card.dart';
import 'package:dgputt/components/games/share/recap_parts.dart';
import 'package:dgputt/components/games/share/share_sheet.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/models/entitlement.dart';
import 'package:dgputt/models/recap.dart';
import 'package:dgputt/utils/recap_format.dart';
import 'package:dgputt/providers/profile_provider.dart';
import 'package:dgputt/providers/revenuecat_provider.dart';
import 'package:dgputt/screens/paywall/subscribe_body.dart';
import 'package:dgputt/services/countries/countries.dart';
import 'package:dgputt/services/data/db_service.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// A recap, shown when its period calls for it (see `RecapTrigger`) and
/// reachable from the progress tab.
///
/// App-themed rather than a preview of the share card: this is something to
/// read in the app, in the reader's own light/dark theme and text size. The
/// headline is drawn from the same [recap_parts] the card uses, at a
/// scale derived from the card's own type - so the title badge, the putt count
/// and the activity line hold the same relationship to each other here as they do
/// in the exported image. The share icon hands the same numbers to the share
/// flow, where they're drawn as the fixed [RecapCard].
class RecapDialog extends StatefulWidget {
  const RecapDialog({super.key, required this.recap});

  final Recap recap;

  /// The recap background artwork, used in place of the standard one.
  static const String backgroundAsset = 'assets/images/recap_background.jpg';

  /// The recap card is denser than a session card, so it's given more of the
  /// story canvas.
  static const double cardWidthFactor = 0.90;

  /// Size of the title badge here, which sets the whole headline scale.
  static const double _titleFontSize = 24;

  /// Factor taking the card's 1080px type down to dialog size, applied to every
  /// shared part at once.
  static const double _scale = _titleFontSize / RecapType.title;

  static Future<void> show(BuildContext context, Recap recap) {
    return showDialog<void>(
      context: context,
      builder: (_) => RecapDialog(recap: recap),
    );
  }

  @override
  State<RecapDialog> createState() => _RecapDialogState();
}

class _RecapDialogState extends State<RecapDialog> {
  /// Nationality flag for the share card. Resolved here rather than at share
  /// time for the same reason the game sessions resolve it up front: the
  /// profile provider fills `country` from an async fetch, so a card built the
  /// instant the icon is tapped could miss it.
  String _flag = '';

  @override
  void initState() {
    super.initState();
    _loadFlag();
  }

  Future<void> _loadFlag() async {
    final profileCountry = context.read<ProfileProvider>().country;
    final country = (profileCountry != null && profileCountry.isNotEmpty)
        ? profileCountry
        : await DbService().fetchUserCountry();
    if (!mounted) return;
    setState(() => _flag = getCountryFlag(country ?? ''));
  }

  Future<void> _share() {
    return ShareSheet.forCard(
      context,
      card: RecapCard(recap: widget.recap, flag: _flag),
      backgroundAsset: RecapDialog.backgroundAsset,
      cardWidthFactor: RecapDialog.cardWidthFactor,
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final dimensions = context.appDimensions;
    final entitlement = context.watch<RevenueCatProvider>().entitlement;

    return Dialog(
      backgroundColor: colors.background,
      insetPadding: dimensions.paddingCard,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(dimensions.radiusCard),
      ),
      child: SingleChildScrollView(
        padding: dimensions.paddingCard,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                IconButton(
                  tooltip: 'Share',
                  onPressed: _share,
                  icon: Icon(Icons.ios_share, color: colors.secondary),
                ),
                IconButton(
                  tooltip: 'Close',
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
            // Scale-down rather than wrap when the viewer runs large text: the
            // pills are one line by design, and shrinking keeps their shape.
            _fitted(
              RecapTitlePill(recap: widget.recap, scale: RecapDialog._scale),
            ),
            const VerticalGap.large(),
            RecapHeadline(recap: widget.recap, scale: RecapDialog._scale),
            const VerticalGap.medium(),
            _fitted(
              RecapActivityPill(recap: widget.recap, scale: RecapDialog._scale),
            ),
            const VerticalGap.large(),
            _table(context),
            if (entitlement != Entitlement.fullAccess) ...[
              const VerticalGap.large(),
              Divider(color: colors.surfaceMutedStrong),
              const VerticalGap.small(),
              AppText.body(
                'This is the short version. Unlock the full picture - every '
                'distance, every month, and how your putting is trending.',
                textAlign: TextAlign.center,
              ),
              const VerticalGap.medium(),
              const SubscribeBody(onlyButton: true),
            ],
          ],
        ),
      ),
    );
  }

  Widget _fitted(Widget child) => Center(
    child: FittedBox(fit: BoxFit.scaleDown, child: child),
  );

  /// The distance breakdown in the app's own typography, so it scales with the
  /// reader's text-size setting - where the card's table is fixed px.
  Widget _table(BuildContext context) {
    final colors = context.appColors;
    final comparison = widget.recap.comparisonLabel;
    return Column(
      children: [
        RecapTableRow(
          distance: AppText.label('DISTANCE'),
          putts: AppText.label('PUTTS', textAlign: TextAlign.right),
          hitPct: AppText.label('HIT %', textAlign: TextAlign.right),
          // The narrowest column: shrink rather than wrap.
          delta: comparison == null
              ? null
              : FittedBox(
                  fit: BoxFit.scaleDown,
                  child: AppText.label(comparison),
                ),
        ),
        Divider(color: colors.surfaceMutedStrong),
        for (final row in widget.recap.rows) ...[
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: RecapTableRow(
              distance: AppText.body(row.distance, fontWeight: FontWeight.bold),
              putts: AppText.body(
                '${row.putts}',
                textAlign: TextAlign.right,
                fontWeight: FontWeight.bold,
              ),
              hitPct: AppText.body(
                '${row.hitPct.round()}%',
                textAlign: TextAlign.right,
                fontWeight: FontWeight.bold,
              ),
              delta: RecapChange.forHitPct(row.hitPctDelta),
            ),
          ),
          if (row != widget.recap.rows.last)
            Divider(height: 1, color: colors.surfaceMuted),
        ],
      ],
    );
  }
}
