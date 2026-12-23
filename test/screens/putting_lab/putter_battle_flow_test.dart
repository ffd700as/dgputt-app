import 'dart:convert';
import 'dart:io';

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
    for (final Putter p in setup.putters) {
      setup.toggle(p.id);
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
    expect(find.textContaining('Add at least 2 putters'), findsOneWidget);
    expect(find.text('0 of 10'), findsOneWidget);

    for (final (String search, String mold, String plastic) in [
      ('luna', 'Luna', 'Jawbreaker'),
      ('aviar innova', 'Aviar', 'DX'),
      ('judge', 'Judge', 'Classic'),
    ]) {
      await tap(tester, 'Add putters');
      await tester.enterText(find.byType(TextField), search);
      await tester.pumpAndSettle();
      await tap(tester, mold);
      await tester.enterText(find.byType(TextField), plastic);
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ListTile, plastic).first);
      await tester.pumpAndSettle();
      await tester.tap(find.textContaining('Done, '));
      await tester.pumpAndSettle();
      expect(find.text(mold), findsOneWidget);
      expect(find.text(plastic), findsOneWidget);
    }
    for (int i = 0; i < 3; i++) {
      await tester.ensureVisible(find.byTooltip('Fewer rounds'));
      await tester.tap(find.byTooltip('Fewer rounds'));
      await tester.pumpAndSettle();
    }
    expect(find.text('3 putters, 15 putts'), findsOneWidget);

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
    expect(find.text('Luna'), findsNothing);
    await type('Stance', 'Putter');
    expect(find.text('3 putters, 60 putts'), findsOneWidget);
    await tap(tester, 'Comparison');
    expect(find.text('Start putting'), findsOneWidget);
    expect(find.text('Luna'), findsOneWidget);
    await tap(tester, 'Battle');
    await tap(tester, 'Start the battle');
    expect(find.text('round 1 of 20'), findsOneWidget);
  });

  testWidgets('stances can battle it out, now or later', (tester) async {
    await open(tester, pickAll: false);
    setup.setParameter(LabParameter.stance);
    await tester.pumpAndSettle();
    await tap(tester, 'Add an option');
    expect(find.text('3 of 10'), findsOneWidget);
    await tap(tester, 'Start the battle');
    await tap(tester, 'Straddle');
    await tap(tester, 'Save, 1 missed');
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    await tap(tester, 'Exit and come back later');
    await openLab(tester);
    expect(find.text('Stance battle'), findsOneWidget);
    await tap(tester, '2 stances share the lead');
    await tap(tester, 'Staggered');
    await tap(tester, 'Save, 1 missed');
    await tap(tester, 'Exit');
    await tap(tester, 'Finish battle');
    expect(find.text('Knee is champion'), findsOneWidget);
    final Map saved =
        (database.read('_puttLab/me/battles')! as Map).values.single as Map;
    expect(saved['parameter'], 'stance');
    expect(saved['names'], {'A': 'Straddle', 'B': 'Staggered', 'C': 'Knee'});

    // The two best go on to a comparison.
    await tester.tap(find.textContaining('Settle it: '));
    await tester.pumpAndSettle();
    expect(find.text('Knee'), findsOneWidget);
    expect(find.text('2 of 10'), findsOneWidget);
    expect(find.text('Start putting'), findsOneWidget);
  });

  testWidgets('says what a battle is worth', (tester) async {
    own(6);
    await open(tester);
    expect(find.text('6 putters, 120 putts'), findsOneWidget);
    expect(find.textContaining('wins about 4 of 10 battles'), findsOneWidget);
    expect(find.text('With 50 rounds it wins 6 of 10.'), findsOneWidget);
    for (int i = 0; i < 6; i++) {
      setup.changeRounds(1);
    }
    await tester.pumpAndSettle();
    expect(find.textContaining('With 50 rounds'), findsNothing);
    await tap(tester, 'How to get a reliable result');
    expect(find.textContaining('ten about 8,500'), findsOneWidget);
    await tap(tester, 'Got it');
    expect(find.text('6 putters, 300 putts'), findsOneWidget);
  });

  testWidgets('starts empty, and takes several putters from one list', (
    tester,
  ) async {
    own(4);
    await open(tester, pickAll: false);
    expect(setup.selectedPutters, isEmpty);
    await tap(tester, 'Add putters');
    expect(find.text('Your putters'), findsOneWidget);
    for (final String mold in ['Luna', 'Envy', 'Wizard']) {
      // The first is their own, the catalog has it further down.
      await tester.tap(find.widgetWithText(CheckboxListTile, mold));
      await tester.pumpAndSettle();
    }
    await tester.tap(find.widgetWithText(CheckboxListTile, 'Envy'));
    await tester.pumpAndSettle();
    await tap(tester, 'Done, 2 putters');
    expect(find.text('Luna'), findsOneWidget);
    expect(find.text('Wizard'), findsOneWidget);
    expect(find.text('Envy'), findsNothing);
    await tester.ensureVisible(find.byTooltip(RegExp('Remove Luna')));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip(RegExp('Remove Luna')));
    await tester.pumpAndSettle();
    expect(setup.selectedPutters.single.mold, 'Wizard');
  });

  testWidgets('a putter typed in the list joins the battle', (tester) async {
    await open(tester, pickAll: false);
    await tap(tester, 'Add putters');
    await tester.enterText(find.byType(TextField), 'Garage special');
    await tester.pumpAndSettle();
    await tap(tester, 'Not in the list? Type it in');
    await tester.enterText(find.byType(TextField).last, 'Soft');
    await tester.pumpAndSettle();
    await tap(tester, 'Add');
    expect(
      find.widgetWithText(CheckboxListTile, 'Garage special'),
      findsOneWidget,
    );
    expect(find.text('Done, 1 putter'), findsOneWidget);
  });

  testWidgets('no more than ten putters', (tester) async {
    own(11);
    await open(tester);
    expect(setup.selectedPutters.length, PutterBattle.maxPutters);
    await tester.ensureVisible(find.text('Add putters'));
    await tap(tester, 'Add putters');
    expect(find.textContaining('10 putters is the most'), findsOneWidget);
    // The eleventh is still listed, but can't be ticked.
    await tester.scrollUntilVisible(
      find.widgetWithText(CheckboxListTile, 'Harp'),
      100,
      scrollable: find.byType(Scrollable).last,
    );
    expect(
      tester
          .widget<CheckboxListTile>(
            find.widgetWithText(CheckboxListTile, 'Harp'),
          )
          .onChanged,
      isNull,
    );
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
}
