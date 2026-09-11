import 'dart:convert';
import 'dart:typed_data';

import 'package:fd_data/fd_data.dart';
import 'package:fd_domain/fd_domain.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:test/test.dart';

final class EchoKey implements DeviceKey {
  @override
  Future<Uint8List> publicKeyDer() async => Uint8List(0);

  @override
  Future<Uint8List> sign(Uint8List message) async => message;
}

void main() {
  late InMemoryCredentialStore store;
  final seen = <String?>[];

  setUp(() async {
    seen.clear();
    store = InMemoryCredentialStore();
    await store.write(
      DeviceTokens(
        organizationId: const OrganizationId(
          '01920000-0000-7000-8000-0000000000a1',
        ),
        accessToken: 'old',
        accessExpiresAt: DateTime.utc(2099),
        refreshToken: 'refresh-old',
        refreshExpiresAt: DateTime.utc(2099),
      ),
    );
  });

  // /x answers 401 to the "old" token (and to everything when alwaysRefuse is set).
  http.Client client({bool alwaysRefuse = false}) {
    final api = MockClient((request) async {
      if (request.url.path == '/v1/auth/refresh') {
        return http.Response(
          jsonEncode({
            'organization_id': '01920000-0000-7000-8000-0000000000a1',
            'access_token': 'new',
            'access_expires_at': '2099-01-01T00:00:00.000Z',
            'refresh_token': 'refresh-new',
            'refresh_expires_at': '2099-01-01T00:00:00.000Z',
          }),
          200,
        );
      }
      seen.add(request.headers['Authorization']);
      final refused =
          alwaysRefuse || request.headers['Authorization'] == 'Bearer old';
      return http.Response(
        refused ? 'expired' : request.body,
        refused ? 401 : 200,
      );
    });
    final session = AuthSession(
      baseUrl: Uri.parse('http://api.test'),
      httpClient: api,
      store: store,
      key: EchoKey(),
    );
    return AuthenticatedClient(api, session);
  }

  test(
    'adds the bearer token, and on 401 refreshes and retries once with the body',
    () async {
      final response = await client().post(
        Uri.parse('http://api.test/x'),
        body: 'payload',
      );

      expect(seen, ['Bearer old', 'Bearer new']);
      expect((response.statusCode, response.body), (200, 'payload'));
    },
  );

  test('a second 401 is returned as it is, never looped', () async {
    final response = await client(
      alwaysRefuse: true,
    ).get(Uri.parse('http://api.test/x'));

    expect(response.statusCode, 401);
    expect(seen, hasLength(2));
  });
}
