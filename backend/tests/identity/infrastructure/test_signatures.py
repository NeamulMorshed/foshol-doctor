from cryptography.hazmat.primitives import hashes, serialization
from cryptography.hazmat.primitives.asymmetric import ec

from fasol_api.identity.infrastructure.signatures import EcdsaP256Signatures


def _key(curve=None):
    private = ec.generate_private_key(curve or ec.SECP256R1())
    der = private.public_key().public_bytes(
        serialization.Encoding.DER, serialization.PublicFormat.SubjectPublicKeyInfo
    )
    return private, der


def test_a_p256_signature_over_the_message_verifies():
    private, der = _key()
    signature = private.sign(b"refresh-token", ec.ECDSA(hashes.SHA256()))

    assert EcdsaP256Signatures().verify(der, b"refresh-token", signature)


def test_a_tampered_message_or_garbage_signature_fails():
    private, der = _key()
    signature = private.sign(b"refresh-token", ec.ECDSA(hashes.SHA256()))

    assert not EcdsaP256Signatures().verify(der, b"other-token", signature)
    assert not EcdsaP256Signatures().verify(der, b"refresh-token", b"\x30\x00")


def test_only_p256_public_keys_are_accepted():
    _, p256 = _key()
    _, p384 = _key(ec.SECP384R1())

    assert EcdsaP256Signatures().is_p256_public_key(p256)
    assert not EcdsaP256Signatures().is_p256_public_key(p384)
    assert not EcdsaP256Signatures().is_p256_public_key(b"junk")
