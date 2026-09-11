import 'dart:io';

import 'package:fd_application/fd_application.dart';
import 'package:fd_data/fd_data.dart';
import 'package:fd_domain/fd_domain.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:test/test.dart';

import '../support/ecdsa_p256_key.dart';

const device = DeviceContext(
  organizationId: OrganizationId('01920000-0000-7000-8000-0000000000a1'),
  deviceId: DeviceId('01920000-0000-7000-8000-0000000000d1'),
);
final issued = File(
  '../../../contracts/fixtures/v1/token-response/valid/issued.json',
).readAsStringSync();

DeviceEnrolmentService service(MockClient http, CredentialStore store) =>
    DeviceEnrolmentService(
      client: EnrolmentClient(
        baseUrl: Uri.parse('http://api.test'),
        httpClient: http,
      ),
      key: EcdsaP256TestKey(),
      store: store,
      device: device,
      integrityToken: 'local-dev',
    );

void main() {
  test(
    'enrolling stores the token pair; the device is then enrolled',
    () async {
      final store = InMemoryCredentialStore();
      final enrolment = service(
        MockClient((_) async => http.Response(issued, 200)),
        store,
      );

      expect(await enrolment.isEnrolled(), isFalse);
      await enrolment.enrol('ABC123');

      expect(await enrolment.isEnrolled(), isTrue);
      expect(await store.read(), isNotNull);
    },
  );

  test("the server's refusal becomes the port's EnrolmentRefused", () async {
    final store = InMemoryCredentialStore();
    final enrolment = service(
      MockClient(
        (_) async => http.Response('{"detail": "unknown enrolment code"}', 403),
      ),
      store,
    );

    await expectLater(
      enrolment.enrol('WRONG'),
      throwsA(
        isA<EnrolmentRefused>().having(
          (e) => e.reason,
          'reason',
          'unknown enrolment code',
        ),
      ),
    );
    expect(await store.read(), isNull);
  });
}
