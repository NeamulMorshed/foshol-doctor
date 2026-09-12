package dev.fasoldoctor.fd_platform

import android.content.Context
import android.security.keystore.KeyGenParameterSpec
import android.security.keystore.KeyProperties
import java.io.File
import java.security.KeyStore
import javax.crypto.Cipher
import javax.crypto.KeyGenerator
import javax.crypto.SecretKey
import javax.crypto.spec.GCMParameterSpec

// A sealed secret whose key can't be found, and no marker says this install ever made
// one: the file genuinely can't be opened. FdPlatformPlugin reports it as
// "secret_unreadable", so the sealed file is deleted and re-enrolment writes a fresh one.
internal class SealingKeyMissingException :
    Exception("the key for this sealed secret is missing, and none was recorded as made")

// Small secrets (the device's token pair) in the files dir, sealed with AES-GCM under a
// Keystore key that never leaves the Keystore. File layout: 12-byte IV, then ciphertext.
internal object Secrets {
    private const val ALIAS = "fasol_secrets_key"
    private const val IV_BYTES = 12

    // Only the write path makes the key (final review C1). On keystore1 (API 24-30)
    // getKey returns null on a transient daemon error, so a read that made a key there
    // would replace the one that sealed the file. So a read that can't see the key
    // throws: a transient error when the marker says the key was made, and
    // SealingKeyMissingException when it never was. A write may make it when it's missing
    // (so re-enrolment can recover a key that is really gone), and seals with it at once.
    @Synchronized
    private fun key(context: Context, create: Boolean): SecretKey {
        val store = KeyStore.getInstance("AndroidKeyStore").apply { load(null) }
        val marker = KeyMarker.file(context, "secrets_key")
        (store.getKey(ALIAS, null) as SecretKey?)?.let {
            KeyMarker.backFill(marker)
            return it
        }
        if (!create) {
            check(!marker.exists()) { "the secrets key is made, but the Keystore can't see it now" }
            throw SealingKeyMissingException()
        }
        val key = KeyGenerator.getInstance(KeyProperties.KEY_ALGORITHM_AES, "AndroidKeyStore").run {
            init(
                KeyGenParameterSpec.Builder(
                    ALIAS,
                    KeyProperties.PURPOSE_ENCRYPT or KeyProperties.PURPOSE_DECRYPT,
                )
                    .setBlockModes(KeyProperties.BLOCK_MODE_GCM)
                    .setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE)
                    .setKeySize(256)
                    .build(),
            )
            generateKey()
        }
        // Durable (final re-review N3). If it throws, the key stays; it is never deleted
        // here, and the next call that finds the alias back-fills the marker.
        KeyMarker.write(marker)
        return key
    }

    private fun file(context: Context, name: String): File =
        File(File(context.filesDir, "secrets").apply { mkdirs() }, "$name.bin")

    fun read(context: Context, name: String): ByteArray? {
        val file = file(context, name)
        if (!file.exists()) return null
        val sealed = file.readBytes()
        val cipher = Cipher.getInstance("AES/GCM/NoPadding")
        cipher.init(
            Cipher.DECRYPT_MODE,
            key(context, create = false),
            GCMParameterSpec(128, sealed, 0, IV_BYTES),
        )
        return cipher.doFinal(sealed, IV_BYTES, sealed.size - IV_BYTES)
    }

    // Written to a temp file and renamed over the old one, so a crash never leaves half a
    // token pair.
    // Making the AES key here is safe only while device_tokens is the one sealed secret (N4).
    fun write(context: Context, name: String, plain: ByteArray) {
        val cipher = Cipher.getInstance("AES/GCM/NoPadding")
        cipher.init(Cipher.ENCRYPT_MODE, key(context, create = true))
        val sealed = cipher.iv + cipher.doFinal(plain)
        val target = file(context, name)
        val temp = File(target.path + ".tmp")
        temp.writeBytes(sealed)
        check(temp.renameTo(target)) { "could not replace $name" }
    }

    fun delete(context: Context, name: String) {
        file(context, name).delete()
    }
}
