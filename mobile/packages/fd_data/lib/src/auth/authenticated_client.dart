import 'package:http/http.dart' as http;

import 'auth_session.dart';

// Adds the device's bearer token. On a 401 it refreshes once and retries once; a second
// 401 goes back to the caller.
final class AuthenticatedClient extends http.BaseClient {
  AuthenticatedClient(this._inner, this._session);

  final http.Client _inner;
  final AuthSession _session;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final first = await _inner.send(
      _withToken(request, await _session.accessToken()),
    );
    if (first.statusCode != 401) return first;
    await first.stream.drain<void>();
    await _session.refresh();
    return _inner.send(_withToken(request, await _session.accessToken()));
  }

  // A request can be sent only once, so each attempt sends a copy.
  static http.Request _withToken(http.BaseRequest original, String token) {
    if (original is! http.Request) {
      throw ArgumentError.value(
        original,
        'request',
        'only http.Request can be retried',
      );
    }
    return http.Request(original.method, original.url)
      ..followRedirects = original.followRedirects
      ..persistentConnection = original.persistentConnection
      ..headers.addAll(original.headers)
      ..headers['Authorization'] = 'Bearer $token'
      ..bodyBytes = original.bodyBytes;
  }

  @override
  void close() => _inner.close();
}
