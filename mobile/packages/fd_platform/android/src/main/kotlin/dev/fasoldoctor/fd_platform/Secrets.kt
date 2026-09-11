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

// Small secrets (the device's token pair) in the files dir, sealed with AES-GCM under a
// Keystore key that never leaves the Keystore. File layout: 12-byte IV, then ciphertext.
internal object Secrets {
    private const val ALIAS = "fasol_secrets_key"
    private const val IV_BYTES = 12

    @Synchronized
    private fun key(): SecretKey {
        val store = KeyStore.getInstance("AndroidKeyStore").apply { load(null) }
        (store.getKey(ALIAS, null) as SecretKey?)?.let { return it }
        return KeyGenerator.getInstance(KeyProperties.KEY_ALGORITHM_AES, "AndroidKeyStore").run {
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
    }

    private fun file(context: Context, name: String): File =
        File(File(context.filesDir, "secrets").apply { mkdirs() }, "$name.bin")

    fun read(context: Context, name: String): ByteArray? {
        val file = file(context, name)
        if (!file.exists()) return null
        val sealed = file.readBytes()
        val cipher = Cipher.getInstance("AES/GCM/NoPadding")
        cipher.init(Cipher.DECRYPT_MODE, key(), GCMParameterSpec(128, sealed, 0, IV_BYTES))
        return cipher.doFinal(sealed, IV_BYTES, sealed.size - IV_BYTES)
    }

    // Written to a temp file and renamed over the old one, so a crash never leaves half a
    // token pair.
    fun write(context: Context, name: String, plain: ByteArray) {
        val cipher = Cipher.getInstance("AES/GCM/NoPadding")
        cipher.init(Cipher.ENCRYPT_MODE, key())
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
