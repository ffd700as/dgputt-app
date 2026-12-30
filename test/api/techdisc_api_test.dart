import 'package:dgputt/api/techdisc_api.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

TechDiscApi _answering(
  http.Response response, {
  void Function(http.Request)? onRequest,
}) => TechDiscApi(
  client: MockClient((request) async {
    onRequest?.call(request);
    return response;
  }),
);

void main() {
  test('waits for the throw after the given time, with the token', () async {
    late http.Request sent;
    final api = _answering(
      http.Response(
        '{"id":"t1","throwTime":2000,"speedMph":18.5,"spinRpm":-320,'
        '"wobble":4,"noseAngle":6.1,"hyzerAngle":-3,"launchAngle":12}',
        200,
      ),
      onRequest: (request) => sent = request,
    );

    final data = await api.waitForThrow('abc', afterTime: 1000);

    expect(
      sent.url.toString(),
      'https://api.techdisc.com/v2/throws/latest/wait?after_time=1000',
    );
    expect(sent.headers['Authorization'], 'Bearer abc');
    expect(data!.throwTime, 2000);
    expect(data.speedMph, 18.5);
    expect(data.spinRpm, -320);
    expect(data.wobble, 4);
  });

  test('a slow throw has a speed only', () async {
    final api = _answering(
      http.Response(
        '{"id":"t1","throwTime":2,"speedMph":9,"warningStatus":"LOW_SPEED"}',
        200,
      ),
    );
    final data = await api.waitForThrow('abc', afterTime: 1);
    expect(data!.speedMph, 9);
    expect(data.spinRpm, isNull);
  });

  test('no throw within the wait is null', () async {
    final api = _answering(http.Response('', 204));
    expect(await api.waitForThrow('abc', afterTime: 1), isNull);
  });

  test('tells a bad token, a bad cursor and a rate limit apart', () async {
    Future<void> wait(http.Response response) =>
        _answering(response).waitForThrow('abc', afterTime: 1);

    await expectLater(
      wait(http.Response('{}', 401)),
      throwsA(isA<TechDiscAuthException>()),
    );
    await expectLater(
      wait(http.Response('{}', 404)),
      throwsA(isA<TechDiscCursorException>()),
    );
    await expectLater(
      wait(http.Response('{}', 429, headers: {'retry-after': '7'})),
      throwsA(
        isA<TechDiscException>().having(
          (e) => e.retryAfter,
          'retryAfter',
          const Duration(seconds: 7),
        ),
      ),
    );
  });
}
