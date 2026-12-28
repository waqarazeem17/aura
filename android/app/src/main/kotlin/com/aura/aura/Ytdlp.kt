package com.aura.aura

import android.content.Context
import com.yausername.ffmpeg.FFmpeg
import com.yausername.youtubedl_android.YoutubeDL
import com.yausername.youtubedl_android.YoutubeDLRequest
import java.io.File
import java.util.concurrent.Executors
import java.util.concurrent.TimeUnit

/**
 * Single owner of the yt-dlp engine. Both the activity (metadata) and the download
 * service (transfers) go through here so tool paths and init happen exactly one way.
 */
object Ytdlp {
    private const val PREFS = "aura_ytdlp"
    private const val KEY_LAST_UPDATE = "last_update_ms"

    /**
     * YouTube changes its player every few weeks. The copy unpacked from the AAR
     * ages out and starts returning empty formats or bot checks, so the extractor
     * is refreshed on a schedule instead of only once after install.
     */
    private const val UPDATE_INTERVAL_MS = 3L * 24 * 60 * 60 * 1000

    private var ready = false
    private var firstRunUpdateAttempted = false

    /** One background refresh at a time; never blocks metadata or downloads. */
    private val updater = Executors.newSingleThreadExecutor { r ->
        Thread(r, "aura-ytdlp-update").apply { isDaemon = true }
    }

    @Volatile
    private var refreshScheduled = false

    @Synchronized
    fun ensureInit(context: Context) {
        if (!ready) {
            // Unpacking python/ffmpeg is mandatory; if this throws there is nothing to run.
            YoutubeDL.getInstance().init(context)
            FFmpeg.getInstance().init(context)
            ready = true
        }
        // First run: the bundled extractor is old and often already rejected, so pay
        // the update cost up front (best effort). Attempted once per process: if the
        // update keeps failing, later calls must not each pay a network timeout.
        if (YoutubeDL.getInstance().version(context) == null) {
            if (!firstRunUpdateAttempted) {
                firstRunUpdateAttempted = true
                runCatching { performUpdate(context) }
            }
        } else {
            scheduleUpdateIfStale(context)
        }
    }

    private fun lastUpdateMs(context: Context): Long =
        context.applicationContext
            .getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            .getLong(KEY_LAST_UPDATE, 0L)

    private fun markUpdated(context: Context) {
        context.applicationContext
            .getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            .edit()
            .putLong(KEY_LAST_UPDATE, System.currentTimeMillis())
            .apply()
    }

    private fun performUpdate(context: Context) {
        YoutubeDL.getInstance().updateYoutubeDL(context, YoutubeDL.UpdateChannel.STABLE)
        markUpdated(context)
    }

    /**
     * Refreshes yt-dlp in the background when the last successful update is older
     * than [UPDATE_INTERVAL_MS] (or forced). Failures leave the old timestamp in
     * place so the next app launch tries again, without blocking this session.
     */
    @Synchronized
    fun scheduleUpdateIfStale(context: Context, force: Boolean = false) {
        val appContext = context.applicationContext
        if (!force && System.currentTimeMillis() - lastUpdateMs(appContext) < UPDATE_INTERVAL_MS) {
            return
        }
        if (refreshScheduled) return
        refreshScheduled = true
        updater.execute {
            try {
                performUpdate(appContext)
            } catch (_: Throwable) {
                // Best effort: the existing extractor keeps working for most requests.
            } finally {
                refreshScheduled = false
            }
        }
    }

    /** Explicit "Update download engine" action from Settings. Throws on failure. */
    fun updateNow(context: Context): String {
        ensureInit(context)
        performUpdate(context)
        return version(context)
    }

    fun version(context: Context): String =
        YoutubeDL.getInstance().version(context) ?: "unknown"

    private fun nativeLib(context: Context, name: String): String? =
        File(context.applicationInfo.nativeLibraryDir, name).takeIf { it.exists() }?.absolutePath

    /**
     * YouTube's player challenge needs a JS runtime or formats come back empty, and
     * without ffmpeg yt-dlp silently degrades to the best muxed stream (360p).
     * Both are passed explicitly rather than trusting undocumented library defaults.
     */
    private fun YoutubeDLRequest.withTools(context: Context) = apply {
        nativeLib(context, "libqjs.so")?.let { addOption("--js-runtimes", "quickjs:$it") }
        nativeLib(context, "libffmpeg.so")?.let { addOption("--ffmpeg-location", it) }
    }

    /** Errors that usually mean the extractor is too old for YouTube's current player. */
    private fun looksLikeStaleExtractor(message: String?): Boolean {
        val lower = message?.lowercase() ?: return false
        return lower.contains("403") ||
            lower.contains("forbidden") ||
            lower.contains("confirm you") ||
            lower.contains("bot") ||
            lower.contains("sign in") ||
            lower.contains("unable to extract") ||
            lower.contains("failed to extract") ||
            lower.contains("nsig") ||
            lower.contains("player response")
    }

    private fun maybeScheduleRefresh(context: Context, error: Throwable) {
        if (looksLikeStaleExtractor(error.message)) {
            // Force a refresh, but let the current attempt fail fast so the UI stays
            // responsive; retrying after the update picks up the fresh extractor.
            scheduleUpdateIfStale(context, force = true)
        }
    }

    /**
     * Metadata query. Returns yt-dlp's JSON stdout verbatim; Dart owns the schema.
     *
     * The speed-related flags matter more than they look. yt-dlp defaults to 10
     * retries with a long socket timeout, so a single flaky request could stall a
     * search for tens of seconds before it ever failed. Capping both means a bad
     * request gives up quickly instead of holding the spinner.
     */
    fun json(context: Context, target: String, vararg options: String): String {
        ensureInit(context)
        val request = YoutubeDLRequest(target).withTools(context)
        request.addOption("--dump-single-json")
        request.addOption("--socket-timeout", "10")
        request.addOption("--retries", "2")
        request.addOption("--no-warnings")
        // Nothing here needs subtitles, comments or the full thumbnail list.
        request.addOption("--no-write-subs")
        request.addOption("--no-write-comments")
        options.forEach { request.addOption(it) }
        try {
            return YoutubeDL.getInstance().execute(request).out
        } catch (e: Exception) {
            maybeScheduleRefresh(context, e)
            throw e
        }
    }

    /**
     * Downloads into [dir]. Blocks until finished; throws on failure.
     * Partial files are left in place so a re-run with the same [dir] resumes.
     */
    fun download(
        context: Context,
        url: String,
        dir: File,
        formatId: String?,
        audioFormat: String?,
        processId: String,
        onProgress: (Float, Long, String) -> Unit,
    ) {
        ensureInit(context)
        dir.mkdirs()
        val request = YoutubeDLRequest(url).withTools(context)
        request.addOption("-o", "${dir.absolutePath}/%(title)s.%(ext)s")
        request.addOption("--no-playlist")
        request.addOption("--newline") // one progress line per update, not \r overwrites
        request.addOption("--continue") // resume a paused download's .part file
        if (audioFormat != null) {
            request.addOption("-x")
            // "best" keeps the source codec instead of re-encoding; "mp3" transcodes.
            request.addOption("--audio-format", audioFormat)
            if (formatId != null) request.addOption("-f", formatId)
            request.addOption("--audio-quality", "0")
            // Deliberately no --embed-thumbnail: it fetches and converts a separate
            // image after the audio is already done, and any failure there fails the
            // whole download. Title/artist tags are local and cannot fail that way.
            request.addOption("--add-metadata")
        } else {
            // Pair the chosen video stream with the best audio, then mux to mp4.
            request.addOption("-f", if (formatId != null) "$formatId+ba/$formatId/b" else "bv+ba/b")
            request.addOption("--merge-output-format", "mp4")
        }
        try {
            YoutubeDL.getInstance().execute(request, processId, onProgress)
        } catch (e: Exception) {
            maybeScheduleRefresh(context, e)
            throw e
        }
    }

    fun cancel(processId: String): Boolean =
        runCatching { YoutubeDL.getInstance().destroyProcessById(processId) }.getOrDefault(false)

    /** Releases the updater thread when the process is going away (tests / teardown). */
    fun shutdown() {
        updater.shutdownNow()
        runCatching { updater.awaitTermination(100, TimeUnit.MILLISECONDS) }
    }
}
