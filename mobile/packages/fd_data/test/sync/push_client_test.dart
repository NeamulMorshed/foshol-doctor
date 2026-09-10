import 'dart:convert';
import 'dart:io';

import 'package:fd_application/fd_application.dart';
import 'package:fd_data/fd_data.dart';
import 'package:fd_domain/fd_domain.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:test/test.dart';

const _fixtures = '../../../contracts/fixtures/v1';

CaseEvent fixtureEvent() => CaseEvent.fromJson(
  jsonDecode(
        File('$_fixtures/events/valid/case_opened.json').readAsStringSync(),
      )
      as Map<String, Object?>,
);

void main() {
  test(
    'posts contract envelopes with auth headers and parses the contract response',
    () async {
      late http.Request sent;
      final client = SyncPushClient(
        baseUrl: Uri.parse('http://api.test'),
        httpClient: MockClient((request) async {
          sent = request;
          return http.Response(
            File(
              '$_fixtures/push-response/valid/mixed.json',
            ).readAsStringSync(),
            200,
            headers: {'content-type': 'application/json'},
          );
        }),
        authHeaders: {'X-Dev-Device-Id': 'device-1'},
      );
      final event = fixtureEvent();

      final result = await client.push(
        deviceId: event.deviceId,
        events: [event],
      );

      expect(sent.method, 'POST');
      expect(sent.url.path, '/v1/sync/push');
      expect(sent.headers['X-Dev-Device-Id'], 'device-1');
      final body = jsonDecode(sent.body) as Map<String, Object?>;
      expect(body['device_id'], event.deviceId);
      expect(body['events'], [event.toEnvelopeJson()]);
      expect([for (final a in result.accepted) a.serverSeq], [41, 17]);
      expect(result.accepted.last.duplicate, isTrue);
      expect(result.rejected.single.reason, 'conflict');
      expect(result.rejected.single.retryable, isFalse);
    },
  );

  test(
    'a non-200 answer raises SyncPushException carrying the status code',
    () async {
      final client = SyncPushClient(
        baseUrl: Uri.parse('http://api.test'),
        httpClient: MockClient(
          (_) async => http.Response('device enrolment required', 401),
        ),
        authHeaders: const {},
      );
      final event = fixtureEvent();

      await expectLater(
        client.push(deviceId: event.deviceId, events: [event]),
        throwsA(
          isA<SyncPushException>().having(
            (e) => e.statusCode,
            'statusCode',
            401,
          ),
        ),
      );
    },
  );

  test(
    'a network failure is a SyncFailure, never a transport exception',
    () async {
      final client = SyncPushClient(
        baseUrl: Uri.parse('http://api.test'),
        httpClient: MockClient(
          (_) async => throw http.ClientException('Connection refused'),
        ),
        authHeaders: const {},
      );
      final event = fixtureEvent();

      await expectLater(
        client.push(deviceId: event.deviceId, events: [event]),
        throwsA(
          isA<SyncFailure>().having(
            (e) => e.message,
            'message',
            contains('Connection refused'),
          ),
        ),
      );
    },
  );
}
