import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:fd_application/fd_application.dart';
import 'package:fd_data/fd_data.dart';
import 'package:fd_domain/fd_domain.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:test/test.dart';

final now = DateTime.utc(2026, 9, 28, 8);

DeviceTokens tokens(String access, {required DateTime accessExpiresAt}) =>
    DeviceTokens(
      organizationId: const OrganizationId(
        '01920000-0000-7000-8000-0000000000a1',
      ),
      accessToken: access,
      accessExpiresAt: accessExpiresAt,
      refreshToken: 'refresh-$access',
      refreshExpiresAt: accessExpiresAt.add(const Duration(days: 90)),
    );

String tokenResponse(String access) => jsonEncode({
  'organization_id': '01920000-0000-7000-8000-0000000000a1',
  'access_token': access,
  'access_expires_at': '2026-09-28T10:00:00.000Z',
  'refresh_token': 'refresh-$access',
  'refresh_expires_at': '2026-12-27T10:00:00.000Z',
});

final class EchoKey implements DeviceKey {
  @override
  Future<Uint8List> publicKeyDer() async => Uint8List(0);

  @override
  Future<Uint8List> sign(Uint8List message) async =>
      Uint8List.fromList([7, ...message]);
}

void main() {
  late InMemoryCredentialStore store;

  setUp(() => store = InMemoryCredentialStore());

  AuthSession session(MockClient client) => AuthSession(
    baseUrl: Uri.parse('http://api.test'),
    httpClient: client,
    store: store,
    key: EchoKey(),
    now: () => now,
  );

  test('a fresh access token is used as it is', () async {
    await store.write(
      tokens('a1', accessExpiresAt: now.add(const Duration(hours: 1))),
    );
    final client = MockClient((_) async => fail('no request expected'));

    expect(await session(client).accessToken(), 'a1');
  });

  test('a token about to expire is refreshed with a signed request', () async {
    await store.write(
      tokens('a1', accessExpiresAt: now.add(const Duration(seconds: 30))),
    );
    late http.Request sent;
    final client = MockClient((request) async {
      sent = request;
      return http.Response(tokenResponse('a2'), 200);
    });

    expect(await session(client).accessToken(), 'a2');
    expect(sent.url.path, '/v1/auth/refresh');
    expect(jsonDecode(sent.body), {
      'refresh_token': 'refresh-a1',
      'signature': base64Encode([7, ...utf8.encode('refresh-a1')]),
    });
    expect((await store.read())!.refreshToken, 'refresh-a2');
  });

  test('concurrent callers share one refresh', () async {
    await store.write(tokens('a1', accessExpiresAt: now));
    var refreshes = 0;
    final gate = Completer<void>();
    final client = MockClient((_) async {
      refreshes++;
      await gate.future;
      return http.Response(tokenResponse('a2'), 200);
    });
    final auth = session(client);

    final both = Future.wait([auth.accessToken(), auth.accessToken()]);
    gate.complete();

    expect(await both, ['a2', 'a2']);
    expect(refreshes, 1);
  });

  test(
    'a refused refresh forgets the tokens: the device must enrol again',
    () async {
      await store.write(tokens('a1', accessExpiresAt: now));
      final client = MockClient(
        (_) async => http.Response('{"detail":"reused"}', 401),
      );

      await expectLater(
        session(client).accessToken(),
        throwsA(
          isA<DeviceNotEnrolled>().having(
            (e) => e,
            'is a SyncFailure',
            isA<SyncFailure>(),
          ),
        ),
      );
      expect(await store.read(), isNull);
    },
  );

  test('without tokens the device is not enrolled', () async {
    await expectLater(
      session(
        MockClient((_) async => fail('no request expected')),
      ).accessToken(),
      throwsA(isA<DeviceNotEnrolled>()),
    );
  });
}
