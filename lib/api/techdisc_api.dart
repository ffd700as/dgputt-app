import 'dart:async';
import 'dart:convert';

import 'package:dgputt/models/putt_check.dart';
import 'package:http/http.dart' as http;

/// The token is missing, wrong, expired or lacks access. Ask for a new one.
class TechDiscAuthException implements Exception {
  const TechDiscAuthException();
}

/// The place in the throw history we waited from is no longer valid. Start
/// again from the current server time.
class TechDiscCursorException implements Exception {
  const TechDiscCursorException();
}

/// Any other failed answer. [retryAfter] is set when TechDisc asks us to slow
/// down.
class TechDiscException implements Exception {
  const TechDiscException(this.statusCode, {this.retryAfter});

  final int statusCode;
  final Duration? retryAfter;

  @override
  String toString() => 'TechDiscException($statusCode)';
}

/// Client for TechDisc's public API: https://api.techdisc.com/v2/docs.
class TechDiscApi {
  TechDiscApi({http.Client? client}) : _client = client ?? http.Client();

  static const String _host = 'api.techdisc.com';

  final http.Client _client;

  /// TechDisc's clock in epoch milliseconds. Also checks the token.
  Future<int> serverTime(String token) async {
    final response = await _get(token, '/v2/time');
    return (_body(response)['time'] as num).toInt();
  }

  /// The newest throw after [afterTime]. TechDisc holds the request for about
  /// a minute; null means nobody threw in that time.
  Future<TechDiscThrow?> waitForThrow(
    String token, {
    required int afterTime,
  }) async {
    final response = await _get(
      token,
      '/v2/throws/latest/wait',
      query: {'after_time': '$afterTime'},
      timeout: const Duration(seconds: 80),
    );
    if (response.statusCode == 204) return null;
    return TechDiscThrow.fromJson(_body(response));
  }

  /// Ends a request that is still waiting for a throw.
  void close() => _client.close();

  Future<http.Response> _get(
    String token,
    String path, {
    Map<String, String>? query,
    Duration timeout = const Duration(seconds: 15),
  }) async {
    final response = await _client
        .get(
          Uri.https(_host, path, query),
          headers: {'Authorization': 'Bearer $token'},
        )
        .timeout(timeout);
    switch (response.statusCode) {
      case 200 || 204:
        return response;
      case 401 || 403:
        throw const TechDiscAuthException();
      case 400 || 404:
        throw const TechDiscCursorException();
      default:
        final seconds = int.tryParse(response.headers['retry-after'] ?? '');
        throw TechDiscException(
          response.statusCode,
          retryAfter: seconds == null ? null : Duration(seconds: seconds),
        );
    }
  }

  Map<String, dynamic> _body(http.Response response) =>
      jsonDecode(response.body) as Map<String, dynamic>;
}
