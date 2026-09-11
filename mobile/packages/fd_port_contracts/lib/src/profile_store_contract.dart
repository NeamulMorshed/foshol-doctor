import 'package:fd_application/fd_application.dart';
import 'package:fd_domain/fd_domain.dart';
import 'package:test/test.dart';

const _farmer = FarmerProfile(
  id: ProfileId('01920000-0000-7000-8000-0000000000f1'),
  enteredBy: ProfileRole.farmer,
  language: 'bn',
  unionId: 'fixture-union-1',
  cropId: 'rice',
);

FieldRecord _field(String n) => FieldRecord(
  id: FieldId('01920000-0000-7000-8000-0000000000e$n'),
  profileId: _farmer.id,
  cropId: 'rice',
  unionId: 'fixture-union-1',
);

// Every ProfileStore must pass this, the in-memory fake included.
void profileStoreContract(
  String name,
  Future<ProfileStore> Function() create, {
  Future<void> Function()? dispose,
}) {
  group('$name meets the ProfileStore contract', () {
    late ProfileStore store;

    setUp(() async => store = await create());
    if (dispose != null) tearDown(dispose);

    test('no active profile before first run', () async {
      expect(await store.activeProfile(), isNull);
    });

    test('a saved profile becomes active and reads back whole', () async {
      await store.saveActive(_farmer);
      expect(await store.activeProfile(), _farmer);
    });

    test('saving another profile makes that one active', () async {
      const helped = FarmerProfile(
        id: ProfileId('01920000-0000-7000-8000-0000000000f2'),
        enteredBy: ProfileRole.helper,
        language: 'bn',
        unionId: 'fixture-union-2',
        cropId: 'rice',
      );
      await store.saveActive(_farmer);
      await store.saveActive(helped);
      expect(await store.activeProfile(), helped);
    });

    test('a profile has no field until one is saved', () async {
      await store.saveActive(_farmer);
      expect(await store.firstField(_farmer.id), isNull);

      await store.saveField(_field('1'));
      expect(await store.firstField(_farmer.id), _field('1'));
    });

    test('the first field stays first', () async {
      await store.saveActive(_farmer);
      await store.saveField(_field('1'));
      await store.saveField(_field('2'));
      expect(await store.firstField(_farmer.id), _field('1'));
    });
  });
}
