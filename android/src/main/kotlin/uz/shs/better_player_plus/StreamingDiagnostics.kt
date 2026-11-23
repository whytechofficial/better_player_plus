package uz.shs.better_player_plus

import android.net.Uri
import android.os.SystemClock
import android.util.Log
import androidx.media3.common.C
import androidx.media3.common.PlaybackException
import androidx.media3.common.Player
import androidx.media3.common.util.UnstableApi
import androidx.media3.datasource.HttpDataSource
import androidx.media3.exoplayer.ExoPlayer
import androidx.media3.exoplayer.analytics.AnalyticsListener
import androidx.media3.exoplayer.source.LoadEventInfo
import androidx.media3.exoplayer.source.MediaLoadData
import androidx.media3.exoplayer.upstream.BandwidthMeter
import java.io.IOException

/** Opt-in local diagnostics. Never log source URLs, request headers or credentials. */
@UnstableApi
internal class StreamingDiagnostics(
    private val player: ExoPlayer,
    private val bandwidthMeter: BandwidthMeter
) : AnalyticsListener {
    private var startedAtMs = SystemClock.elapsedRealtime()
    private var firstFrameReported = false
    private var lastSampleMs = 0L
    private var loadErrors = 0

    fun reset() {
        startedAtMs = SystemClock.elapsedRealtime()
        firstFrameReported = false
        lastSampleMs = 0L
        loadErrors = 0
    }

    override fun onRenderedFirstFrame(eventTime: AnalyticsListener.EventTime, output: Any, renderTimeMs: Long) {
        if (firstFrameReported) return
        firstFrameReported = true
        log("firstFrameMs=${SystemClock.elapsedRealtime() - startedAtMs}")
    }

    override fun onPlaybackStateChanged(eventTime: AnalyticsListener.EventTime, state: Int) {
        if (state == Player.STATE_BUFFERING || state == Player.STATE_READY) {
            // State transitions intentionally include startup and seeks. Do not
            // mistake their count for rebuffer count when comparing captures.
            log("state=$state bufferMs=${player.totalBufferedDuration}")
        }
    }

    override fun onLoadStarted(
        eventTime: AnalyticsListener.EventTime, loadEventInfo: LoadEventInfo, mediaLoadData: MediaLoadData
    ) {
        if (!isPlaylistLoad(loadEventInfo, mediaLoadData)) return
        logPlaylist("start uri=${hostAndPath(loadEventInfo.uri)}")
    }

    override fun onLoadCompleted(
        eventTime: AnalyticsListener.EventTime, loadEventInfo: LoadEventInfo, mediaLoadData: MediaLoadData
    ) {
        if (isPlaylistLoad(loadEventInfo, mediaLoadData)) {
            logPlaylist(
                "loaded uri=${hostAndPath(loadEventInfo.uri)} " +
                    "bytes=${loadEventInfo.bytesLoaded} " +
                    "loadMs=${loadEventInfo.loadDurationMs}"
            )
        }
        val now = SystemClock.elapsedRealtime()
        if (mediaLoadData.dataType != C.DATA_TYPE_MEDIA || now - lastSampleMs < 5000 ||
            !Log.isLoggable(TAG, Log.DEBUG)) return
        lastSampleMs = now
        val mediaDurationMs = if (mediaLoadData.mediaStartTimeMs != C.TIME_UNSET &&
            mediaLoadData.mediaEndTimeMs != C.TIME_UNSET) {
            mediaLoadData.mediaEndTimeMs - mediaLoadData.mediaStartTimeMs
        } else C.TIME_UNSET
        log("bufferMs=${player.totalBufferedDuration} bandwidthBps=${bandwidthMeter.bitrateEstimate} " +
            "trackType=${mediaLoadData.trackType} selectedBps=${mediaLoadData.trackFormat?.bitrate} " +
            "loadMs=${loadEventInfo.loadDurationMs} mediaMs=$mediaDurationMs " +
            "loadedBytes=${loadEventInfo.bytesLoaded} loadErrors=$loadErrors")
    }

    override fun onLoadError(
        eventTime: AnalyticsListener.EventTime, loadEventInfo: LoadEventInfo,
        mediaLoadData: MediaLoadData, error: IOException, wasCanceled: Boolean
    ) {
        if (!wasCanceled) loadErrors++
        if (wasCanceled) return
        if (isPlaylistLoad(loadEventInfo, mediaLoadData)) {
            logPlaylist(
                "error uri=${hostAndPath(loadEventInfo.uri)} " +
                    "status=${httpStatus(error, loadEventInfo) ?: "unknown"} " +
                    "error=${error.javaClass.simpleName}"
            )
        } else if (mediaLoadData.dataType == C.DATA_TYPE_MEDIA) {
            Log.i(
                FLIXTENDED_TAG,
                "FliXtended segment load error: uri=${hostAndPath(loadEventInfo.uri)} " +
                    "status=${httpStatus(error, loadEventInfo) ?: "unknown"} " +
                    "error=${error.javaClass.simpleName}"
            )
        }
    }

    /** A manifest/playlist load: any manifest data type, or a URI ending
     * in .m3u8. The beta85 log was blind here — the panel channels sat
     * silent for 10-18 s with zero log output when a playlist hung. These
     * lines are Log.i on purpose: the diagnostics' own log() is
     * DEBUG-gated and would not appear in a normal logcat capture. */
    private fun isPlaylistLoad(loadEventInfo: LoadEventInfo, mediaLoadData: MediaLoadData): Boolean {
        if (mediaLoadData.dataType == C.DATA_TYPE_MANIFEST) return true
        val path = loadEventInfo.uri.path ?: return false
        return path.endsWith(".m3u8", ignoreCase = true)
    }

    /** Host + path only, never the query: playlist/segment URLs carry
     * provider tokens there. */
    private fun hostAndPath(uri: Uri): String {
        return (uri.host ?: "?") + (uri.path ?: "")
    }

    /** HTTP status when the failure (or the response headers) carries one
     * — e.g. 404/403 from the panel — or null when the transfer failed
     * before any response (host down, timeout). */
    private fun httpStatus(error: IOException, loadEventInfo: LoadEventInfo): Int? {
        val invalidCode = error as? HttpDataSource.InvalidResponseCodeException
        if (invalidCode != null) return invalidCode.responseCode
        // DefaultHttpDataSource reports the status line under a null header
        // name ("HTTP/1.1 200 OK"); Cronet reports ":status". A null key
        // cannot index a Map<String, ...> in Kotlin, so read it via entries.
        val headers = loadEventInfo.responseHeaders
        val candidates = listOfNotNull(
            headers.entries.firstOrNull { it.key == null }?.value?.firstOrNull(),
            headers[":status"]?.firstOrNull(),
        )
        for (candidate in candidates) {
            val code = candidate.trim().split(' ', '/')
                .firstOrNull { it.length == 3 && it.all { c -> c.isDigit() } }
                ?.toIntOrNull()
            if (code != null) return code
        }
        return null
    }

    private fun logPlaylist(message: String) {
        Log.i(FLIXTENDED_TAG, "FliXtended playlist load: $message")
    }

    override fun onPlayerError(eventTime: AnalyticsListener.EventTime, error: PlaybackException) {
        log("errorCode=${error.errorCode} recoverable=${StreamingLoadErrorPolicy.canRecover(error)}")
    }

    private fun log(message: String) {
        if (Log.isLoggable(TAG, Log.DEBUG)) Log.d(TAG, message)
    }

    companion object {
        private const val TAG = "BetterPlayerStreaming"
        // The FliXtended playlist/segment lines share the BetterPlayer tag
        // with the other FliXtended logs, so one logcat grep finds them.
        private const val FLIXTENDED_TAG = "BetterPlayer"
    }
}
