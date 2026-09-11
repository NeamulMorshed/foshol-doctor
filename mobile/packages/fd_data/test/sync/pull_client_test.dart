import 'dart:io';

import 'package:fd_application/fd_application.dart';
import 'package:fd_data/fd_data.dart';
import 'package:fd_domain/fd_domain.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:test/test.dart';

const _fixtures = '../../../contracts/fixtures/v1';

void main() {
  test(
    'gets the page after the cursor and parses the contract response',
    () async {
      late http.Request sent;
      final client = SyncPullClient(
        baseUrl: Uri.parse('http://api.test'),
        httpClient: MockClient((request) async {
          sent = request;
          return http.Response(
            File(
              '$_fixtures/pull-response/valid/one_event.json',
            ).readAsStringSync(),
            200,
            headers: {'content-type': 'application/json'},
          );
        }),
      );

      final page = await client.pull(cursor: 41, limit: 200);

      expect((sent.method, sent.url.path), ('GET', '/v1/sync/pull'));
      expect(sent.url.queryParameters, {'cursor': '41', 'limit': '200'});
      expect(page.events.single.serverSeq, 42);
      expect(
        CaseEvent.fromJson(page.events.single.json).payloadSha256,
        'baf27153e160b346a8f97d85aefc093c7da298ac00feccd98a090bc8e8f3b9f2',
      );
      expect((page.nextCursor, page.hasMore), (42, false));
      expect(page.serverTime, DateTime.utc(2026, 9, 28, 8));
    },
  );

  test(
    'a non-200 answer is a SyncPullException, which is a SyncFailure',
    () async {
      final client = SyncPullClient(
        baseUrl: Uri.parse('http://api.test'),
        httpClient: MockClient((_) async => http.Response('expired', 401)),
      );

      await expectLater(
        client.pull(cursor: 0, limit: 200),
        throwsA(
          isA<SyncPullException>()
              .having((e) => e.statusCode, 'statusCode', 401)
              .having((e) => e, 'is a SyncFailure', isA<SyncFailure>()),
        ),
      );
    },
  );

  test('a network error is a SyncFailure', () async {
    final client = SyncPullClient(
      baseUrl: Uri.parse('http://api.test'),
      httpClient: MockClient((_) async => throw http.ClientException('down')),
    );

    await expectLater(
      client.pull(cursor: 0, limit: 200),
      throwsA(isA<SyncFailure>()),
    );
  });
}
