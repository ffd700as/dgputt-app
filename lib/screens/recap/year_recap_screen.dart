import 'package:dgputt/components/games/share/share_flag.dart';
import 'package:dgputt/components/games/share/share_sheet.dart';
import 'package:dgputt/components/games/share/year_recap_card.dart';
import 'package:dgputt/components/progress/recap_dialog.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/models/league_season_recap.dart';
import 'package:dgputt/models/recap.dart';
import 'package:dgputt/screens/recap/widgets/year_recap_circle_page.dart';
import 'package:dgputt/screens/recap/widgets/year_recap_days_page.dart';
import 'package:dgputt/screens/recap/widgets/year_recap_distances_page.dart';
import 'package:dgputt/screens/recap/widgets/year_recap_games_page.dart';
import 'package:dgputt/screens/recap/widgets/year_recap_league_page.dart';
import 'package:dgputt/screens/recap/widgets/year_recap_months_page.dart';
import 'package:dgputt/screens/recap/widgets/year_recap_overview_page.dart';
import 'package:dgputt/screens/recap/widgets/year_recap_summary_page.dart';
import 'package:dgputt/services/league/league_season_recap_service.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// The yearly recap: full-screen pages to swipe or tap through, each in a
/// color of its own, ending on the summary that can be shared.
///
/// Pages without anything to tell are left out.
class YearRecapScreen extends StatefulWidget {
  const YearRecapScreen({
    super.key,
    required this.recap,
    this.loadLeagueSeasons = _loadLeagueSeasons,
  });

  /// A recap with [Recap.year] set.
  final Recap recap;

  /// The league seasons the player finished in a year.
  final Future<List<LeagueSeasonRecap>> Function(int year) loadLeagueSeasons;

  static Future<List<LeagueSeasonRecap>> _loadLeagueSeasons(int year) =>
      const LeagueSeasonRecapService().load(year);

  static Future<void> show(BuildContext context, Recap recap) =>
      Navigator.of(context).push<void>(
        MaterialPageRoute(
          fullscreenDialog: true,
          builder: (_) => YearRecapScreen(recap: recap),
        ),
      );

  @override
  State<YearRecapScreen> createState() => _YearRecapScreenState();
}

class _YearRecapScreenState extends State<YearRecapScreen> {
  static const Duration _turn = Duration(milliseconds: 300);

  /// Keeps the pages a readable width on a tablet.
  static const double _maxContentWidth = 480;

  final PageController _controller = PageController();
  int _page = 0;
  String _flag = '';
  List<LeagueSeasonRecap> _leagueSeasons = const [];

  @override
  void initState() {
    super.initState();
    _loadFlag();
    _loadLeagues();
  }

  /// League results take a moment to read, so the recap opens without them and
  /// their page joins when it is ready. The recap is whole without it, so a
  /// failed read is not worth an error.
  Future<void> _loadLeagues() async {
    final List<LeagueSeasonRecap> seasons;
    try {
      seasons = await widget.loadLeagueSeasons(widget.recap.start.year);
    } catch (error) {
      debugPrint('Yearly recap: league seasons not loaded: $error');
      return;
    }
    if (!mounted || seasons.isEmpty) return;
    // It goes in before the last page. A player already there stays there.
    final isOnLast = _page == _pages(context).length - 1;
    setState(() {
      _leagueSeasons = seasons;
      if (isOnLast) _page++;
    });
    if (isOnLast) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_controller.hasClients) _controller.jumpToPage(_page);
      });
    }
  }

  Future<void> _loadFlag() async {
    final flag = await loadShareFlag(context);
    if (mounted) setState(() => _flag = flag);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _share() => ShareSheet.forCard(
    context,
    card: YearRecapCard(recap: widget.recap, flag: _flag),
    backgroundAsset: RecapDialog.backgroundAsset,
    cardWidthFactor: RecapDialog.cardWidthFactor,
  );

  /// The left third goes back, the rest goes on.
  void _onTapUp(TapUpDetails details, double width, int pageCount) {
    final next = details.localPosition.dx < width / 3 ? _page - 1 : _page + 1;
    if (next < 0 || next >= pageCount) return;
    _controller.animateToPage(next, duration: _turn, curve: Curves.easeInOut);
  }

  List<({Color color, Widget child})> _pages(BuildContext context) {
    final recap = widget.recap;
    final year = recap.year!;
    final colors = context.appColors;
    return [
      (color: colors.primary, child: YearRecapOverviewPage(recap: recap)),
      if (year.monthPutts.where((putts) => putts > 0).length > 1)
        (
          color: context.gameColors.survival,
          child: YearRecapMonthsPage(year: year),
        ),
      if (year.dayPutts.isNotEmpty)
        (
          color: colors.success,
          child: YearRecapDaysPage(year: year, start: recap.start),
        ),
      if (YearRecapCirclePage.hasContent(year))
        (
          color: context.gameColors.fifty,
          child: YearRecapCirclePage(year: year),
        ),
      if (recap.rows.isNotEmpty)
        (color: colors.secondary, child: YearRecapDistancesPage(recap: recap)),
      if (year.games.isNotEmpty)
        (color: colors.roundHighlight, child: YearRecapGamesPage(year: year)),
      if (_leagueSeasons.isNotEmpty)
        (
          color: context.gameColors.runsjo,
          child: YearRecapLeaguePage(seasons: _leagueSeasons),
        ),
      (
        color: colors.primary,
        child: YearRecapSummaryPage(recap: recap, onShare: _share),
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final pages = _pages(context);
    // There is no app bar to set the status bar's color.
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: Theme.of(context).brightness == Brightness.dark
          ? SystemUiOverlayStyle.light
          : SystemUiOverlayStyle.dark,
      child: Scaffold(
        backgroundColor: colors.background,
        body: AnimatedContainer(
          duration: _turn,
          color: Color.alphaBlend(
            pages[_page].color.withValues(alpha: 0.2),
            colors.background,
          ),
          child: SafeArea(
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                  child: _progress(context, pages.length),
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    IconButton(
                      tooltip: 'Share',
                      onPressed: _share,
                      icon: Icon(Icons.ios_share, color: colors.textPrimary),
                    ),
                    IconButton(
                      tooltip: 'Close',
                      onPressed: () => Navigator.of(context).pop(),
                      icon: Icon(Icons.close, color: colors.textPrimary),
                    ),
                  ],
                ),
                Expanded(
                  child: LayoutBuilder(
                    builder: (context, constraints) => GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      excludeFromSemantics: true,
                      onTapUp: (details) =>
                          _onTapUp(details, constraints.maxWidth, pages.length),
                      child: PageView(
                        controller: _controller,
                        onPageChanged: (page) => setState(() => _page = page),
                        children: [
                          for (final page in pages)
                            _scrollable(context, constraints, page.child),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Centers a page that fits, and scrolls one that doesn't: a small phone, or
  /// large text.
  Widget _scrollable(
    BuildContext context,
    BoxConstraints constraints,
    Widget child,
  ) => SingleChildScrollView(
    child: ConstrainedBox(
      constraints: BoxConstraints(minHeight: constraints.maxHeight),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: _maxContentWidth),
          child: Padding(
            padding: context.appDimensions.paddingPage,
            child: child,
          ),
        ),
      ),
    ),
  );

  Widget _progress(BuildContext context, int pageCount) {
    final color = context.appColors.textPrimary;
    return Semantics(
      label: 'Page ${_page + 1} of $pageCount',
      child: Row(
        children: [
          for (var i = 0; i < pageCount; i++)
            Expanded(
              child: AnimatedContainer(
                duration: _turn,
                height: 4,
                margin: const EdgeInsets.symmetric(horizontal: 2),
                decoration: BoxDecoration(
                  color: i <= _page ? color : color.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
