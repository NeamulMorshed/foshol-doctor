import 'dart:convert';

import 'package:fd_application/fd_application.dart';
import 'package:http/http.dart' as http;

final class SyncPullException extends SyncFailure {
  SyncPullException(this.statusCode, this.body)
    : super('HTTP $statusCode: $body');

  final int statusCode;
  final String body;
}

// GET /v1/sync/pull (contracts/sync/v1/pull-response.schema.json).
final class SyncPullClient implements PullGateway {
  SyncPullClient({
    required this.baseUrl,
    required http.Client httpClient,
    Map<String, String> authHeaders = const {},
  }) : _http = httpClient,
       _authHeaders = Map.unmodifiable(authHeaders);

  final Uri baseUrl;
  final http.Client _http;
  final Map<String, String> _authHeaders;

  @override
  Future<PullPage> pull({required int cursor, required int limit}) async {
    final http.Response response;
    try {
      response = await _http.get(
        baseUrl
            .resolve('/v1/sync/pull')
            .replace(queryParameters: {'cursor': '$cursor', 'limit': '$limit'}),
        headers: _authHeaders,
      );
    } on http.ClientException catch (error) {
      throw SyncFailure('network error: ${error.message}');
    }
    final text = utf8.decode(response.bodyBytes);
    if (response.statusCode != 200) {
      throw SyncPullException(response.statusCode, text);
    }
    final json = jsonDecode(text) as Map<String, Object?>;
    return PullPage(
      events: [
        for (final e in (json['events']! as List).cast<Map<String, Object?>>())
          PulledEvent(serverSeq: e['server_seq']! as int, json: e),
      ],
      nextCursor: json['next_cursor']! as int,
      hasMore: json['has_more']! as bool,
      serverTime: DateTime.parse(json['server_time']! as String),
    );
  }
}
