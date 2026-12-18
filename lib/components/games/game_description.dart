import 'package:dgputt/components/bottomsheet_scrollcontrolled.dart';
import 'package:dgputt/components/games/summary/summary_guide.dart';
import 'package:dgputt/providers/home_screen_provider.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';

/// The app bar's info button.
///
/// Shows how to play the game while it's being played - and, once the round
/// is over and [summaryGuide] is set, what the summary on screen is actually
/// saying instead. The rules stop being the useful thing to explain the
/// moment the round is scored.
class GameDescriptionSheet extends StatefulWidget {
  final int? index;

  /// Which summary screen is on display, or null while the game is live.
  final SummaryGuideKind? summaryGuide;

  /// The playing game's colour, for the guide's game-coloured entries.
  final Color? gameColor;

  const GameDescriptionSheet({
    super.key,
    this.index,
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

    return IconButton(
      icon: const Icon(Icons.info_outline),
      tooltip: 'How to play',
      onPressed: () {
        bottomSheetScrollcontrolled(
          context: context,
          header: 'How to play ${games[widget.index!].title}',
          height: 0.6,
          content: [
            SizedBox(
              width: 100,
              child: ListView.builder(
                shrinkWrap: true,
                itemCount: games[widget.index!].description.length,
                itemBuilder: (context, index) {
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 8.0),
                    child: Row(
                      children: [
                        Container(
                          width: 20,
                          height: 20,
                          alignment: Alignment.center,
                          margin: const EdgeInsets.only(right: 8),
                          decoration: BoxDecoration(
                            color: context.appColors.primary,
                            shape: BoxShape.circle,
                          ),
                          child: AppText.bodySmall('${index + 1}'),
                        ),
                        Flexible(
                          child: AppText.bodySmall(
                            games[widget.index!].description[index],
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ],
        );
      },
    );
  }
}
