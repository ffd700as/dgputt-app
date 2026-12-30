import 'dart:convert';
import 'dart:io';

import 'package:dgputt/components/games/score_buttons.dart';
import 'package:dgputt/models/experiment.dart';
import 'package:dgputt/models/putter.dart';
import 'package:dgputt/providers/putting_lab/experiment_setup_provider.dart';
import 'package:dgputt/providers/putting_lab/putting_lab_provider.dart';
import 'package:dgputt/screens/putting_lab/putting_lab_screen.dart';
import 'package:dgputt/screens/putting_lab/widgets/battle_row.dart';
import 'package:dgputt/screens/putting_lab/widgets/setup_options.dart';
import 'package:dgputt/services/putting_lab/distance_advice.dart';
import 'package:dgputt/services/putting_lab/putter_battle.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../helpers/fake_event_database.dart';
import '../../helpers/lab_app.dart';

void main() {
  final Object? catalog = jsonDecode(
    File('tool/putter_catalog.json').readAsStringSync(),
  );
  const List<String> molds = [
    'discraft-luna',
    'innova-aviar',
    'axiom-envy',
    'gateway-wizard',
    'dynamic-discs-judge',
    'discmania-p2',
    'latitude-64-pure',
    'latitude-64-keystone',
    'kastaplast-berg',
    'innova-dart',
    'westside-discs-harp',
  ];

  setUpAll(loadLabFonts);

  late FakeEventDatabase database;
  late ExperimentSetupProvider setup;

  void own(int count) {
    final Map all = (catalog! as Map)['molds'] as Map;
    for (int i = 0; i < count; i++) {
      database.write('_putters/me/p$i', {
        'mold': molds[i],
        'plastic': ((all[molds[i]] as Map)['plastics'] as List).first,
        'createdAt': i + 1,
      });
    }
  }

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    database = FakeEventDatabase()..write('_putterCatalog', catalog);
  });

  Future<void> open(
    WidgetTester tester, {
    Size size = const Size(390, 844),
    double textScale = 1,
    Object? stats,
    bool pickAll = true,
  }) async {
    if (stats != null) database.write('_totalStats/user/me', stats);
    await pumpLab(
      tester,
      database: database,
      size: size,
      textScale: textScale,
      home: const PuttingLabScreen(),
    );
    await tester.tap(find.text('New experiment'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Battle'));
    await tester.tap(find.text('Battle'));
    await tester.pumpAndSettle();
    setup = tester.widget<SetupOptions>(find.byType(SetupOptions)).setup;
    if (!pickAll) return;
    for (final (int i, Putter p)
        in setup.lab.putters.take(LabExperiment.maxOptions).indexed) {
      if (i == setup.rows.length) setup.add();
      setup.change(setup.rows[i], p.id);
    }
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, String text) async {
    await tester.ensureVisible(find.text(text));
    await tester.pumpAndSettle();
    await tester.tap(find.text(text));
    await tester.pumpAndSettle();
    // Rows can't be tapped until they have stopped moving.
    await tester.pump(const Duration(milliseconds: 100));
  }

  Map<String, Object?> record(Map<int, (int, int)> hitsAndPutts) => {
    'hitsPerDst': [for (int i = 0; i < 12; i++) hitsAndPutts[i]?.$1 ?? 0],
    'puttsPerDst': [for (int i = 0; i < 12; i++) hitsAndPutts[i]?.$2 ?? 0],
  };

  Finder row(String mold) =>
      find.ancestor(of: find.text(mold), matching: find.byType(BattleRow));

  double top(WidgetTester tester, String mold) =>
      tester.getTopLeft(row(mold)).dy;

  testWidgets('from no putters to a champion that is saved', (tester) async {
    await open(tester);
    expect(find.text('Pick a putter for every option.'), findsOneWidget);
    expect(find.text('Pick one'), findsNWidgets(2));
    await tap(tester, 'Add an option');

    for (final (int i, (String search, String mold, String plastic)) in [
      ('luna', 'Luna', 'Jawbreaker'),
      ('aviar innova', 'Aviar', 'DX'),
      ('judge', 'Judge', 'Classic'),
    ].indexed) {
      await openOption(tester, i);
      await tap(tester, 'Add a putter');
      await tester.enterText(find.byType(TextField), search);
      await tester.pumpAndSettle();
      await tap(tester, mold);
      await tester.enterText(find.byType(TextField), plastic);
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ListTile, plastic).first);
      await tester.pumpAndSettle();
      expect(find.text('$mold $plastic'), findsOneWidget);
    }
    for (int i = 0; i < 3; i++) {
      await tester.ensureVisible(find.byTooltip('Fewer rounds'));
      await tester.tap(find.byTooltip('Fewer rounds'));
      await tester.pumpAndSettle();
    }
    expect(find.text('15 putts'), findsOneWidget);

    await tap(tester, 'Start the battle');
    expect(find.text('round 1 of 5'), findsOneWidget);
    for (int i = 0; i < 5; i++) {
      await tap(tester, 'Luna');
      if (i.isEven) await tap(tester, 'Aviar');
      expect(find.text('Save, ${i.isEven ? 2 : 1} missed'), findsOneWidget);
      await tap(tester, 'Save, ${i.isEven ? 2 : 1} missed');
    }
    expect(top(tester, 'Judge'), lessThan(top(tester, 'Aviar')));
    expect(top(tester, 'Aviar'), lessThan(top(tester, 'Luna')));

    await tap(tester, 'See the champion');
    expect(find.text('Judge is champion'), findsOneWidget);
    expect(find.textContaining('5 of 5 from'), findsOneWidget);
    final Map battles = database.read('_puttLab/me/battles')! as Map;
    expect(battles.length, 1);
    final Map putters = (battles.values.single as Map)['putters'] as Map;
    expect(putters.values.toList()..sort(), [0, 2, 5]);

    // On unless switched off.
    final Map rounds = database.read('_dgputt2/me')! as Map;
    expect((rounds.values.single as Map)['putts'], 15);
    expect((rounds.values.single as Map)['hits'], 7);

    await tap(tester, 'Defend the title');
    expect(find.text('round 1 of 5'), findsOneWidget);
  });

  testWidgets('rows hold still until the bars are done, and ignore taps', (
    tester,
  ) async {
    own(3);
    await open(tester);
    await tap(tester, 'Start the battle');
    await tap(tester, 'Luna');
    final double before = top(tester, 'Luna');
    await tester.tap(find.text('Save, 1 missed'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(top(tester, 'Luna'), before);
    await tester.tap(row('Aviar'), warnIfMissed: false);
    await tester.tap(find.text('Save, all in'));
    await tester.pumpAndSettle();
    expect(top(tester, 'Luna'), greaterThan(before));
    expect(find.text('round 2 of 20'), findsOneWidget);
    expect(find.text('Save, all in'), findsOneWidget);
  });

  testWidgets('undo, and finish early with a shared title', (tester) async {
    own(3);
    await open(tester);
    await tap(tester, 'Start the battle');
    await tap(tester, 'Luna');
    await tap(tester, 'Save, 1 missed');
    await tap(tester, 'Undo round');
    expect(find.text('round 1 of 20'), findsOneWidget);
    expect(find.text('Save, 1 missed'), findsOneWidget);
    await tap(tester, 'Save, 1 missed');
    await tap(tester, 'Exit');
    await tap(tester, 'Finish battle');
    expect(find.text('Aviar and Envy share the title'), findsOneWidget);
    await tap(tester, 'Done');
    expect(find.text('putting lab'), findsOneWidget);
  });

  testWidgets('back asks first, and leaves for the overview', (tester) async {
    own(3);
    await open(tester);
    Future<void> back() async {
      await tester.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
    }

    // Nothing to lose before the first round.
    await tap(tester, 'Start the battle');
    await back();
    expect(find.text('putting lab'), findsOneWidget);

    await open(tester);
    await tap(tester, 'Start the battle');
    await tap(tester, 'Save, all in');
    await back();
    await tap(tester, 'Keep putting');
    expect(find.text('round 2 of 20'), findsOneWidget);
    await back();
    await tap(tester, 'Exit and come back later');
    expect(find.text('putting lab'), findsOneWidget);
    expect(find.textContaining('3 putters, 1 of 20 rounds'), findsOneWidget);
    expect(database.read('_puttLab'), isNull);
  });

  /// Putting Lab as after a restart, with whatever is on the phone.
  Future<void> openLab(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await pumpLab(tester, database: database, home: const PuttingLabScreen());
  }

  testWidgets('a battle can be left and finished later', (tester) async {
    own(3);
    await open(tester);
    await tap(tester, 'Start the battle');
    await tap(tester, 'Luna');
    await tap(tester, 'Save, 1 missed');
    await tap(tester, 'Aviar');
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    await tap(tester, 'Exit and come back later');
    expect(database.read('_puttLab'), isNull);

    await openLab(tester);
    expect(find.textContaining('3 putters, 1 of 20 rounds'), findsOneWidget);
    expect(find.text('2 putters share the lead'), findsOneWidget);
    await tap(tester, '2 putters share the lead');
    // Even the tap of the round under way is still there, and undo works.
    expect(find.text('round 2 of 20'), findsOneWidget);
    expect(find.text('Save, 1 missed'), findsOneWidget);
    await tap(tester, 'Undo round');
    expect(find.text('round 1 of 20'), findsOneWidget);
    await tap(tester, 'Save, 1 missed');
    await tap(tester, 'Aviar');
    await tap(tester, 'Save, 1 missed');
    await tap(tester, 'Exit');
    await tap(tester, 'Finish battle');
    expect(find.text('Envy is champion'), findsOneWidget);
    expect((database.read('_puttLab/me/battles')! as Map).length, 1);
    await tap(tester, 'Done');
    expect(find.textContaining('of 20 rounds'), findsNothing);

    await tap(tester, 'Finished');
    expect(find.text('Envy is champion'), findsOneWidget);
    await openLab(tester);
    expect(find.textContaining('of 20 rounds'), findsNothing);
    await tap(tester, 'Finished');
    await tap(tester, 'Envy is champion');
    expect(find.text('Share the battle'), findsOneWidget);
    expect(find.text('Defend the title'), findsNothing);
    expect((database.read('_puttLab/me/battles')! as Map).length, 1);
  });

  testWidgets('a battle not wanted any more can be deleted', (tester) async {
    own(3);
    await open(tester);
    await tap(tester, 'Start the battle');
    await tap(tester, 'Save, all in');
    await openLab(tester);
    await tester.tap(find.byTooltip('Delete battle'));
    await tester.pumpAndSettle();
    await tap(tester, 'Delete');
    expect(find.textContaining('of 20 rounds'), findsNothing);
    await openLab(tester);
    expect(find.textContaining('of 20 rounds'), findsNothing);
  });

  testWidgets('a result that was not saved can be opened again', (
    tester,
  ) async {
    own(3);
    await open(tester);
    await tap(tester, 'Start the battle');
    await tap(tester, 'Save, all in');
    await tap(tester, 'Exit');
    database.failing = true;
    await tap(tester, 'Finish battle');
    expect(find.textContaining('not saved yet'), findsOneWidget);
    database.failing = false;
    await openLab(tester);
    expect(find.textContaining('1 of 20 rounds'), findsOneWidget);

    // The save may still go through, so there are no more rounds or undo.
    await tap(tester, 'Ready for the result');
    expect(find.textContaining('Save, all in'), findsNothing);
    await tap(tester, 'Undo round');
    await tap(tester, 'See the champion');
    expect(find.textContaining('not saved yet'), findsNothing);
    final Map saved = database.read('_puttLab/me/battles')! as Map;
    expect((saved.values.single as Map)['rounds'], 1);
  });

  testWidgets('leaving before the first round keeps nothing', (tester) async {
    own(3);
    await open(tester);
    await tap(tester, 'Start the battle');
    await tap(tester, 'Luna');
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    expect(find.text('Battle saved on this phone'), findsNothing);
    await openLab(tester);
    expect(find.textContaining('of 20 rounds'), findsNothing);
  });

  testWidgets('a poor hit rate from the distance starts on tap hits', (
    tester,
  ) async {
    own(3);
    await open(
      tester,
      stats: {
        'hitsPerDst': {'4': 20},
        'puttsPerDst': {'4': 100},
      },
    );
    // Closer is recommended, but the player wants 8 m.
    setup.setDistance(4);
    await tester.pumpAndSettle();
    await tap(tester, 'Start the battle');
    expect(find.text('Save, all missed'), findsOneWidget);
    await tap(tester, 'Luna');
    expect(find.text('Save, 1 in'), findsOneWidget);
  });

  testWidgets('recommends and picks the distance nearest 65%', (tester) async {
    own(3);
    await open(
      tester,
      stats: record({
        2: (190, 200),
        4: (170, 200),
        6: (132, 200),
        8: (60, 200),
      }),
    );
    expect(setup.distances, [6]);
    expect(
      find.textContaining('Recommended: 10m. You hit 66%'),
      findsOneWidget,
    );

    await tap(tester, 'Start the battle');
    await tap(tester, 'Luna');
    await tester.tap(find.textContaining('Save, '));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(milliseconds: 100));
    await tap(tester, 'Exit');
    await tap(tester, 'Finish battle');
    expect(find.text('2 of 3, 67%'), findsOneWidget);
    expect(find.text('66% from 10m'), findsOneWidget);
  });

  testWidgets('a lucky handful from far away is not recommended', (
    tester,
  ) async {
    own(3);
    await open(tester, stats: record({4: (126, 200), 11: (5, 8)}));
    expect(setup.advice?.best, 4);
  });

  testWidgets('without earlier putts it says what suits most players', (
    tester,
  ) async {
    own(3);
    await open(tester);
    expect(
      find.textContaining('Recommended: 8m. For most players'),
      findsOneWidget,
    );
    await tap(tester, 'Start the battle');
    await tap(tester, 'Save, all in');
    await tap(tester, 'Exit');
    await tap(tester, 'Finish battle');
    expect(find.text('3 of 3, 100%'), findsOneWidget);
    expect(find.text('You usually hit'), findsNothing);
  });

  test('a distance the player chose stays when the advice arrives', () async {
    final ExperimentSetupProvider late =
        ExperimentSetupProvider(lab: PuttingLabProvider())
          ..setDistance(2)
          ..recommend(
            await DistanceAdvice.read(
              () async => record({6: (132, 200)}),
              const Duration(seconds: 1),
            ),
          );
    expect(late.distances, [2]);
    expect(late.advice?.best, 6);
    late.dispose();
  });

  testWidgets('a battle can stay out of Progress', (tester) async {
    own(3);
    await open(tester);
    await tester.ensureVisible(find.text('Count in Progress'));
    await tap(tester, 'Count in Progress');
    await tap(tester, 'Start the battle');
    await tap(tester, 'Save, all in');
    await tap(tester, 'Exit');
    await tap(tester, 'Finish battle');
    expect((database.read('_puttLab/me/battles')! as Map).length, 1);
    expect(database.read('_dgputt2'), isNull);
  });

  testWidgets('going to another type or way of testing keeps the options', (
    tester,
  ) async {
    own(3);
    await open(tester);
    final String luna = setup.lab.putters.first.fullName;
    Future<void> type(String from, String to) async {
      await tester.ensureVisible(find.text(from));
      await tester.pumpAndSettle();
      await tester.tap(find.text(from));
      await tester.pumpAndSettle();
      await tester.tap(find.text(to).last);
      await tester.pumpAndSettle();
    }

    await type('Putter', 'Stance');
    expect(find.text('Straddle'), findsOneWidget);
    expect(find.text(luna), findsNothing);
    await type('Stance', 'Putter');
    expect(find.text('60 putts'), findsOneWidget);
    await tap(tester, 'Comparison');
    expect(find.text('Start putting'), findsOneWidget);
    expect(find.text(luna), findsOneWidget);
    await tap(tester, 'Battle');
    await tap(tester, 'Start the battle');
    expect(find.text('round 1 of 20'), findsOneWidget);
  });

  testWidgets('stances battle it out set by set, now or later', (tester) async {
    await open(tester, pickAll: false);
    setup.setParameter(LabParameter.stance);
    await tester.pumpAndSettle();
    await tap(tester, 'Add an option');
    expect(find.text('3 of 10'), findsOneWidget);
    expect(find.text('150 putts'), findsOneWidget);
    await tap(tester, 'Start the battle');
    expect(find.text('Tap misses'), findsNothing);
    expect(find.text('Set 1 of 3. Next up'), findsOneWidget);
    await tap(tester, '3');
    await tap(tester, '4');
    // Half a round is worth keeping, but no result.
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    expect(find.text('Finish battle'), findsNothing);
    await tap(tester, 'Exit and come back later');
    await openLab(tester);
    await tap(tester, 'Stance battle');
    expect(find.text('Set 3 of 3. Next up'), findsOneWidget);
    await tap(tester, '5');
    expect(find.text('round 2 of 10'), findsOneWidget);
    expect(find.text('After 1 round'), findsOneWidget);
    expect(find.text('Hits of 5'), findsOneWidget);
    await tap(tester, 'Undo set');
    expect(find.text('round 1 of 10'), findsOneWidget);
    await tap(tester, '5');
    await tap(tester, 'Exit');
    await tap(tester, 'Finish battle');
    expect(find.text('Knee is champion'), findsOneWidget);
    expect(find.textContaining('5 of 5 from'), findsOneWidget);
    final Map saved =
        (database.read('_puttLab/me/battles')! as Map).values.single as Map;
    expect(saved['parameter'], 'stance');
    expect(saved['puttsPerSet'], 5);
    expect(saved['names'], {'A': 'Straddle', 'B': 'Staggered', 'C': 'Knee'});

    // The two best go on to a comparison.
    await tester.tap(find.textContaining('Settle it: '));
    await tester.pumpAndSettle();
    expect(find.text('Knee'), findsOneWidget);
    expect(find.text('2 of 10'), findsOneWidget);
    expect(find.text('Start putting'), findsOneWidget);
  });

  testWidgets('several of each putter: a tap for every miss', (tester) async {
    own(3);
    await open(tester);
    for (int i = 0; i < 6; i++) {
      setup.changePuttsPerSet(1);
    }
    await tester.pumpAndSettle();
    expect(setup.puttsPerSet, 5);
    expect(find.text('300 putts'), findsOneWidget);
    await tap(tester, 'Start the battle');
    expect(find.text('0 of 5 missed'), findsNWidgets(3));
    await tap(tester, 'Luna');
    await tap(tester, 'Luna');
    await tap(tester, 'Aviar');
    expect(find.text('2 of 5 missed'), findsOneWidget);
    await tap(tester, 'Save, 3 missed');
    expect(top(tester, 'Envy'), lessThan(top(tester, 'Aviar')));
    await tap(tester, 'Exit');
    await tap(tester, 'Finish battle');
    expect(find.text('Envy is champion'), findsOneWidget);
    expect(find.text('12 of 15, 80%'), findsOneWidget);
    expect(find.text('60%'), findsOneWidget);
  });

  testWidgets('a hidden battle gives nothing away before the end', (
    tester,
  ) async {
    own(3);
    await open(tester);
    expect(setup.hidden, isFalse);
    await tap(tester, 'Hide results while you putt');
    for (int i = 0; i < 3; i++) {
      setup.changeRounds(-1);
    }
    await tap(tester, 'Start the battle');
    for (int i = 0; i < 5; i++) {
      final double before = top(tester, 'Luna');
      await tap(tester, 'Luna');
      await tap(tester, 'Save, 1 missed');
      // Never sorted.
      expect(top(tester, 'Luna'), before);
      if (i > 0) continue;
      expect(find.text('1'), findsNothing);
      await tap(tester, 'Exit');
      await tap(tester, 'Exit and come back later');
      expect(find.text('Results are hidden'), findsOneWidget);
      await tap(tester, 'Results are hidden');
      expect(find.text('round 2 of 5'), findsOneWidget);
    }
    expect(find.text('5'), findsNothing);
    await tap(tester, 'See the champion');
    expect(find.text('Aviar and Envy share the title'), findsOneWidget);
  });

  testWidgets('says what a battle is worth', (tester) async {
    own(6);
    await open(tester);
    expect(find.text('120 putts'), findsOneWidget);
    expect(
      find.textContaining('6 putters, 1 putt each, 20 rounds.'),
      findsOneWidget,
    );
    expect(find.textContaining('wins about 4 of 10 battles'), findsOneWidget);
    expect(find.textContaining('With 40 rounds it wins '), findsOneWidget);
    for (int i = 0; i < 6; i++) {
      setup.changeRounds(1);
    }
    await tester.pumpAndSettle();
    expect(find.textContaining('With 50 rounds'), findsNothing);
    await tap(tester, 'How to get a reliable result');
    expect(find.textContaining('ten about 8,500'), findsOneWidget);
    await tap(tester, 'Got it');
    expect(find.text('300 putts'), findsOneWidget);
  });

  test('a battle never waits for one option at a time', () {
    final ExperimentSetupProvider setup = ExperimentSetupProvider(
      lab: PuttingLabProvider(),
      parameter: LabParameter.stance,
    )..setOrder(LabOrder.oneAtATime);
    expect(setup.order, LabOrder.oneAtATime);
    setup.setMode(LabMode.battle);
    expect(setup.orders, isNot(contains(LabOrder.oneAtATime)));
    expect(setup.order, LabOrder.balancedSets);
    setup.dispose();
  });

  testWidgets('a putter is only offered to one option', (tester) async {
    own(3);
    await open(tester, pickAll: false);
    final List<String> own3 = [
      for (final Putter p in setup.lab.putters) p.fullName,
    ];
    await openOption(tester, 0);
    for (final String putter in own3) {
      expect(find.text(putter), findsOneWidget);
    }
    // Adding a new one comes last.
    expect(
      tester.getTopLeft(find.text('Add a putter')).dy,
      greaterThan(tester.getTopLeft(find.text(own3.last)).dy),
    );
    await tap(tester, own3.first);
    await openOption(tester, 1);
    // Only in the row above the menu.
    expect(find.text(own3.first), findsOneWidget);
    await tap(tester, own3[1]);

    // More options start on what is left, and then on nothing.
    await tap(tester, 'Add an option');
    expect(setup.options!.length, 3);
    await tap(tester, 'Add an option');
    expect(setup.options, isNull);
    await tester.ensureVisible(find.byTooltip('Remove option D'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Remove option D'));
    await tester.pumpAndSettle();
    expect(setup.options!.length, 3);
  });

  testWidgets('adding a putter another option has trades places', (
    tester,
  ) async {
    own(2);
    await open(tester);
    final List<String> before = [
      for (final SetupOption o in setup.rows) o.value,
    ];
    final Putter first = setup.lab.putter(before.first)!;
    await setup.addPutter(setup.rows[1], first.moldId, first.plasticId);
    expect([
      for (final SetupOption o in setup.rows) o.value,
    ], before.reversed.toList());
  });

  testWidgets('a putter retired since is not in', (tester) async {
    own(3);
    await open(tester);
    await setup.lab.retire(setup.rows.first.value);
    setup.setMode(LabMode.battle);
    await tester.pumpAndSettle();
    expect(find.text('Pick one'), findsOneWidget);
    expect(setup.options, isNull);
  });

  testWidgets('no more than ten putters', (tester) async {
    own(11);
    await open(tester);
    expect(find.text('10 of 10'), findsOneWidget);
    expect(setup.canAdd, isFalse);
    expect(setup.options!.length, PutterBattle.maxPutters);
  });

  testWidgets('a battle that cannot be saved can be saved again', (
    tester,
  ) async {
    own(3);
    await open(tester);
    await tap(tester, 'Start the battle');
    await tap(tester, 'Save, all in');
    await tap(tester, 'Exit');
    database.failing = true;
    await tap(tester, 'Finish battle');
    expect(find.textContaining('not saved yet'), findsOneWidget);
    database.failing = false;
    await tap(tester, 'Save again');
    expect(find.textContaining('not saved yet'), findsNothing);
    expect((database.read('_puttLab/me/battles')! as Map).length, 1);
  });

  testWidgets('says so when the putters do not load', (tester) async {
    database.write('_putterCatalog', null);
    await openLab(tester);
    expect(find.textContaining('Could not load'), findsOneWidget);
    expect(find.text('New experiment'), findsNothing);
    database.write('_putterCatalog', catalog);
    await tap(tester, 'Try again');
    expect(find.text('New experiment'), findsOneWidget);
  });

  for (final (Size size, double scale) in [
    (const Size(375, 667), 1.0),
    (const Size(320, 568), 1.0),
    (const Size(375, 667), 2.0),
  ]) {
    testWidgets(
      'ten putters fit on ${size.width}x${size.height}, text x$scale',
      (tester) async {
        own(10);
        await open(tester, size: size, textScale: scale);
        if (scale > 1) {
          for (int i = 0; i < 4; i++) {
            setup.changePuttsPerSet(1);
          }
        }
        await tap(tester, 'Start the battle');
        await tap(tester, 'Save, all in');
        expect(
          tester.getCenter(find.text('Luna')).dy,
          moreOrLessEquals(tester.getCenter(row('Luna')).dy, epsilon: 1),
        );
        // The last one is reached by scrolling, with Save still on screen.
        await tester.ensureVisible(row('Dart'));
        await tester.pumpAndSettle();
        await tester.tap(row('Dart'));
        await tester.pumpAndSettle();
        await tap(tester, 'Save, 1 missed');
        await tap(tester, 'Exit');
        await tap(tester, 'Finish battle');
        expect(find.text('9 putters share the title'), findsOneWidget);
      },
    );
  }

  for (final (Size size, double scale) in [
    (const Size(320, 568), 1.0),
    (const Size(375, 667), 2.0),
  ]) {
    testWidgets('a battle set by set fits on ${size.width}, text x$scale', (
      tester,
    ) async {
      await open(tester, size: size, textScale: scale, pickAll: false);
      setup.setParameter(LabParameter.music);
      for (int i = 0; i < 8; i++) {
        setup.add();
        setup.change(setup.rows.last, 'A long name for option $i');
      }
      for (int i = 0; i < 5; i++) {
        setup.changePuttsPerSet(1);
      }
      setup.changeRounds(-1);
      await tester.pumpAndSettle();
      await tap(tester, 'Start the battle');
      for (int i = 0; i < 50; i++) {
        final Finder key = find.widgetWithText(ScoreButton, '10');
        await tester.tap(key);
        await tester.pumpAndSettle();
      }
      await tap(tester, 'See the champion');
      expect(find.text('10 options share the title'), findsOneWidget);
    });
  }
}
