import 'package:dgputt/models/practice_home.dart';
import 'package:dgputt/services/home_shortcut_service.dart';
import 'package:dgputt/services/practice_home_service.dart';
import 'package:flutter_test/flutter_test.dart';

class FakePracticeHomeService extends Fake implements PracticeHomeService {
  FakePracticeHomeService({this.local, this.remote});

  PracticeHome? local;
  PracticeHome? remote;
  bool offline = false;

  @override
  Future<PracticeHome?> loadLocal(String uid) async => local;

  @override
  Future<PracticeHome?> loadRemote(String uid) async {
    if (offline) throw StateError('offline');
    return remote;
  }

  @override
  Future<void> saveLocal(String uid, PracticeHome home) async => local = home;

  @override
  Future<void> saveRemote(String uid, PracticeHome home) async {
    if (offline) throw StateError('offline');
    remote = home;
  }
}

class FakeHomeShortcutService extends Fake implements HomeShortcutService {
  final Set<HomeShortcut> failing = {};

  @override
  Future<void> load(
    Iterable<HomeShortcut> shortcuts,
    String uid,
    void Function(HomeShortcut shortcut, ShortcutInfo? info) onLoaded,
  ) async {
    for (final s in shortcuts) {
      onLoaded(
        s,
        failing.contains(s)
            ? null
            : (title: s.label, value: '68%', detail: 'Last 30 days'),
      );
    }
  }
}
