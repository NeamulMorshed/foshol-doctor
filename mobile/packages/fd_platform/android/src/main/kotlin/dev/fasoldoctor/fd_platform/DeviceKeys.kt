package dev.fasoldoctor.fd_platform

import android.content.Context
import android.security.keystore.KeyGenParameterSpec
import android.security.keystore.KeyProperties
import java.security.KeyPairGenerator
import java.security.KeyStore
import java.security.PrivateKey
import java.security.Signature
import java.security.spec.ECGenParameterSpec

// The device's enrolment key: ECDSA P-256 in the Android Keystore, never exported
// (decision P1a-2). Made once, on this install's first use, and never replaced: the
// backend holds its public key, and refuses a known device id with any other key
// ("device_taken") for good (final review C1).
internal object DeviceKeys {
    private const val ALIAS = "fasol_device_key"

    // On keystore1 (API 24-30) containsAlias reports false on a transient daemon error,
    // and keystore2 may too, so "alias absent" can't tell "never made" from "can't see it
    // right now". The marker file can: it is written once the pair exists, and is wiped
    // with the key itself (app data cleared, uninstall; backup is off, so it is never
    // restored alone).
    //
    // strictMarker: publicKeyDer is the only way the server ever learns the key, so there
    // the marker must be durably on disk before the key is handed out (final re-review N3).
    // A signature tells the server nothing new, so sign only back-fills, and a full disk
    // never blocks a refresh.
    @Synchronized
    private fun ensure(context: Context, strictMarker: Boolean): KeyStore {
        val store = KeyStore.getInstance("AndroidKeyStore").apply { load(null) }
        val marker = KeyMarker.file(context, "device_key")
        if (store.containsAlias(ALIAS)) {
            // A key that predates the marker, or whose marker write failed.
            if (!strictMarker) {
                KeyMarker.backFill(marker)
            } else if (!marker.exists()) {
                KeyMarker.write(marker)
            }
            return store
        }
        check(!marker.exists()) { "the device key is made, but the Keystore can't see it now" }
        // First run: no key has ever been made on this install.
        KeyPairGenerator.getInstance(KeyProperties.KEY_ALGORITHM_EC, "AndroidKeyStore").apply {
            initialize(
                KeyGenParameterSpec.Builder(ALIAS, KeyProperties.PURPOSE_SIGN)
                    .setAlgorithmParameterSpec(ECGenParameterSpec("secp256r1"))
                    .setDigests(KeyProperties.DIGEST_SHA256)
                    .build(),
            )
            generateKeyPair()
        }
        // If this throws, the key stays; it is never deleted here. The error reaches Dart
        // as fd_platform, and the next publicKeyDer writes the marker before handing the key
        // out.
        KeyMarker.write(marker)
        return store
    }

    // SubjectPublicKeyInfo, DER.
    fun publicKeyDer(context: Context): ByteArray =
        ensure(context, strictMarker = true).getCertificate(ALIAS).publicKey.encoded

    // SHA256withECDSA, DER.
    fun sign(context: Context, message: ByteArray): ByteArray {
        val key = ensure(context, strictMarker = false).getKey(ALIAS, null) as PrivateKey
        return Signature.getInstance("SHA256withECDSA").run {
            initSign(key)
            update(message)
            sign()
        }
    }
}
