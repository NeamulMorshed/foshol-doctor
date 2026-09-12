package dev.fasoldoctor.fd_platform

import android.content.Context
import java.io.File
import java.io.IOException

// "This install has made Keystore key <name>": an empty file under filesDir/keys (final
// review C1). Only a key's creating path writes its marker. A read or sign path that
// can't see a key's alias while its marker exists throws an ordinary, transient error
// instead of making a new key over the one the Keystore may only be hiding for now.
internal object KeyMarker {
    fun file(context: Context, name: String): File =
        File(File(context.filesDir, "keys"), "$name.created")

    // Right after the key is made. A failure reaches Dart as the plugin's transient
    // "fd_platform" error; the key already exists, so the next call finds its alias and
    // back-fills the marker.
    fun write(marker: File) {
        marker.parentFile?.mkdirs()
        marker.createNewFile() // false only if it already exists; IOException on failure
    }

    // When the alias is present but its marker isn't: a key made before markers existed,
    // or one whose marker write failed. Best effort, so a key that works is never refused
    // over its marker (a full disk, say); the next call tries again.
    fun backFill(marker: File) {
        if (marker.exists()) return
        try {
            write(marker)
        } catch (ignored: IOException) {
            // Tried again on the next call that finds the alias.
        }
    }
}
