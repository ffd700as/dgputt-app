import 'package:dgputt/models/practice_home.dart';
import 'package:dgputt/providers/practice_home_provider.dart';
import 'package:dgputt/services/practice_home_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/fake_event_database.dart';
import '../helpers/fake_practice_home.dart';

void main() {
  PracticeHomeProvider provider(PracticeHomeService service) =>
      PracticeHomeProvider(
        service: service,
        shortcutService: FakeHomeShortcutService(),
      );

  test('the newest of the phone and the account is used', () async {
    final service = FakePracticeHomeService(
      local: const PracticeHome(games: ['fifty'], updatedAt: 1),
      remote: const PracticeHome(games: ['jyly'], updatedAt: 2),
    );
    final home = provider(service);
    await home.load('Ada');
    expect(home.home.games, ['jyly']);
    expect(service.local!.games, ['jyly']);
  });

  test('a change made offline is kept, and saved at the next load', () async {
    final service = FakePracticeHomeService(
      remote: const PracticeHome(games: ['jyly'], updatedAt: 2),
    );
    final home = provider(service);
    await home.load('Ada');
    service.offline = true;
    home.setGames(['twenty']);
    await pumpEventQueue();
    expect(service.remote!.games, ['jyly']);

    service.offline = false;
    final restarted = provider(service);
    await restarted.load('Ada');
    await pumpEventQueue();
    expect(restarted.home.games, ['twenty']);
    expect(service.remote!.games, ['twenty']);
  });

  test("another player doesn't see the page", () async {
    final service = FakePracticeHomeService(
      remote: const PracticeHome(games: ['jyly'], updatedAt: 2),
    );
    final home = provider(service);
    await home.load('Ada');
    service
      ..local = null
      ..remote = null;
    await home.load('Bo');
    expect(home.home.games, isNull);
  });

  test('a new game joins a page the player has changed', () async {
    final home = provider(FakePracticeHomeService());
    await home.load('Ada');
    home.addNewGame('own:1');
    expect(home.home.games, isNull);
    home.setGames(['jyly']);
    home.addNewGame('own:1');
    expect(home.home.games, ['jyly', 'own:1']);
    home.removeGame('own:1');
    expect(home.home.games, ['jyly']);
  });

  test('an emptied page stays empty after a trip to the database', () async {
    SharedPreferences.setMockInitialValues({});
    final db = FakeEventDatabase();
    final service = PracticeHomeService(db: db.ref);
    const home = PracticeHome(
      games: [],
      shortcuts: [HomeShortcut.c1],
      updatedAt: 5,
    );
    await service.saveRemote('Ada', home);
    await service.saveLocal('Ada', home);
    for (final stored in [
      await service.loadRemote('Ada'),
      await service.loadLocal('Ada'),
    ]) {
      expect(stored!.games, isEmpty);
      expect(stored.shortcuts, [HomeShortcut.c1]);
      expect(stored.updatedAt, 5);
    }
    expect(db.writes, ['_usersPrivate/Ada/practiceHome']);
  });
}
