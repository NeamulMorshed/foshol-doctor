package dev.fasoldoctor.fd_platform

import android.content.Context
import android.system.ErrnoException
import android.system.Os
import android.system.OsConstants
import java.io.File
import java.io.FileOutputStream
import java.io.IOException

// "This install has made Keystore key <name>": a one-byte file under filesDir/keys (final
// review C1). Only a key's creating path writes its marker. A read or sign path that
// can't see a key's alias while its marker exists throws an ordinary, transient error
// instead of making a new key over the one the Keystore may only be hiding for now.
internal object KeyMarker {
    fun file(context: Context, name: String): File =
        File(File(context.filesDir, "keys"), "$name.created")

    // Durable before it returns (final re-review N3): the file is synced, and so are the
    // directories holding its name, so a power cut can't keep the key but lose its marker.
    // An IOException propagates; callers never delete the key over it.
    fun write(marker: File) {
        val dir = marker.parentFile!!
        dir.mkdirs()
        FileOutputStream(marker).use {
            it.write(1)
            it.fd.sync()
        }
        syncDirectory(dir)
        syncDirectory(dir.parentFile) // filesDir, for a keys/ directory made just now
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

    // Best effort: a filesystem that can't sync a directory must not block enrolment for
    // good. The file's own sync above is not optional.
    private fun syncDirectory(dir: File?) {
        if (dir == null) return
        try {
            val fd = Os.open(dir.path, OsConstants.O_RDONLY, 0)
            try {
                Os.fsync(fd)
            } finally {
                Os.close(fd)
            }
        } catch (ignored: ErrnoException) {
            // The file itself is synced; only its directory entry's timing is left to the FS.
        }
    }
}
