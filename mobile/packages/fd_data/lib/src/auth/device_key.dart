import 'dart:typed_data';

// The device's enrolment key (decision P1a-2). On Android it lives in the Keystore and
// never leaves it; farmer_app provides that adapter in Phase 1b.
abstract interface class DeviceKey {
  // SubjectPublicKeyInfo, DER.
  Future<Uint8List> publicKeyDer();

  // SHA256withECDSA over message, DER-encoded.
  Future<Uint8List> sign(Uint8List message);
}
