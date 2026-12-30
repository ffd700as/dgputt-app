import 'package:dgputt/api/techdisc_api.dart';
import 'package:dgputt/models/putt_check.dart';
import 'package:dgputt/providers/putt_check_provider.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/fake_putt_check.dart';

void main() {
  late FakeTechDisc techDisc;
  late FakeTokenStore tokens;
  late FakePuttCheckService service;
  late PuttCheckProvider check;

  setUp(() {
    techDisc = FakeTechDisc();
    tokens = FakeTokenStore('abc');
    service = FakePuttCheckService();
    check = PuttCheckProvider(
      tokens: tokens,
      service: service,
      createApi: () => techDisc,
      retryDelay: Duration.zero,
    );
  });

  tearDown(() => check.dispose());

  Future<void> startRound() async {
    await check.load();
    check.start(3);
    await pumpEventQueue();
  }

  Future<void> arrive(TechDiscThrow data) async {
    techDisc.arrive(data);
    await pumpEventQueue();
  }

  test('asks for a token first, and trims what is pasted', () async {
    tokens.token = null;
    await check.load();
    expect(check.stage, PuttCheckStage.connect);

    await check.connect(' new\ntoken ');
    expect(tokens.token, 'newtoken');
    expect(check.stage, PuttCheckStage.chooseDistance);
  });

  test('does not keep a token TechDisc turns down', () async {
    tokens.token = null;
    await check.load();
    techDisc.timeError = const TechDiscAuthException();

    await check.connect('wrong');
    expect(tokens.token, isNull);
    expect(check.stage, PuttCheckStage.connect);
    expect(check.message, isNotNull);
    expect(check.busy, isFalse);
  });

  test('pairs each throw with the make or miss, in order', () async {
    await startRound();
    await arrive(putt(1, speed: 17));
    await arrive(putt(2, speed: 19));
    check.log(made: true);
    check.log(made: false);

    expect(check.putts.map((p) => (p.made, p.data!.id)), [
      (true, 't1'),
      (false, 't2'),
    ]);
    expect(techDisc.askedAfter, [1000, 1001, 1002]);
  });

  test(
    'keeps the same place after a wait without throws or an error',
    () async {
      await startRound();
      await arrive(putt(5));
      techDisc.timeOut();
      await pumpEventQueue();
      techDisc.fail(const TechDiscException(500));
      await pumpEventQueue();
      expect(techDisc.askedAfter, [1000, 1005, 1005, 1005]);
      expect(check.waiting, hasLength(1));

      techDisc.fail(const TechDiscCursorException());
      await pumpEventQueue();
      expect(techDisc.askedAfter.last, 1000);
    },
  );

  test('skip drops a throw, undo asks about it again', () async {
    await startRound();
    await arrive(putt(1));
    check.skipThrow();
    expect(check.waiting, isEmpty);
    expect(check.putts, isEmpty);

    await arrive(putt(2));
    check.log(made: true);
    check.undo();
    expect(check.putts, isEmpty);
    expect(check.waiting.single.id, 't2');
  });

  test('a token that expires mid-round does not lose the putts', () async {
    await startRound();
    await arrive(putt(1));
    check.log(made: true);
    techDisc.fail(const TechDiscAuthException());
    await pumpEventQueue();
    expect(check.stage, PuttCheckStage.connect);

    await check.connect('fresh');
    await pumpEventQueue();
    expect(check.stage, PuttCheckStage.putting);
    expect(check.putts, hasLength(1));
    expect(techDisc.tokens.last, 'fresh');
  });

  test('finishes after 20 putts and saves once, also after a retry', () async {
    await startRound();
    for (int i = 0; i < PuttCheckSession.length; i++) {
      check.log(made: i.isEven);
    }
    expect(check.stage, PuttCheckStage.finished);

    service.failNextSave = true;
    await check.save();
    expect(check.saved, isFalse);
    expect(check.message, isNotNull);

    await check.save();
    expect(check.saved, isTrue);
    expect(service.stored, hasLength(1));
    expect(check.history.single.makes, 10);
  });
}
