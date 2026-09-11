from cryptography.exceptions import InvalidSignature, UnsupportedAlgorithm
from cryptography.hazmat.primitives import hashes, serialization
from cryptography.hazmat.primitives.asymmetric import ec


class EcdsaP256Signatures:
    """SHA256withECDSA over P-256, DER-encoded, as Android Keystore signs (decision P1a-2)."""

    def is_p256_public_key(self, der: bytes) -> bool:
        return self._load(der) is not None

    def verify(self, public_key_der: bytes, message: bytes, signature_der: bytes) -> bool:
        key = self._load(public_key_der)
        if key is None:
            return False
        try:
            key.verify(signature_der, message, ec.ECDSA(hashes.SHA256()))
        except (InvalidSignature, ValueError):
            return False
        return True

    @staticmethod
    def _load(der: bytes) -> ec.EllipticCurvePublicKey | None:
        try:
            key = serialization.load_der_public_key(der)
        except (ValueError, UnsupportedAlgorithm):
            return None
        if isinstance(key, ec.EllipticCurvePublicKey) and isinstance(key.curve, ec.SECP256R1):
            return key
        return None
