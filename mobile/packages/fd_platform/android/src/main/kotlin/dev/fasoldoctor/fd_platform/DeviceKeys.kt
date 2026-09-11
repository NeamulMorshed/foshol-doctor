package dev.fasoldoctor.fd_platform

import android.security.keystore.KeyGenParameterSpec
import android.security.keystore.KeyProperties
import java.security.KeyPairGenerator
import java.security.KeyStore
import java.security.PrivateKey
import java.security.Signature
import java.security.spec.ECGenParameterSpec

// The device's enrolment key: ECDSA P-256 in the Android Keystore, never exported
// (decision P1a-2). Made on first use.
internal object DeviceKeys {
    private const val ALIAS = "fasol_device_key"

    @Synchronized
    private fun ensure(): KeyStore {
        val store = KeyStore.getInstance("AndroidKeyStore").apply { load(null) }
        if (!store.containsAlias(ALIAS)) {
            KeyPairGenerator.getInstance(KeyProperties.KEY_ALGORITHM_EC, "AndroidKeyStore").apply {
                initialize(
                    KeyGenParameterSpec.Builder(ALIAS, KeyProperties.PURPOSE_SIGN)
                        .setAlgorithmParameterSpec(ECGenParameterSpec("secp256r1"))
                        .setDigests(KeyProperties.DIGEST_SHA256)
                        .build(),
                )
                generateKeyPair()
            }
        }
        return store
    }

    // SubjectPublicKeyInfo, DER.
    fun publicKeyDer(): ByteArray = ensure().getCertificate(ALIAS).publicKey.encoded

    // SHA256withECDSA, DER.
    fun sign(message: ByteArray): ByteArray {
        val key = ensure().getKey(ALIAS, null) as PrivateKey
        return Signature.getInstance("SHA256withECDSA").run {
            initSign(key)
            update(message)
            sign()
        }
    }
}
