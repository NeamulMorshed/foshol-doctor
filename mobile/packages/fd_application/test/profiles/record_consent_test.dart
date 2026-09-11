import 'package:fd_application/fd_application.dart';
import 'package:fd_application/testing.dart';
import 'package:fd_domain/fd_domain.dart';
import 'package:test/test.dart';

const profileId = ProfileId('01920000-0000-7000-8000-0000000000f1');
const device = DeviceContext(
  organizationId: OrganizationId('01920000-0000-7000-8000-0000000000a1'),
  deviceId: DeviceId('01920000-0000-7000-8000-0000000000d1'),
);
const pack = 'fixture-rice@0.1.0';
const grant = GrantConsent(consentTextVersion: 'bn-2026-09-v1');

void main() {
  late InMemoryCaseEventStore store;
  late RecordConsent record;

  setUp(() {
    store = InMemoryCaseEventStore();
    record = RecordConsent(
      store: store,
      rules: FakeAgronomyRules(activeVersion: pack, packs: {pack: CaseRules()}),
      clock: FixedClock(DateTime.utc(2026, 9, 28, 8)),
      ids: SequentialIds(),
      device: device,
    );
  });

  test(
    'a grant is written to the profile\'s consent stream and queued for sync',
    () async {
      final outcome = await record(profileId: profileId, command: grant);

      expect(
        outcome,
        isA<ConsentRecorded>().having(
          (o) => o.status,
          'status',
          ConsentStatus.granted,
        ),
      );
      final event = (outcome as ConsentRecorded).event;
      expect((event.caseId, event.profileId), (CaseId(profileId), profileId));
      expect(event.type, CaseEventType.consentGranted);
      expect(event.contentVersion, pack);
      expect(await store.pending(limit: 10), hasLength(1));
    },
  );

  test('a withdrawal is recorded and a later grant is refused', () async {
    await record(profileId: profileId, command: grant);

    final withdrawn = await record(
      profileId: profileId,
      command: const WithdrawConsent(),
    );
    final regrant = await record(profileId: profileId, command: grant);

    expect(
      withdrawn,
      isA<ConsentRecorded>().having(
        (o) => o.status,
        'status',
        ConsentStatus.withdrawn,
      ),
    );
    expect(
      regrant,
      isA<ConsentCommandRejected>().having(
        (o) => o.reason,
        'reason',
        ConsentRejection.withdrawnIsFinal,
      ),
    );
    expect(await store.eventsFor(CaseId(profileId)), hasLength(2));
  });
}
