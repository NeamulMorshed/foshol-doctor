import 'dart:math';
import 'dart:typed_data';

import 'package:fd_data/fd_data.dart';
import 'package:pointycastle/export.dart';

// A software P-256 key for tests; on a phone the key lives in Android Keystore (Phase 1b).
final class EcdsaP256TestKey implements DeviceKey {
  EcdsaP256TestKey() {
    final random = Random.secure();
    final seed = _toBigInt([for (var i = 0; i < 32; i++) random.nextInt(256)]);
    final d = seed % (_domain.n - BigInt.one) + BigInt.one;
    _private = ECPrivateKey(d, _domain);
    _publicPoint = (_domain.G * d)!;
  }

  static final _domain = ECDomainParameters('secp256r1');

  // SubjectPublicKeyInfo header for an uncompressed P-256 point (65 bytes follow).
  static const _spkiPrefix = [
    0x30,
    0x59,
    0x30,
    0x13,
    0x06,
    0x07,
    0x2a,
    0x86,
    0x48,
    0xce,
    0x3d,
    0x02,
    0x01, //
    0x06,
    0x08,
    0x2a,
    0x86,
    0x48,
    0xce,
    0x3d,
    0x03,
    0x01,
    0x07,
    0x03,
    0x42,
    0x00,
  ];

  late final ECPrivateKey _private;
  late final ECPoint _publicPoint;

  @override
  Future<Uint8List> publicKeyDer() async =>
      Uint8List.fromList([..._spkiPrefix, ..._publicPoint.getEncoded(false)]);

  @override
  Future<Uint8List> sign(Uint8List message) async {
    // Deterministic ECDSA (RFC 6979), so no random source is needed.
    final signer = ECDSASigner(SHA256Digest(), HMac(SHA256Digest(), 64))
      ..init(true, PrivateKeyParameter<ECPrivateKey>(_private));
    final signature = signer.generateSignature(message) as ECSignature;
    final r = _derInteger(signature.r);
    final s = _derInteger(signature.s);
    return Uint8List.fromList([0x30, r.length + s.length, ...r, ...s]);
  }

  static List<int> _derInteger(BigInt value) {
    var bytes = _toBytes(value);
    if (bytes.first & 0x80 != 0) bytes = [0, ...bytes];
    return [0x02, bytes.length, ...bytes];
  }

  static List<int> _toBytes(BigInt value) {
    final out = <int>[];
    for (var v = value; v > BigInt.zero; v >>= 8) {
      out.insert(0, (v & BigInt.from(0xff)).toInt());
    }
    return out.isEmpty ? [0] : out;
  }

  static BigInt _toBigInt(List<int> bytes) =>
      bytes.fold(BigInt.zero, (acc, b) => (acc << 8) | BigInt.from(b));
}
