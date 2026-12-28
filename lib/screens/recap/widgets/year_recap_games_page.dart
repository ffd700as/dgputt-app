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

/// The top game, rounds in the others, and the records set.
class YearRecapGamesPage extends StatelessWidget {
  const YearRecapGamesPage({super.key, required this.year});

  final YearRecap year;

  /// Games below the top one with a bar of their own; the rest are added up.
  static const int _maxGames = 4;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final top = year.games.first;
    final shown = year.games.skip(1).take(_maxGames).toList();
    final other =
        year.otherRounds +
        year.games
            .skip(1 + _maxGames)
            .fold<int>(0, (sum, game) => sum + game.rounds);
    final most = [top.rounds, other].reduce((a, b) => a > b ? a : b);
    final beaten = year.bests.any((best) => best.previous != null);
    return YearRecapPage(
      title: 'Your games',
      children: [
        YearRecapPanel(
          child: Column(
            children: [
              _icon(context, top.game.icon, top.game.color(context), size: 72),
              const VerticalGap.small(),
              AppText.heading1(top.game.name, fontWeight: FontWeight.bold),
              AppText.bodySmall(
                'your top game, ${_rounds(top.rounds)}',
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
        if (shown.isNotEmpty || other > 0)
          YearRecapPanel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AppText.bodySmall('${_rounds(year.rounds)} in all'),
                for (final game in shown)
                  _bar(
                    context,
                    game.game.icon,
                    game.game.name,
                    game.rounds,
                    game.rounds / most,
                    game.game.color(context),
                  ),
                if (other > 0)
                  _bar(
                    context,
                    Icons.more_horiz,
                    'Other',
                    other,
                    other / most,
                    colors.textMuted,
                  ),
              ],
            ),
          ),
        if (year.bests.isNotEmpty)
          YearRecapPanel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Icon(Icons.emoji_events, color: context.gameColors.froysa),
                    const HorizontalGap.small(),
                    Expanded(
                      child: AppText.body(
                        beaten ? 'New personal bests' : 'Your best scores',
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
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

  String _rounds(int count) =>
      '${recapNumber(count)} ${count == 1 ? 'round' : 'rounds'}';

  Widget _icon(
    BuildContext context,
    IconData icon,
    Color color, {
    required double size,
  }) => Container(
    width: size,
    height: size,
    alignment: Alignment.center,
    decoration: BoxDecoration(color: color, shape: BoxShape.circle),
    child: Icon(icon, size: size * 0.58, color: context.appColors.surface),
  );

  Widget _bar(
    BuildContext context,
    IconData icon,
    String name,
    int rounds,
    double share,
    Color color,
  ) => Padding(
    padding: const EdgeInsets.only(top: 8),
    child: Row(
      children: [
        _icon(context, icon, color, size: 32),
        const HorizontalGap.small(),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(child: AppText.body(name)),
                  AppText.body(
                    recapNumber(rounds),
                    fontWeight: FontWeight.bold,
                  ),
                ],
              ),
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
          ),
        ),
      ],
    ),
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
