package com.naman9245.aurafit

import android.content.Context
import android.content.Intent
import android.net.Uri
import androidx.core.content.FileProvider
import androidx.work.OneTimeWorkRequestBuilder
import androidx.work.WorkManager
import androidx.work.Worker
import androidx.work.WorkerParameters
import java.io.File
import java.util.UUID
import java.util.concurrent.TimeUnit

/**
 * The files made for sharing, in [folder]. They hold someone's whole diary,
 * so they stay only as long as the app they were shared to may need to read
 * them. Each share gets a folder of its own.
 */
class ExportFolder(
    private val folder: File,
    private val now: () -> Long = System::currentTimeMillis,
) {
    /** Makes a file for each name, with what its writer puts in it. */
    fun add(files: List<Pair<String, (File) -> Unit>>): List<File> {
        val share = File(folder, UUID.randomUUID().toString())
        if (!share.mkdirs()) throw java.io.IOException("no folder for the export")
        return files.map { (name, write) ->
            // A bare name: it can't point out of the folder.
            File(share, File(name).name.ifEmpty { "export.txt" }).also(write)
        }
    }

    /**
     * Deletes the files older than [age], telling [before] of each one, and
     * the folders that leaves empty. One from the future counts as old: the
     * phone's clock was moved.
     */
    fun clear(age: Long = 0, before: (File) -> Unit = {}) {
        val time = now()
        val old = folder.walkBottomUp().filter { it != folder }.toList()
        for (file in old) {
            if (file.isFile) {
                if (age > 0 && time - file.lastModified() in 0 until age) continue
                before(file)
            }
            // A folder goes only once it's empty.
            file.delete()
        }
    }
}

/** The app's own [ExportFolder], and the links other apps read it by. */
object Exports {
    /** Long enough to send a mail with them from a slow phone. */
    private const val KEEP_MS = 60L * 60 * 1000

    @Synchronized
    fun add(context: Context, files: List<Pair<String, (File) -> Unit>>): List<Uri> {
        clearOld(context)
        val uris = folder(context).add(files).map { link(context, it) }
        // An hour later they go, also with the app closed by then.
        WorkManager.getInstance(context).enqueue(
            OneTimeWorkRequestBuilder<ExportsWorker>()
                .setInitialDelay(KEEP_MS, TimeUnit.MILLISECONDS)
                .build(),
        )
        return uris
    }

    /** What's had its hour. */
    fun clearOld(context: Context) = clear(context, KEEP_MS)

    /** All of them: the plan they're of is coming off the phone. */
    fun clearAll(context: Context) = clear(context, 0)

    @Synchronized
    private fun clear(context: Context, age: Long) = folder(context).clear(age) {
        context.revokeUriPermission(link(context, it), Intent.FLAG_GRANT_READ_URI_PERMISSION)
    }

    private fun folder(context: Context) = ExportFolder(File(context.cacheDir, "exports"))

    private fun link(context: Context, file: File): Uri =
        FileProvider.getUriForFile(context, "${context.packageName}.fileprovider", file)
}

/** Clears exports that have had their hour. */
class ExportsWorker(context: Context, params: WorkerParameters) : Worker(context, params) {
    override fun doWork(): Result {
        Exports.clearOld(applicationContext)
        return Result.success()
    }
}
