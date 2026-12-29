import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:dgputt/models/experiment.dart';
import 'package:dgputt/models/profile_data.dart';
import 'package:dgputt/screens/profile/views/favourite_putter_screen.dart';
import 'package:dgputt/screens/putting_lab/putters_screen.dart';
import 'package:dgputt/screens/putting_lab/putting_lab_screen.dart';
import 'package:dgputt/screens/putting_lab/widgets/race_chart.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../helpers/fake_event_database.dart';
import '../../helpers/lab_app.dart';

void main() {
  final Object? catalog = jsonDecode(
    File('tool/putter_catalog.json').readAsStringSync(),
  );
  late FakeEventDatabase database;

  setUpAll(loadLabFonts);

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    database = FakeEventDatabase()..write('_putterCatalog', catalog);
    database.write('_putters/me', {
      'p1': {
        'mold': 'discraft-luna',
        'plastic': 'discraft-jawbreaker',
        'createdAt': 1,
      },
      'p2': {'mold': 'innova-aviar', 'plastic': 'innova-dx', 'createdAt': 2},
    });
  });

  Future<void> open(
    WidgetTester tester, {
    Widget home = const PuttingLabScreen(),
    Size size = const Size(390, 844),
    double textScale = 1,
  }) => pumpLab(
    tester,
    database: database,
    home: home,
    size: size,
    textScale: textScale,
  );

  Future<void> tap(WidgetTester tester, String text) async {
    final Finder finder = find.text(text).last;
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  /// An experiment with [a] and [b] hits of 5 in every set, for [sets] each.
  void store(
    String id, {
    int a = 4,
    int b = 3,
    int sets = 10,
    List<int> distances = const [4],
    LabOrder order = LabOrder.balancedSets,
    int puttsPerSet = 5,
    bool sealed = false,
    bool count = false,
    int finishedAt = 1,
    LabParameter parameter = LabParameter.other,
  }) {
    final LabExperiment e = LabExperiment(
      id: id,
      parameter: parameter,
      options: const [
        LabOption('Luna', putterId: 'p1'),
        LabOption('Aviar', putterId: 'p2'),
      ],
      distances: distances,
      puttsPerSet: puttsPerSet,
      order: order,
      createdAt: 1,
      sealed: sealed,
      countInProgress: count,
    );
    database.write('_puttLab/me/experiments/$id', e.toJson());
    if (sets == 0) return;
    database.write(
      '_puttLab/me/sessions/$id/s1',
      LabSession(
        id: 's1',
        run: 1,
        startedAt: 1,
        finishedAt: finishedAt,
        puttsPerSet: puttsPerSet,
        sets: [
          for (int i = 0; i < 2 * sets; i++)
            (
              option: e.plan(i).option,
              distanceIndex: e.plan(i).distanceIndex,
              hits: e.plan(i).option == 0 ? a : b,
            ),
        ],
      ).toJson(),
    );
  }

  Map saved() =>
      (database.read('_puttLab/me/experiments')! as Map).values.last as Map;

  /// Picks putters of their own for the options of a new experiment.
  Future<void> pick(WidgetTester tester, List<String> putters) async {
    for (final (int i, String putter) in putters.indexed) {
      await openOption(tester, i);
      await tap(tester, putter);
    }
  }

  Object? option(int i) => ((saved()['options'] as List)[i] as Map)['name'];

  testWidgets('from a new experiment to a winner that is saved', (
    tester,
  ) async {
    await open(tester);
    expect(find.text('What makes you hit more?'), findsOneWidget);
    await tap(tester, 'New experiment');
    await pick(tester, ['Luna Jawbreaker', 'Aviar DX']);
    for (final String line in ['Luna Jawbreaker', 'Aviar DX']) {
      expect(find.text(line), findsOneWidget);
    }
    // Putters have no order to choose, as all are thrown at once.
    expect(find.text('Order'), findsNothing);
    expect(find.textContaining('300 rounds of 2 putts'), findsOneWidget);
    await tap(tester, 'Start putting');
    expect(saved()['sealed'], isTrue);
    expect(saved()['puttsPerSet'], 1);

    // Luna always, Aviar two of five, until it is clear.
    int rounds = 0;
    final Finder clear = find.text('You have a clear answer');
    while (rounds < 60 && clear.evaluate().isEmpty) {
      expect(find.text('round ${rounds + 1}'), findsOneWidget);
      expect(find.textContaining('ahead'), findsNothing);
      if (rounds % 5 >= 2) await tap(tester, 'Aviar');
      await tap(tester, rounds % 5 >= 2 ? 'Save, 1 missed' : 'Save, all in');
      rounds++;
    }
    expect(rounds, 50);
    expect(find.text('100 putts so far'), findsOneWidget);
    // A slip at the very end can still be undone, taps and all.
    await tap(tester, 'Undo round');
    expect(clear, findsNothing);
    await tap(tester, 'Save, 1 missed');
    expect(clear, findsOneWidget);
    await tap(tester, 'See result');
    expect(find.textContaining('What is your guess?'), findsOneWidget);
    await tap(tester, 'Just show me');

    expect(find.text('Luna is your best'), findsOneWidget);
    expect(find.text('50 / 50'), findsOneWidget);
    expect(find.text('20 / 50'), findsOneWidget);
    expect(find.text('All at once, 1 session'), findsOneWidget);
    expect(find.byType(RaceChart), findsOneWidget);
    final Map round =
        (database.read('_dgputt2/me')! as Map).values.single as Map;
    expect(round['putts'], 100);
    expect(round['hits'], 70);

    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    expect(find.text('Putter, 8m, 100 putts'), findsNothing);
    await tap(tester, 'Finished');
    expect(find.text('Putter, 8m, 100 putts'), findsOneWidget);
  });

  testWidgets('putters with the score showing', (tester) async {
    await open(tester);
    await tap(tester, 'New experiment');
    await pick(tester, ['Luna Jawbreaker', 'Aviar DX']);
    for (int i = 0; i < 4; i++) {
      await tester.ensureVisible(find.byTooltip('More putts'));
      await tester.tap(find.byTooltip('More putts'));
      await tester.pumpAndSettle();
    }
    await tap(tester, 'Hide results while you putt');
    await tap(tester, 'Start putting');
    expect(saved()['sealed'], isFalse);
    expect(saved()['puttsPerSet'], 5);
    await tap(tester, 'Luna');
    await tap(tester, 'Luna');
    await tap(tester, 'Save, 2 missed');
    expect(find.textContaining('Aviar is ahead, '), findsOneWidget);
    expect(find.text('10 putts so far'), findsOneWidget);
    // Best first.
    expect(
      tester.getTopLeft(find.text('Aviar')).dy,
      lessThan(tester.getTopLeft(find.text('Luna')).dy),
    );
    await tap(tester, 'See result');
    expect(find.text('Aviar is ahead'), findsOneWidget);
    expect(find.text('3 / 5'), findsOneWidget);
    expect(find.text('5 / 5'), findsOneWidget);
  });

  testWidgets('hidden results stay hidden until asked for', (tester) async {
    store('e1', sealed: true, parameter: LabParameter.putter);
    await open(tester);
    await tap(tester, 'Luna or Aviar');
    await tap(tester, 'Keep putting');
    expect(find.text('round 11'), findsOneWidget);
    await tap(tester, 'Aviar');
    await tap(tester, 'Save, 1 missed');
    expect(find.textContaining('ahead'), findsNothing);
    // Leaving is not asking.
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    expect(find.text('Results are hidden'), findsOneWidget);
    // Asking works at once, without putting more.
    await tap(tester, 'Keep putting');
    await tap(tester, 'See result');
    expect(find.text('Luna is ahead'), findsOneWidget);
    expect(find.text('45 / 55'), findsOneWidget);

    // The switch still counts the next time.
    expect(saved()['sealed'], isTrue);
    await tap(tester, 'Keep putting');
    expect(find.textContaining('ahead'), findsNothing);
  });

  testWidgets('a round of putters begun set by set is finished first', (
    tester,
  ) async {
    store('e1', parameter: LabParameter.putter);
    final String path = '_puttLab/me/sessions/e1/s1';
    final LabSession s = LabSession.fromJson('s1', database.read(path))!;
    database.write(path, s.copyWith(sets: s.sets.sublist(0, 19)).toJson());
    await open(tester);
    await tap(tester, 'Luna or Aviar');
    await tap(tester, 'Keep putting');
    expect(find.text('Set 20. Next up'), findsOneWidget);
    await tap(tester, '4');
    expect(find.text('round 11'), findsOneWidget);
    expect(find.text('0 of 5 missed'), findsNWidgets(2));
  });

  testWidgets('a set by set comparison can show the score', (tester) async {
    store('e1', sets: 2);
    await open(tester);
    await tap(tester, 'Luna or Aviar');
    await tap(tester, 'Keep putting');
    expect(find.textContaining('Luna is ahead, '), findsOneWidget);
    expect(find.text('After 20 putts'), findsOneWidget);
    // The middle of a round is not a fair score.
    await tap(tester, '0');
    expect(find.text('After 20 putts'), findsOneWidget);
    await tap(tester, '5');
    expect(find.text('After 30 putts'), findsOneWidget);
  });

  testWidgets('stopping half way carries on with the next set', (tester) async {
    store('e1', sets: 0);
    await open(tester);
    await tap(tester, 'Luna or Aviar');
    expect(find.text('Ready to start'), findsOneWidget);
    await tap(tester, 'Start putting');
    await tap(tester, '4');
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    expect(find.text('Just started'), findsOneWidget);
    expect(database.read('_dgputt2'), isNull);
    await tap(tester, 'Keep putting');
    expect(find.text('Set 2. Next up'), findsOneWidget);
    // Nothing putted: no empty session.
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    expect((database.read('_puttLab/me/sessions/e1')! as Map).length, 1);
  });

  testWidgets('putt by putt, with other options than putters', (tester) async {
    await open(tester);
    await tap(tester, 'Spin or push');
    await tap(tester, 'Balanced');
    await tap(tester, 'Alternating');
    // Five is usual for a style.
    for (int i = 0; i < 4; i++) {
      await tester.ensureVisible(find.byTooltip('Fewer putts'));
      await tester.tap(find.byTooltip('Fewer putts'));
      await tester.pumpAndSettle();
    }
    await tap(tester, 'Start putting');
    expect(find.text('Next putt'), findsOneWidget);
    expect(find.text('Spin'), findsOneWidget);
    await tap(tester, 'Made');
    expect(find.text('Push'), findsOneWidget);
    await tap(tester, 'Missed');
    await tap(tester, 'Undo putt');
    expect(find.text('Push'), findsOneWidget);
    await tap(tester, 'Missed');
    await tap(tester, 'See result');
    expect(find.text('1 / 1'), findsOneWidget);
    expect(find.text('0 / 1'), findsOneWidget);
    expect(saved()['parameter'], 'style');
  });

  testWidgets('three putters, one of them new', (tester) async {
    await open(tester);
    await tap(tester, 'New experiment');
    await tap(tester, 'Start putting');
    expect(database.read('_puttLab'), isNull);
    await pick(tester, ['Luna Jawbreaker', 'Aviar DX']);
    expect(find.text('About 600 putts for a clear answer'), findsOneWidget);

    // Both of their own are taken, so the third is for them to add.
    await tap(tester, 'Add an option');
    expect(find.text('Pick a putter for every option.'), findsOneWidget);
    await openOption(tester, 2);
    expect(find.text('Luna Jawbreaker'), findsOneWidget);
    await tap(tester, 'Add a putter');
    await tester.enterText(find.byType(TextField), 'Garage special');
    await tester.pumpAndSettle();
    await tap(tester, 'Not in the list? Type it in');
    await tester.enterText(find.byType(TextField).last, 'Soft');
    await tester.pumpAndSettle();
    await tap(tester, 'Add');
    expect(find.text('Garage special Soft'), findsOneWidget);
    expect(find.text('3 of 10'), findsOneWidget);
    expect(find.text('About 1,400 putts for a clear answer'), findsOneWidget);
    expect(find.text('With two options it takes about 600.'), findsOneWidget);
    await tap(tester, 'Start putting');
    expect(
      [for (int i = 0; i < 3; i++) option(i)],
      ['Luna', 'Aviar', 'Garage special'],
    );
    await tap(tester, 'Luna');
    await tap(tester, 'Garage special');
    await tap(tester, 'Save, 2 missed');
    await tap(tester, 'See result');
    expect(find.text('luna, aviar or garage special'), findsNothing);
    expect(find.text('Aviar is ahead'), findsOneWidget);
    expect(find.text('1 / 1'), findsOneWidget);
    expect(find.text('0 / 1'), findsNWidgets(2));
  });

  testWidgets('two with the same mold are told apart by plastic', (
    tester,
  ) async {
    database.write('_putters/me/p3', {
      'mold': 'innova-aviar',
      'plastic': 'innova-star',
      'createdAt': 3,
    });
    await open(tester);
    await tap(tester, 'New experiment');
    await pick(tester, ['Luna Jawbreaker', 'Aviar DX']);
    // The one that is left.
    await tap(tester, 'Add an option');
    expect(find.text('Aviar Star'), findsOneWidget);
    await tap(tester, 'Start putting');
    expect(
      [for (int i = 0; i < 3; i++) option(i)],
      ['Luna', 'Aviar DX', 'Aviar Star'],
    );
  });

  testWidgets('options can be added and removed', (tester) async {
    await open(tester);
    await tap(tester, 'Spin or push');
    expect(find.byTooltip('Remove option A'), findsNothing);
    // All five styles, and then there are no more.
    for (int i = 0; i < 4; i++) {
      await tap(tester, 'Add an option');
    }
    expect(find.text('5 of 10'), findsOneWidget);
    await tester.ensureVisible(find.byTooltip('Remove option B'));
    await tester.tap(find.byTooltip('Remove option B'));
    await tester.pumpAndSettle();
    expect(find.text('Push'), findsNothing);
    expect(find.text('4 of 10'), findsOneWidget);
    await tap(tester, 'Start putting');
    expect((saved()['options'] as List).length, 4);
    expect(option(0), 'Spin');
    expect(option(1), isNot('Push'));
  });

  testWidgets('typed options keep their own text when one is removed', (
    tester,
  ) async {
    await open(tester);
    await tap(tester, 'Music');
    await tap(tester, 'Add an option');
    await tester.enterText(find.byType(TextField).last, 'Podcast');
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byTooltip('Remove option A'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Remove option A'));
    await tester.pumpAndSettle();
    expect(find.text('No music'), findsOneWidget);
    expect(find.text('Podcast'), findsOneWidget);
    await tap(tester, 'Start putting');
    expect([option(0), option(1)], ['No music', 'Podcast']);
  });

  testWidgets('recommends the distance they hit about 65% from', (
    tester,
  ) async {
    database.write('_totalStats/user/me', {
      'hitsPerDst': [99, 98, 96, 93, 90, 78, 66, 50, 38, 28, 20, 14],
      'puttsPerDst': List<int>.filled(12, 100),
    });
    await open(tester);
    await tap(tester, 'New experiment');
    expect(
      find.textContaining('Recommended: 10m. You hit 66%'),
      findsOneWidget,
    );
    final Finder info = find.byTooltip('The best hit rate for a clear answer');
    await tester.ensureVisible(info);
    await tester.pumpAndSettle();
    await tester.tap(info);
    await tester.pumpAndSettle();
    expect(find.textContaining('about 65%, or 2 of 3'), findsOneWidget);
    await tap(tester, 'Close');
    await pick(tester, ['Luna Jawbreaker', 'Aviar DX']);
    await tap(tester, 'Start putting');
    expect(find.text('Putt from 10m'), findsOneWidget);
  });

  testWidgets('own drill tags can be compared too', (tester) async {
    database.write('_users/me/tags', {
      'a': {'title': 'granny', 'category': 'style'},
      'b': {'title': 'spin', 'category': 'style'},
      'c': {'title': 'one leg', 'category': 'stance'},
    });
    await open(tester);
    await tap(tester, 'Spin or push');
    await tap(tester, 'Push');
    // Spin is already in.
    expect(find.text('Spin'), findsOneWidget);
    expect(find.text('One leg'), findsNothing);
    await tap(tester, 'Granny');
    await tap(tester, 'Start putting');
    expect(option(1), 'Granny');
  });

  testWidgets('typed options must be two different things', (tester) async {
    await open(tester);
    await tap(tester, 'Music');
    await tester.enterText(find.byType(TextField).last, 'music ');
    await tester.pumpAndSettle();
    expect(find.textContaining('a name of its own'), findsOneWidget);
    await tap(tester, 'Start putting');
    expect(database.read('_puttLab'), isNull);
    await tester.enterText(find.byType(TextField).last, 'Podcast');
    await tester.pumpAndSettle();
    await tap(tester, 'Start putting');
    expect(option(1), 'Podcast');
  });

  testWidgets('up to three distances, never the same twice', (tester) async {
    await open(tester);
    await tap(tester, 'New experiment');
    await pick(tester, ['Luna Jawbreaker', 'Aviar DX']);
    await tap(tester, 'Add a distance, up to three');
    await tap(tester, 'Add a distance, up to three');
    expect(find.text('Add a distance, up to three'), findsNothing);
    await tester.ensureVisible(find.byTooltip('Remove 9m'));
    await tester.tap(find.byTooltip('Remove 9m'));
    await tester.pumpAndSettle();
    await tap(tester, 'Start putting');
    expect(saved()['distances'], [4, 6]);
  });

  testWidgets('sealed: nothing given away, then a guess', (tester) async {
    store('e1', sealed: true, a: 5, b: 1, sets: 9);
    await open(tester);
    await tap(tester, 'Luna or Aviar');
    expect(find.text('Results are hidden'), findsOneWidget);
    expect(find.textContaining('ahead'), findsNothing);
    expect(find.byType(RaceChart), findsNothing);
    await tap(tester, 'Keep putting');
    // Set 19 and 20 are B and A or A and B.
    for (int i = 0; i < 2; i++) {
      await tap(tester, '3');
    }
    expect(find.text('You have a clear answer'), findsOneWidget);
    await tap(tester, 'See result');
    expect(find.textContaining('What is your guess?'), findsOneWidget);
    expect(find.text('Luna is your best'), findsNothing);
    await tap(tester, 'Aviar');
    expect(find.text('Luna is your best'), findsOneWidget);
    expect(find.textContaining('You guessed Aviar.'), findsOneWidget);
    expect(saved()['guess'], 1);
  });

  testWidgets('a sealed answer waits on the home page', (tester) async {
    store('e1', sealed: true, a: 5, b: 1);
    await open(tester);
    expect(find.text('The answer is in'), findsOneWidget);
    expect(find.textContaining('your best'), findsNothing);
    await tap(tester, 'Finished');
    expect(find.text('The answer is in'), findsNothing);
    expect(find.textContaining('show here'), findsOneWidget);
  });

  testWidgets('the player decides when the answer is good enough', (
    tester,
  ) async {
    store('e1', order: LabOrder.alternatingSets);
    await open(tester);
    expect(find.text('Luna is ahead, 91% sure'), findsOneWidget);
    await tap(tester, 'Luna or Aviar');
    expect(
      find.text(
        '91% sure after 100 putts. Another option could still turn out best.',
      ),
      findsOneWidget,
    );
    expect(find.text('40 / 50'), findsOneWidget);
    expect(find.text('9%'), findsOneWidget);
    await tap(tester, 'Finish with this answer');
    expect(find.text('Luna is your best'), findsOneWidget);
    expect(find.text('91% sure after 100 putts from 8m.'), findsOneWidget);
    expect(saved()['finished'], isTrue);
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    expect(find.text('Luna or Aviar'), findsNothing);
    await tap(tester, 'Finished');
    await tap(tester, 'Luna is your best');

    // And can always change their mind.
    await tap(tester, 'Putt more');
    expect(find.text('Set 21. Next up'), findsOneWidget);
    expect(saved()['finished'], isNull);
    await tap(tester, '3');
    await tap(tester, 'See result');
    expect(find.text('Luna is ahead'), findsOneWidget);
  });

  testWidgets('a clear answer does not stop anyone from putting more', (
    tester,
  ) async {
    store('e1', a: 5, b: 1);
    await open(tester);
    await tap(tester, 'Finished');
    await tap(tester, 'Luna or Aviar');
    expect(find.text('>99%'), findsOneWidget);
    await tap(tester, 'Putt more');
    for (int i = 0; i < 2; i++) {
      await tap(tester, '3');
    }
    expect(find.text('You have a clear answer'), findsNothing);
    expect(find.text('Set 23. Next up'), findsOneWidget);
  });

  testWidgets('the seal can be broken', (tester) async {
    store('e1', sealed: true);
    await open(tester);
    await tap(tester, 'Luna or Aviar');
    await tap(tester, 'See result');
    expect(find.textContaining('Luna is ahead'), findsOneWidget);
    expect(saved()['guess'], LabExperiment.openedWithoutGuess);
  });

  testWidgets('reset starts from zero and keeps the old run', (tester) async {
    store('e1');
    await open(tester);
    await tap(tester, 'Luna or Aviar');
    await tester.tap(find.byType(PopupMenuButton<VoidCallback>));
    await tester.pumpAndSettle();
    await tap(tester, 'Reset experiment');
    expect(find.textContaining('Your 100 putts are kept'), findsOneWidget);
    await tap(tester, 'Reset experiment');
    expect(find.text('Set 1. Next up'), findsOneWidget);
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    expect(find.text('Run 1, not finished'), findsOneWidget);
    expect(find.text('Luna 80%, Aviar 60%, 100 putts'), findsOneWidget);
  });

  testWidgets('delete asks first and removes everything', (tester) async {
    store('e1');
    await open(tester);
    await tap(tester, 'Luna or Aviar');
    await tester.tap(find.byType(PopupMenuButton<VoidCallback>));
    await tester.pumpAndSettle();
    await tap(tester, 'Delete experiment');
    await tap(tester, 'Delete');
    expect(database.read('_puttLab'), isNull);
    expect(find.text('What makes you hit more?'), findsOneWidget);
  });

  testWidgets('without a connection a delete is done, and says it waits', (
    tester,
  ) async {
    store('e1');
    await open(tester);
    await tap(tester, 'Luna or Aviar');
    await tester.tap(find.byType(PopupMenuButton<VoidCallback>));
    await tester.pumpAndSettle();
    await tap(tester, 'Delete experiment');
    final Completer<void> offline = database.offline = Completer<void>();
    await tap(tester, 'Delete');
    await tester.pump(const Duration(seconds: 11));
    await tester.pumpAndSettle();
    expect(find.text('What makes you hit more?'), findsOneWidget);
    expect(find.textContaining('Not everything is saved yet'), findsOneWidget);
    offline.complete();
    await tester.pumpAndSettle();
    expect(find.textContaining('Not everything is saved yet'), findsNothing);
    expect(database.read('_puttLab'), isNull);
  });

  testWidgets('a session that is not saved can be saved again', (tester) async {
    store('e1', sets: 0, count: true);
    await open(tester);
    await tap(tester, 'Luna or Aviar');
    await tap(tester, 'Start putting');
    database.failing = true;
    await tap(tester, '4');
    await tap(tester, 'See result');
    expect(find.textContaining('not saved yet'), findsOneWidget);
    database.failing = false;
    await tap(tester, 'Save again');
    expect(find.textContaining('not saved yet'), findsNothing);
    expect((database.read('_dgputt2/me')! as Map).length, 1);
  });

  testWidgets('a hidden answer says so when it is not saved', (tester) async {
    store('e1', a: 5, b: 1, sets: 9, sealed: true);
    await open(tester);
    await tap(tester, 'Luna or Aviar');
    await tap(tester, 'Keep putting');
    database.failing = true;
    // Ends the block, with an answer.
    await tap(tester, '1');
    await tap(tester, '5');
    await tap(tester, 'See result');
    expect(find.text('The answer is in'), findsOneWidget);
    expect(find.textContaining('not saved yet'), findsOneWidget);
    database.failing = false;
    await tap(tester, 'Save again');
    expect(find.textContaining('not saved yet'), findsNothing);
    expect((database.read('_puttLab/me/sessions/e1')! as Map).length, 2);
  });

  testWidgets('a session the app was closed in is counted later, once', (
    tester,
  ) async {
    store('e1', count: true);
    await open(tester);
    expect(
      ((database.read('_dgputt2/me')! as Map).values.single as Map)['putts'],
      100,
    );
    expect(database.read('_puttLab/me/sessions/e1/s1/counted'), isTrue);
  });

  testWidgets('one that may still be going on is left alone', (tester) async {
    store('e1', count: true, finishedAt: DateTime.now().millisecondsSinceEpoch);
    await open(tester);
    expect(database.read('_dgputt2'), isNull);
  });

  testWidgets('no real difference, by distance', (tester) async {
    store('e1', a: 4, b: 4, sets: 48, distances: [2, 4, 6]);
    await open(tester);
    await tap(tester, 'Finished');
    expect(find.text('No real difference'), findsOneWidget);
    await tap(tester, 'Luna or Aviar');
    expect(find.textContaining('Pick the one you like'), findsOneWidget);
    expect(find.text('By distance'), findsOneWidget);
    expect(find.text('10m'), findsOneWidget);
  });

  testWidgets('a favourite putter can be picked, changed and removed', (
    tester,
  ) async {
    FavouritePutter? picked;
    bool offline = false;
    Future<void> pick(FavouritePutter? putter) async {
      if (offline) throw StateError('offline');
      picked = putter;
    }

    await open(
      tester,
      home: FavouritePutterScreen(selectedId: null, onPick: pick),
    );
    await tap(tester, 'Luna Jawbreaker');
    expect((picked?.id, picked?.name), ('p1', 'Luna Jawbreaker'));
    offline = true;
    await tap(tester, 'Aviar DX');
    expect(picked?.id, 'p1');
    offline = false;
    await tap(tester, 'None');
    expect(picked, isNull);
  });

  group('putters', () {
    void battle(String id, int distance, Map<String, int> hits) =>
        database.write('_puttLab/me/battles/$id', {
          'finishedAt': int.parse(id),
          'distanceIndex': distance,
          'plannedRounds': 20,
          'rounds': 20,
          'putters': hits,
        });

    testWidgets('best first, from the distance with most battles', (
      tester,
    ) async {
      battle('1', 4, {'p1': 10, 'p2': 14, 'gone': 3});
      battle('2', 4, {'p1': 12, 'p2': 12, 'gone': 3});
      battle('3', 6, {'p1': 9, 'p2': 5, 'gone': 3});
      await open(tester, home: const PuttersScreen());
      expect(find.text('65%'), findsOneWidget);
      expect(find.text('55%'), findsOneWidget);
      expect(
        tester.getTopLeft(find.text('Aviar')).dy,
        lessThan(tester.getTopLeft(find.text('Luna')).dy),
      );
      await tap(tester, 'Luna');
      expect(find.text('Discraft, Jawbreaker'), findsOneWidget);
      expect(find.text('22 of 40'), findsOneWidget);
      expect(find.text('Shared 1st, 12 of 20'), findsOneWidget);
      expect(find.text('2nd, 10 of 20'), findsOneWidget);
    });

    testWidgets('nickname, retire and bring back', (tester) async {
      await open(tester, home: const PuttersScreen());
      await tap(tester, 'Luna');
      await tester.tap(find.byTooltip('Nickname'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'Old faithful');
      await tap(tester, 'Save');
      expect(find.text('Old faithful'), findsOneWidget);
      expect(find.text('Discraft, Luna, Jawbreaker'), findsOneWidget);
      await tap(tester, 'Retire this putter');
      await tester.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
      expect(find.text('Retired'), findsOneWidget);
      await tap(tester, 'Old faithful');
      await tap(tester, 'Bring it back');
      expect(database.read('_putters/me/p1/retiredAt'), isNull);
    });

    testWidgets('one that is not in the catalog can be typed', (tester) async {
      await open(tester, home: const PuttersScreen());
      await tap(tester, 'Add a putter');
      await tester.enterText(find.byType(TextField), 'Garage special');
      await tester.pumpAndSettle();
      await tap(tester, 'Not in the list? Type it in');
      expect(find.widgetWithText(TextField, 'Garage special'), findsWidgets);
      await tester.enterText(find.byType(TextField).last, 'Soft');
      await tester.pumpAndSettle();
      await tap(tester, 'Add');
      expect(find.text('Garage special'), findsOneWidget);
      expect(find.text('Soft'), findsOneWidget);
    });
  });

  /// Ten options, [sets] rounds of five putts with each, A the best.
  void storeTen(int sets, {bool sealed = false}) {
    final LabExperiment e = LabExperiment(
      id: 'ten',
      parameter: LabParameter.other,
      options: [
        for (int i = 0; i < 10; i++) LabOption('A long option name $i'),
      ],
      distances: const [2, 4, 6],
      puttsPerSet: 5,
      order: LabOrder.randomSets,
      createdAt: 1,
      sealed: sealed,
      countInProgress: false,
    );
    database
      ..write('_puttLab/me/experiments/ten', e.toJson())
      ..write(
        '_puttLab/me/sessions/ten/s1',
        LabSession(
          id: 's1',
          run: 1,
          startedAt: 1,
          finishedAt: 1,
          puttsPerSet: 5,
          sets: [
            for (int i = 0; i < 10 * sets; i++)
              (
                option: e.plan(i).option,
                distanceIndex: e.plan(i).distanceIndex,
                hits: e.plan(i).option == 0 ? 5 : 2,
              ),
          ],
        ).toJson(),
      );
  }

  for (final (Size size, double scale) in [
    (const Size(390, 844), 1.0),
    (const Size(320, 568), 1.0),
    (const Size(375, 667), 2.0),
  ]) {
    testWidgets('ten options fit on ${size.width}, text x$scale', (
      tester,
    ) async {
      storeTen(6);
      await open(tester, size: size, textScale: scale);
      expect(
        find.textContaining('A long option name 0 is ahead, '),
        findsOneWidget,
      );
      await tap(
        tester,
        'A long option name 0, A long option name 1 and 8 more',
      );
      expect(find.text('30 / 30'), findsOneWidget);
      expect(find.byType(RaceChart), findsOneWidget);
      await tap(tester, 'Keep putting');
      await tap(tester, '2');
      await tap(tester, 'See result');

      // Sealed with an answer: ten to guess from.
      await tester.pumpWidget(const SizedBox());
      database.write('_puttLab', null);
      storeTen(12, sealed: true);
      await open(tester, size: size, textScale: scale);
      await tap(tester, 'The answer is in');
      await tap(tester, 'A long option name 9');
      expect(
        find.textContaining('You guessed A long option name 9.'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });
  }

  for (final (Size size, double scale) in [
    (const Size(375, 667), 1.0),
    (const Size(320, 568), 1.0),
    (const Size(375, 667), 2.0),
  ]) {
    testWidgets('fits on ${size.width}x${size.height}, text x$scale', (
      tester,
    ) async {
      store('e1', sets: 9, distances: [2, 4, 6]);
      store('e2', a: 1, b: 0, puttsPerSet: 1, sets: 9, sealed: true);
      await open(tester, size: size, textScale: scale);
      await tap(tester, 'Music');
      for (int i = 0; i < 8; i++) {
        await tap(tester, 'Add an option');
      }
      expect(find.text('10 of 10'), findsOneWidget);
      await tap(tester, 'How to get a reliable result');
      await tap(tester, 'Got it');
      await tap(tester, 'Balanced');
      await tap(tester, 'Balanced');
      await tester.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
      for (int i = 0; i < 2; i++) {
        final Finder card = find.text('Luna or Aviar').at(i);
        await tester.ensureVisible(card);
        await tester.pumpAndSettle();
        await tester.tap(card);
        await tester.pumpAndSettle();
        await tap(tester, 'Keep putting');
        // To the result, and from there home.
        for (int back = 0; back < 2; back++) {
          await tester.tap(find.byTooltip('Back'));
          await tester.pumpAndSettle();
        }
      }
      expect(tester.takeException(), isNull);
    });
  }
}
