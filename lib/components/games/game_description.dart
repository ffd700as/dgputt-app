import 'package:dgputt/components/bottomsheet_scrollcontrolled.dart';
import 'package:dgputt/components/games/how_to_play_steps.dart';
import 'package:dgputt/components/games/summary/summary_guide.dart';
import 'package:dgputt/providers/home_screen_provider.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/vertical_gap.dart';

/// The app bar's info button.
///
/// Shows how to play the game while it's being played - and, once the round
/// is over and [summaryGuide] is set, what the summary on screen is actually
/// saying instead. The rules stop being the useful thing to explain the
/// moment the round is scored.
class GameDescriptionSheet extends StatefulWidget {
  /// The built-in game being played, or null with [steps].
  final int? index;

  /// How to play a game the player made, instead of [index].
  final List<String>? steps;

  /// The player's own words about their game, above [steps].
  final String? description;

  /// Which summary screen is on display, or null while the game is live.
  final SummaryGuideKind? summaryGuide;

  /// The playing game's colour, for the guide's game-coloured entries.
  final Color? gameColor;

  const GameDescriptionSheet({
    super.key,
    this.index,
    this.steps,
    this.description,
    this.summaryGuide,
    this.gameColor,
  });

  @override
  State<GameDescriptionSheet> createState() => _GameDescriptionSheetState();
}

class _GameDescriptionSheetState extends State<GameDescriptionSheet> {
  @override
  Widget build(BuildContext context) {
    final games = Provider.of<HomeScreenProvider>(context).games;
    final guide = widget.summaryGuide;

    if (guide != null) {
      return IconButton(
        icon: const Icon(Icons.info_outline),
        tooltip: SummaryGuide.title,
        onPressed: () {
          bottomSheetScrollcontrolled(
            context: context,
            header: SummaryGuide.title,
            height: 0.7,
            content: [
              SummaryGuideContent(
                entries: SummaryGuide.entriesFor(guide),
                gameColor: widget.gameColor ?? context.appColors.textPrimary,
              ),
            ],
          );
        },
      );
    }

    final own = widget.steps;
    final description = widget.description ?? '';
    return IconButton(
      icon: const Icon(Icons.info_outline),
      tooltip: 'How to play',
      onPressed: () {
        bottomSheetScrollcontrolled(
          context: context,
          header: own == null
              ? 'How to play ${games[widget.index!].title}'
              : 'How to play',
          height: 0.6,
          content: [
            if (description.isNotEmpty) ...[
              AppText.body(description),
              const VerticalGap.medium(),
            ],
            HowToPlaySteps(steps: own ?? games[widget.index!].description),
          ],
        );
      },
    );
  }
}
