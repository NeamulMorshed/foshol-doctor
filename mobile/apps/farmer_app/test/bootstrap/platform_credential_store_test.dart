import 'dart:typed_data';

import 'package:farmer_app/bootstrap/platform_credential_store.dart';
import 'package:fd_data/fd_data.dart';
import 'package:fd_domain/fd_domain.dart';
import 'package:fd_platform/fd_platform.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('the token pair round-trips through the sealed secret', () async {
    final secrets = <String, Uint8List>{};
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel(FdPlatform.channelName), (
          call,
        ) async {
          final args = (call.arguments as Map).cast<String, Object?>();
          return switch (call.method) {
            'readSecret' => secrets[args['name']],
            'writeSecret' =>
              secrets[args['name']! as String] = args['bytes']! as Uint8List,
            'deleteSecret' => secrets.remove(args['name']),
            _ => null,
          };
        });
    final store = PlatformCredentialStore(FdPlatform());
    final tokens = DeviceTokens(
      organizationId: const OrganizationId(
        '01920000-0000-7000-8000-0000000000a1',
      ),
      accessToken: 'access',
      accessExpiresAt: DateTime.utc(2026, 9, 28, 9),
      refreshToken: 'refresh',
      refreshExpiresAt: DateTime.utc(2026, 12, 27),
    );

    expect(await store.read(), isNull);
    await store.write(tokens);
    expect((await store.read())!.refreshToken, 'refresh');
    expect(secrets.keys, ['device_tokens']);
    await store.clear();
    expect(await store.read(), isNull);
  });

  test(
    'a secret_unreadable secret reads as absent, and is deleted '
    '(Task 11 review round 2): the key that sealed it is gone for good',
    () async {
      final secrets = <String, Uint8List>{
        'device_tokens': Uint8List.fromList([1, 2, 3]),
      };
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
            const MethodChannel(FdPlatform.channelName),
            (call) async {
              final args = (call.arguments as Map).cast<String, Object?>();
              return switch (call.method) {
                'readSecret' => throw PlatformException(
                  code: 'secret_unreadable',
                ),
                'writeSecret' =>
                  secrets[args['name']! as String] =
                      args['bytes']! as Uint8List,
                'deleteSecret' => secrets.remove(args['name']),
                _ => null,
              };
            },
          );
      final store = PlatformCredentialStore(FdPlatform());

      expect(await store.read(), isNull);
      expect(secrets.containsKey('device_tokens'), isFalse);
    },
  );

  test(
    'a passing Keystore error reads as absent, but is NOT deleted '
    '(Task 11 review round 2): the pass is skipped and tried again later',
    () async {
      final secrets = <String, Uint8List>{
        'device_tokens': Uint8List.fromList([1, 2, 3]),
      };
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
            const MethodChannel(FdPlatform.channelName),
            (call) async {
              final args = (call.arguments as Map).cast<String, Object?>();
              return switch (call.method) {
                'readSecret' => throw PlatformException(code: 'fd_platform'),
                'writeSecret' =>
                  secrets[args['name']! as String] =
                      args['bytes']! as Uint8List,
                'deleteSecret' => secrets.remove(args['name']),
                _ => null,
              };
            },
          );
      final store = PlatformCredentialStore(FdPlatform());

      expect(await store.read(), isNull);
      expect(secrets.containsKey('device_tokens'), isTrue);
    },
  );
}
