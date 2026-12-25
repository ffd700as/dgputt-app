import 'package:dgputt/models/custom_game_icon.dart';
import 'package:dgputt/models/game_identity.dart';
import 'package:dgputt/providers/home_screen_provider.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('every dgputt game icon can be chosen', () {
    final icons = {for (final i in IconGroup.games.icons) i.data};
    for (final game in GameIdentity.all) {
      expect(icons, contains(game.icon), reason: game.name);
    }
    for (final game in HomeScreenProvider().games) {
      expect(icons, contains(game.icon), reason: game.title);
    }
  });

  test('no icon is there twice, and every group has some', () {
    expect({
      for (final i in CustomGameIcon.values) i.data.codePoint,
    }, hasLength(CustomGameIcon.values.length));
    for (final group in IconGroup.values) {
      expect(group.icons, isNotEmpty);
    }
  });

  test('the names of the first icons still work', () {
    for (final name in [
      'golf', 'target', 'ladder', 'trophy', 'bolt', 'fire', 'star', 'heart', //
      'timer', 'flag', 'mountain', 'tree', 'home', 'sun', 'snow', 'rocket',
      'dice', 'brain',
    ]) {
      expect(CustomGameIcon.fromName(name).name, name);
    }
    expect(CustomGameIcon.fromName('unknown'), CustomGameIcon.golf);
    expect(CustomGameIcon.fromName(null), CustomGameIcon.golf);
  });
}
