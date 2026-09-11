import 'package:fd_domain/fd_domain.dart';
import 'package:test/test.dart';

const granted = ConsentGranted(consentTextVersion: 'bn-2026-09-v1');
const withdrawn = ConsentWithdrawn();

void main() {
  group('statusOf', () {
    test('no consent events means none', () {
      expect(ConsentRules.statusOf(const []), ConsentStatus.none);
    });

    test('a grant means granted', () {
      expect(ConsentRules.statusOf(const [granted]), ConsentStatus.granted);
    });

    test(
      'a withdrawal wins in any order, and a later grant never undoes it',
      () {
        expect(
          ConsentRules.statusOf(const [granted, withdrawn]),
          ConsentStatus.withdrawn,
        );
        expect(
          ConsentRules.statusOf(const [withdrawn, granted]),
          ConsentStatus.withdrawn,
        );
        expect(
          ConsentRules.statusOf(const [granted, withdrawn, granted]),
          ConsentStatus.withdrawn,
        );
      },
    );

    test('other payloads in the stream are ignored', () {
      expect(
        ConsentRules.statusOf(const [
          CaseOpened(cropId: 'rice', unionId: 'u1'),
          granted,
        ]),
        ConsentStatus.granted,
      );
    });
  });

  group('decide', () {
    const grant = GrantConsent(consentTextVersion: 'bn-2026-09-v1');
    const withdraw = WithdrawConsent();

    test('a first grant is accepted', () {
      expect(
        ConsentRules.decide(grant, ConsentStatus.none),
        isA<ConsentAccepted>().having((a) => a.event, 'event', granted),
      );
    });

    test('a granted profile can withdraw', () {
      expect(
        ConsentRules.decide(withdraw, ConsentStatus.granted),
        isA<ConsentAccepted>().having((a) => a.event, 'event', withdrawn),
      );
    });

    test('everything else is rejected with its reason', () {
      final cases = {
        (grant, ConsentStatus.granted): ConsentRejection.alreadyGranted,
        (grant, ConsentStatus.withdrawn): ConsentRejection.withdrawnIsFinal,
        (withdraw, ConsentStatus.none): ConsentRejection.notGranted,
        (withdraw, ConsentStatus.withdrawn): ConsentRejection.alreadyWithdrawn,
      };
      for (final MapEntry(key: (command, status), value: reason)
          in cases.entries) {
        expect(
          ConsentRules.decide(command, status),
          isA<ConsentRejected>().having((r) => r.reason, 'reason', reason),
          reason: '$command in $status',
        );
      }
    });
  });
}
