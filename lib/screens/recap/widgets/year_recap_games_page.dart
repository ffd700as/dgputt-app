import 'package:dgputt/components/progress/variant_labels.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/horizontal_gap.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/models/game.dart';
import 'package:dgputt/models/year_recap.dart';
import 'package:dgputt/providers/setting_provider.dart';
import 'package:dgputt/screens/recap/widgets/year_recap_parts.dart';
import 'package:dgputt/utils/recap_format.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// Rounds per game, and the records set.
class YearRecapGamesPage extends StatelessWidget {
  const YearRecapGamesPage({super.key, required this.year});

  final YearRecap year;

  /// Games with a bar of their own; the rest are added up.
  static const int _maxGames = 5;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final shown = year.games.take(_maxGames).toList();
    final other =
        year.otherRounds +
        year.games
            .skip(_maxGames)
            .fold<int>(0, (sum, game) => sum + game.rounds);
    final most = shown.first.rounds > other ? shown.first.rounds : other;
    final beaten = year.bests.any((best) => best.previous != null);
    return YearRecapPage(
      title: 'Your games',
      children: [
        YearRecapPanel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AppText.bodySmall(
                '${recapNumber(year.rounds)} '
                '${year.rounds == 1 ? 'round' : 'rounds'}',
              ),
              for (final game in shown)
                _bar(
                  game.game.name,
                  game.rounds,
                  game.rounds / most,
                  game.game.color(context),
                ),
              if (other > 0)
                _bar('Other', other, other / most, colors.textMuted),
            ],
          ),
        ),
        if (year.bests.isNotEmpty)
          YearRecapPanel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AppText.body(
                  beaten ? 'New personal bests' : 'Your best scores',
                  fontWeight: FontWeight.bold,
                ),
                for (final best in year.bests) ...[
                  const VerticalGap.small(),
                  _best(context, best),
                ],
              ],
            ),
          ),
      ],
    );
  }

  Widget _bar(String name, int rounds, double share, Color color) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const VerticalGap.small(),
      Row(
        children: [
          Expanded(child: AppText.body(name)),
          AppText.body(recapNumber(rounds), fontWeight: FontWeight.bold),
        ],
      ),
      const VerticalGap.tiny(),
      FractionallySizedBox(
        alignment: Alignment.centerLeft,
        widthFactor: share,
        child: Container(
          height: 8,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(4),
          ),
        ),
      ),
    ],
  );

  Widget _best(BuildContext context, YearRecapBest best) => Row(
    children: [
      Expanded(child: AppText.body(_name(context, best))),
      if (best.previous != null) ...[
        AppText.bodySmall(
          '${best.previous}',
          color: context.appColors.textMuted,
        ),
        const HorizontalGap.tiny(),
        Icon(
          Icons.arrow_forward,
          size: 14,
          color: context.appColors.textMuted,
          semanticLabel: 'to',
        ),
        const HorizontalGap.tiny(),
      ],
      AppText.body('${best.score}', fontWeight: FontWeight.bold),
    ],
  );

  /// The game with the setup it was played at, e.g. `Twenty 7m`.
  String _name(BuildContext context, YearRecapBest best) {
    if (best.setup.isEmpty) return best.game.name;
    // Its labels repeat the game's name.
    if (best.game.type == GameType.stormputt) {
      return '${best.game.name} ${best.setup}';
    }
    final dst = context.read<SettingsProvider>().dst;
    final setup = getVariantLabels(best.game.key, dst)[best.setup];
    return setup == null ? best.game.name : '${best.game.name} $setup';
  }
}
