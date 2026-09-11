import 'dart:typed_data';

import 'package:fd_platform/fd_platform.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel(FdPlatform.channelName);
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  final calls = <MethodCall>[];
  late Object? Function(MethodCall call) answer;
  final platform = FdPlatform();

  setUp(() {
    calls.clear();
    answer = (_) => null;
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      return answer(call);
    });
  });

  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  test('signs with the Keystore key', () async {
    answer = (_) => Uint8List.fromList([1, 2, 3]);

    expect(await platform.deviceSign(Uint8List.fromList([9])), [1, 2, 3]);
    expect(calls.single.method, 'deviceSign');
    expect(calls.single.arguments, {
      'message': Uint8List.fromList([9]),
    });
  });

  test('reads the public key', () async {
    answer = (_) => Uint8List.fromList([48, 89]);
    expect(await platform.devicePublicKey(), [48, 89]);
  });

  test('a missing secret reads as null', () async {
    expect(await platform.readSecret('device_tokens'), isNull);
    expect(calls.single.arguments, {'name': 'device_tokens'});
  });

  test('writes and deletes a secret by name', () async {
    await platform.writeSecret('device_tokens', Uint8List.fromList([7]));
    await platform.deleteSecret('device_tokens');

    expect([for (final c in calls) c.method], ['writeSecret', 'deleteSecret']);
    expect(calls.first.arguments, {
      'name': 'device_tokens',
      'bytes': Uint8List.fromList([7]),
    });
  });

  test('secret names are checked before they reach Kotlin', () {
    expect(
      () => platform.writeSecret('../escape', Uint8List(0)),
      throwsArgumentError,
    );
    expect(calls, isEmpty);
  });

  test('speak reports whether the line was spoken', () async {
    answer = (_) => true;

    expect(await platform.speak('হোম'), isTrue);
    expect(calls.single.arguments, {'text': 'হোম', 'language': 'bn-BD'});
  });

  test('a platform error while speaking counts as not spoken', () async {
    answer = (_) => throw PlatformException(code: 'fd_platform');
    expect(await platform.speak('হোম'), isFalse);
  });

  test('dials a number, and knows the files dir and free space', () async {
    answer = (call) => switch (call.method) {
      'filesDir' => '/data/user/0/app/files',
      'freeBytes' => 123456789,
      _ => null,
    };

    await platform.dial('16123');
    expect(await platform.filesDir(), '/data/user/0/app/files');
    expect(await platform.freeBytes(), 123456789);
    expect(calls.first.arguments, {'number': '16123'});
  });
}
