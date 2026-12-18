import 'dart:async';

import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/carousel_indicator.dart';
import 'package:dgputt/design_system/section_header.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/models/league_models.dart';
import 'package:dgputt/providers/league/leagues_provider.dart';
import 'package:dgputt/screens/league/views/leagues/components/league_row.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// Featured leagues, shown one at a time across the full width.
///
/// With more than one featured league the card is swapped every
/// [_autoAdvanceInterval] with a vertical roll: the next card slides in from
/// the top while the previous one slides out of the bottom.
class FeaturedLeagues extends StatefulWidget {
  const FeaturedLeagues({super.key});

  @override
  State<FeaturedLeagues> createState() => _FeaturedLeaguesState();
}

class _FeaturedLeaguesState extends State<FeaturedLeagues> {
  static const Duration _autoAdvanceInterval = Duration(seconds: 20);
  static const Duration _rollDuration = Duration(milliseconds: 500);

  Timer? _autoAdvanceTimer;
  int _index = 0;
  int _count = 0;

  /// Key of the card currently on screen, so the transition builder can tell
  /// the incoming card from the outgoing one.
  Key? _currentKey;

  @override
  void dispose() {
    _autoAdvanceTimer?.cancel();
    super.dispose();
  }

  void _syncAutoAdvance(int count) {
    if (count <= 1) {
      _autoAdvanceTimer?.cancel();
      _autoAdvanceTimer = null;
      return;
    }
    _autoAdvanceTimer ??= Timer.periodic(_autoAdvanceInterval, _advance);
  }

  void _advance(Timer _) {
    if (!mounted || _count <= 1) return;
    setState(() => _index = (_index + 1) % _count);
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<LeaguesProvider>(
      builder: (context, provider, _) {
        final String searchTerm = provider.searchTerm.toLowerCase();
        // A followed league is already listed under Following, so it is left
        // out here rather than shown twice on the page.
        final List<LeagueInstance> featured =
            provider.leagues.where((league) {
              final bool isFeatured = league.isFeatured ?? false;
              final bool isFollowed = provider.favouriteLeagueIds.contains(
                league.id,
              );
              return isFeatured &&
                  !isFollowed &&
                  (league.title ?? '').toLowerCase().contains(searchTerm);
            }).toList()..sort(
              (a, b) => (a.title ?? '').toLowerCase().compareTo(
                (b.title ?? '').toLowerCase(),
              ),
            );

        if (featured.isEmpty) {
          _count = 0;
          _syncAutoAdvance(0);
          return const SizedBox.shrink();
        }

        if (featured.length != _count) {
          _count = featured.length;
          _syncAutoAdvance(_count);
        }
        if (_index >= _count) {
          _index = 0;
        }

        final LeagueInstance current = featured[_index];
        final Key cardKey = ValueKey<String>(current.id ?? '$_index');
        _currentKey = cardKey;

        final EdgeInsets pagePadding = context.appDimensions.paddingPage;
        final double textScale =
            MediaQuery.textScalerOf(context).scale(16) / 16;
        // Reserve room for the worst-case row; cards keep their own height.
        final double cardArea = 68.0 * textScale.clamp(1.0, 1.4);

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: EdgeInsets.symmetric(horizontal: pagePadding.left),
              child: const SectionHeader(title: 'Featured'),
            ),
            const VerticalGap.small(),
            Padding(
              padding: EdgeInsets.symmetric(horizontal: pagePadding.left),
              child: SizedBox(
                height: cardArea,
                child: ClipRect(
                  child: AnimatedSwitcher(
                    duration: _rollDuration,
                    switchInCurve: Curves.easeOutCubic,
                    switchOutCurve: Curves.easeInCubic,
                    layoutBuilder: (currentChild, previousChildren) {
                      return Stack(
                        alignment: Alignment.topCenter,
                        children: <Widget>[
                          ...previousChildren,
                          if (currentChild != null) currentChild,
                        ],
                      );
                    },
                    transitionBuilder: (child, animation) {
                      // The incoming card drops in from above; the outgoing
                      // one runs its animation in reverse and so falls out of
                      // the bottom.
                      final bool isIncoming = child.key == _currentKey;
                      final Tween<Offset> slide = Tween<Offset>(
                        begin: Offset(0, isIncoming ? -1 : 1),
                        end: Offset.zero,
                      );
                      return SlideTransition(
                        position: animation.drive(slide),
                        child: child,
                      );
                    },
                    child: KeyedSubtree(
                      key: cardKey,
                      child: LeagueRow(
                        league: current,
                        style: LeagueRowStyle.featured,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            if (featured.length > 1) ...[
              const VerticalGap.small(),
              CarouselIndicator(count: featured.length, activeIndex: _index),
            ],
          ],
        );
      },
    );
  }
}
