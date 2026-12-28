import 'package:dgputt/models/custom_game.dart';
import 'package:dgputt/models/custom_game_color.dart';
import 'package:dgputt/models/custom_game_icon.dart';
import 'package:dgputt/models/format_config.dart';
import 'package:dgputt/models/station_variant.dart';
import 'package:dgputt/services/custom_game/custom_game_service.dart';
import 'package:dgputt/services/data/recap_service.dart';
import 'package:dgputt/services/league/practice_putts_service.dart';
import 'package:dgputt/utils/custom_game_round.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final CustomGame game = CustomGame.draft()
      .withName('Garage ladder')
      .copyWith(id: 'g1', icon: CustomGameIcon.ladder);

  test('a played round is named after the game', () {
    final own = customGameOfRound(customGameRoundFields(game), const []);
    expect(own?.id, 'g1');
    expect(own?.name, 'Garage ladder');
    expect(own?.icon, CustomGameIcon.ladder);
  });

  test('older rounds follow a game that got a new name and icon', () {
    final now = game.withName('Basement').copyWith(icon: CustomGameIcon.home);
    final own = customGameOfRound(customGameRoundFields(game), [now]);
    expect(own?.name, 'Basement');
    expect(own?.icon, CustomGameIcon.home);
  });

  test('other rounds are not own games', () {
    expect(customGameOfRound({'game': 'stormputt'}, [game]), isNull);
    expect(countsInTotals({'game': 'stormputt'}), isTrue);
  });

  test('a round is marked only when it stays out of the totals', () {
    expect(countsInTotals(customGameRoundFields(game)), isTrue);
    expect(
      customGameRoundFields(game).containsKey(countInTotalsField),
      isFalse,
    );
    expect(
      countsInTotals(
        customGameRoundFields(game.copyWith(countInTotals: false)),
      ),
      isFalse,
    );
  });

  test('icon and totals choice survive being stored', () {
    final doc = CustomGameService.toDoc(
      game.copyWith(countInTotals: false, description: 'Warm-up'),
    );
    final read = CustomGameService.fromDoc('g1', doc);
    expect(read.description, 'Warm-up');
    expect(
      CustomGameService.fromDoc(
        'g1',
        {...doc}..remove('description'),
      ).description,
      isEmpty,
    );
    expect(read.icon, CustomGameIcon.ladder);
    expect(read.countInTotals, isFalse);
  });

  test('the colour follows the game, and is kept when it is deleted', () {
    final red = game.copyWith(color: CustomGameColor.red);
    final round = customGameRoundFields(red);
    expect(customGameOfRound(round, const [])?.color, CustomGameColor.red);
    final now = red.copyWith(color: CustomGameColor.teal);
    expect(customGameOfRound(round, [now])?.color, CustomGameColor.teal);
    final doc = CustomGameService.toDoc(red);
    expect(CustomGameService.fromDoc('g1', doc).color, CustomGameColor.red);
    expect(
      CustomGameService.fromDoc('g1', doc..remove('color')).color,
      CustomGameColor.blue,
    );
  });

  test('with one life every putting choice is the same game', () {
    CustomGame survival(int lives, SurvivalPutting putting) => game
        .copyWith(
          config: game.config.copyWith(
            roundEnd: RoundEnd.survival,
            survivalLivesStyle: SurvivalLivesStyle.count,
            survivalLives: lives,
            survivalPutting: putting,
          ),
        )
        .simplified();
    Set<String> ids(int lives) => {
      for (final putting in SurvivalPutting.values)
        StationVariant.idFor(survival(lives, putting).config),
    };
    expect(ids(1), hasLength(1));
    expect(ids(2), hasLength(3));
  });

  test('games saved before there were icons still open', () {
    final doc = CustomGameService.toDoc(game)
      ..remove('icon')
      ..remove('countInTotals');
    final read = CustomGameService.fromDoc('g1', doc);
    expect(read.icon, CustomGameIcon.golf);
    expect(read.countInTotals, isTrue);
  });

  test(
    'rounds outside the totals are left out of recaps and practice putts',
    () {
      final now = DateTime(2026, 12, 25, 12);
      Map<String, Object?> round({required bool counts}) => {
        'dateTime': now.toIso8601String(),
        'putts': 400,
        'hits': 300,
        'hitsPerDst': [300],
        'puttsPerDst': [400],
        if (!counts) countInTotalsField: false,
      };
      final rounds = {'a': round(counts: true), 'b': round(counts: false)};
      expect(PracticePuttsService.parse(rounds), hasLength(1));
      expect(
        const RecapService()
            .buildForDay(
              rounds: rounds,
              totalUserData: null,
              dst: const ['4m'],
              date: now,
            )
            ?.putts,
        400,
      );
    },
  );
}
