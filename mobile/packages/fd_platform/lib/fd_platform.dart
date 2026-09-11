import 'dart:typed_data';

import 'package:flutter/services.dart';

// Fasol Doctor's Android code (phase-1b decision P1b-3). farmer_app adapts these calls to
// the ports that need them (DeviceKey, CredentialStore, Voice, Dialer); nothing else
// imports this package.
class FdPlatform {
  FdPlatform({MethodChannel? channel})
    : _channel = channel ?? const MethodChannel(channelName);

  static const channelName = 'dev.fasoldoctor/fd_platform';
  static final _secretName = RegExp(r'^[a-z_]{1,32}$');

  final MethodChannel _channel;

  Future<String> filesDir() async =>
      (await _channel.invokeMethod<String>('filesDir'))!;

  Future<int> freeBytes() async =>
      (await _channel.invokeMethod<int>('freeBytes'))!;

  // SubjectPublicKeyInfo, DER.
  Future<Uint8List> devicePublicKey() async =>
      (await _channel.invokeMethod<Uint8List>('devicePublicKey'))!;

  // SHA256withECDSA over message, DER.
  Future<Uint8List> deviceSign(Uint8List message) async => (await _channel
      .invokeMethod<Uint8List>('deviceSign', {'message': message}))!;

  Future<Uint8List?> readSecret(String name) =>
      _channel.invokeMethod<Uint8List>('readSecret', {'name': _checked(name)});

  Future<void> writeSecret(String name, Uint8List bytes) =>
      _channel.invokeMethod<void>('writeSecret', {
        'name': _checked(name),
        'bytes': bytes,
      });

  Future<void> deleteSecret(String name) =>
      _channel.invokeMethod<void>('deleteSecret', {'name': _checked(name)});

  Future<void> dial(String number) =>
      _channel.invokeMethod<void>('dial', {'number': number});

  // Completes when the utterance ends. False when the phone couldn't speak it (no
  // engine, no voice for the language, or an error).
  Future<bool> speak(String text, {String language = 'bn-BD'}) async {
    try {
      return await _channel.invokeMethod<bool>('speak', {
            'text': text,
            'language': language,
          }) ??
          false;
    } on PlatformException {
      return false;
    }
  }

  Future<void> stopSpeaking() => _channel.invokeMethod<void>('stopSpeaking');

  static String _checked(String name) {
    if (!_secretName.hasMatch(name)) {
      throw ArgumentError.value(name, 'name', 'must match [a-z_]{1,32}');
    }
    return name;
  }
}
