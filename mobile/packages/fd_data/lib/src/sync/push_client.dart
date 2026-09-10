import 'dart:convert';

import 'package:fd_application/fd_application.dart';
import 'package:fd_domain/fd_domain.dart';
import 'package:http/http.dart' as http;

// The server answered with something other than 200, so the whole batch failed.
final class SyncPushException extends SyncFailure {
  SyncPushException(this.statusCode, this.body)
    : super('HTTP $statusCode: $body');

  final int statusCode;
  final String body;
}

// POST /v1/sync/push (contracts/sync/v1). Phase 1 drives it from the drift outbox and
// background sync.
final class SyncPushClient implements SyncGateway {
  SyncPushClient({
    required this.baseUrl,
    required http.Client httpClient,
    required Map<String, String> authHeaders,
  }) : _http = httpClient,
       _authHeaders = Map.unmodifiable(authHeaders);

  final Uri baseUrl;
  final http.Client _http;
  final Map<String, String> _authHeaders;

  @override
  Future<PushResult> push({
    required DeviceId deviceId,
    required List<CaseEvent> events,
  }) async {
    final http.Response response;
    try {
      response = await _http.post(
        baseUrl.resolve('/v1/sync/push'),
        headers: {'content-type': 'application/json', ..._authHeaders},
        body: jsonEncode({
          'device_id': deviceId,
          'events': [for (final e in events) e.toEnvelopeJson()],
        }),
      );
    } on http.ClientException catch (error) {
      throw SyncFailure('network error: ${error.message}');
    }
    final text = utf8.decode(response.bodyBytes);
    if (response.statusCode != 200) {
      throw SyncPushException(response.statusCode, text);
    }
    final json = jsonDecode(text) as Map<String, Object?>;
    return PushResult(
      accepted: [
        for (final a
            in (json['accepted']! as List).cast<Map<String, Object?>>())
          AcceptedEvent(
            eventId: EventId(a['event_id']! as String),
            serverSeq: a['server_seq']! as int,
            duplicate: a['duplicate']! as bool,
          ),
      ],
      rejected: [
        for (final r
            in (json['rejected']! as List).cast<Map<String, Object?>>())
          RejectedEvent(
            eventId: EventId(r['event_id']! as String),
            reason: r['reason']! as String,
            retryable: r['retryable']! as bool,
          ),
      ],
    );
  }
}
