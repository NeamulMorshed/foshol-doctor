import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:fd_application/fd_application.dart';
import 'package:fd_data/fd_data.dart';
import 'package:fd_domain/fd_domain.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:test/test.dart';

const _fixtures = '../../../contracts/fixtures/v1';
const device = DeviceContext(
  organizationId: OrganizationId('01920000-0000-7000-8000-0000000000a1'),
  deviceId: DeviceId('01920000-0000-7000-8000-0000000000d1'),
);

final class FixedKey implements DeviceKey {
  @override
  Future<Uint8List> publicKeyDer() async => Uint8List.fromList([1, 2, 3]);

  @override
  Future<Uint8List> sign(Uint8List message) async =>
      Uint8List.fromList([9, ...message]);
}

void main() {
  test('enrols with the contract body and parses the token response', () async {
    late http.Request sent;
    final client = EnrolmentClient(
      baseUrl: Uri.parse('http://api.test'),
      httpClient: MockClient((request) async {
        sent = request;
        return http.Response(
          File(
            '$_fixtures/token-response/valid/issued.json',
          ).readAsStringSync(),
          200,
          headers: {'content-type': 'application/json'},
        );
      }),
    );

    final tokens = await client.enrol(
      device: device,
      key: FixedKey(),
      enrolmentCode: 'ABCD-EFGH-23',
      integrityToken: 'local-dev',
    );

    expect(sent.url.path, '/v1/devices/enrol');
    expect(jsonDecode(sent.body), {
      'device_id': device.deviceId,
      'organization_id': device.organizationId,
      'public_key': base64Encode([1, 2, 3]),
      'enrolment_code': 'ABCD-EFGH-23',
      'integrity_token': 'local-dev',
    });
    expect(tokens.organizationId, device.organizationId);
    expect(tokens.accessExpiresAt, DateTime.utc(2026, 9, 28, 9));
    expect(tokens.refreshToken, startsWith('fixture-refresh'));
  });

  test('a refusal carries the server reason', () async {
    final client = EnrolmentClient(
      baseUrl: Uri.parse('http://api.test'),
      httpClient: MockClient(
        (_) async => http.Response(jsonEncode({'detail': 'invalid_code'}), 403),
      ),
    );

    await expectLater(
      client.enrol(
        device: device,
        key: FixedKey(),
        enrolmentCode: 'X',
        integrityToken: 'local-dev',
      ),
      throwsA(
        isA<EnrolmentRejected>()
            .having((e) => e.statusCode, 'statusCode', 403)
            .having((e) => e.reason, 'reason', 'invalid_code'),
      ),
    );
  });
}
