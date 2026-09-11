import 'package:fd_application/fd_application.dart';
import 'package:fd_application/testing.dart';
import 'package:test/test.dart';

void main() {
  test('connects with the code as typed, minus spaces', () async {
    final enrolment = FakeDeviceEnrolment();

    final outcome = await ConnectDevice(enrolment: enrolment)(' ABC123 ');

    expect(outcome, isA<Connected>());
    expect(enrolment.codes, ['ABC123']);
    expect(await enrolment.isEnrolled(), isTrue);
  });

  test('a code the server refuses says why', () async {
    final outcome = await ConnectDevice(
      enrolment: FakeDeviceEnrolment(refuse: 'unknown enrolment code'),
    )('ABC123');

    expect(
      outcome,
      isA<ConnectRefused>().having(
        (r) => r.reason,
        'reason',
        'unknown enrolment code',
      ),
    );
  });

  test('no network is not a refusal', () async {
    final outcome = await ConnectDevice(
      enrolment: FakeDeviceEnrolment(offline: true),
    )('ABC123');

    expect(outcome, isA<ConnectUnavailable>());
  });

  test('an empty code never reaches the server', () async {
    final enrolment = FakeDeviceEnrolment();

    expect(
      await ConnectDevice(enrolment: enrolment)('   '),
      isA<ConnectRefused>(),
    );
    expect(enrolment.codes, isEmpty);
  });

  test(
    'an error the port does not document becomes ConnectUnavailable, not a crash',
    () async {
      final outcome = await ConnectDevice(
        enrolment: FakeDeviceEnrolment(crash: Exception('keystore gone')),
      )('ABC123');

      expect(outcome, isA<ConnectUnavailable>());
    },
  );
}
