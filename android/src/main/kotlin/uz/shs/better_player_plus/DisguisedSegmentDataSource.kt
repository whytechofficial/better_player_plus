package uz.shs.better_player_plus

import android.net.Uri
import android.util.Log
import androidx.media3.common.C
import androidx.media3.common.util.UnstableApi
import androidx.media3.datasource.DataSource
import androidx.media3.datasource.DataSpec
import androidx.media3.datasource.HttpDataSource
import androidx.media3.datasource.TransferListener
import androidx.media3.datasource.cronet.CronetDataSource
import java.io.ByteArrayOutputStream
import java.io.IOException

/**
 * HLS data source that serves the MPEG-TS hidden in image-disguised segments
 * (see [DisguisedSegmentUnwrapper]).
 *
 * Every other response passes through byte for byte: only a full-resource
 * request whose first bytes look like an image or the provider's marker is
 * buffered. When nothing can be recovered the original bytes are served, so
 * the failure is identical to reading [upstream] directly.
 */
// Local FliXtended patch: was `internal`, which the app module cannot
// reference. Upstream flixquest v4.3.0's download store imports this
// factory, so it must be public; behavior is unchanged.
@UnstableApi
class DisguisedSegmentDataSource(
    private var upstream: DataSource,
    private val upstreamFactory: DataSource.Factory? = null
) : DataSource {

    class Factory(private val upstream: DataSource.Factory) : DataSource.Factory {
        override fun createDataSource(): DataSource =
            DisguisedSegmentDataSource(upstream.createDataSource(), upstream)
    }

    /** Bytes already read from [upstream], served before any further reads. */
    private var buffered: ByteArray? = null
    private var bufferedPosition = 0
    private var bufferedLimit = 0
    private var continueUpstream = true
    private var unwrapped = false

    /** Transfer listeners attached to this wrapper, re-attached to a
     * fresh upstream if [open] retries (see below). */
    private val transferListeners = LinkedHashSet<TransferListener>()

    override fun addTransferListener(transferListener: TransferListener) {
        transferListeners.add(transferListener)
        upstream.addTransferListener(transferListener)
    }

    override fun open(dataSpec: DataSpec): Long {
        resetState()
        val length = try {
            upstream.open(dataSpec)
        } catch (openError: IOException) {
            // Beta86: HBO Family's segment opens fail in Cronet's skipFully
            // — a resume request the server answered with 200 instead of
            // 206, then the body died mid-skip. Retry once on a fresh
            // upstream. Beta87: a same-spec retry cannot fix this when the
            // server deterministically answers 200 to the Range resume —
            // the fresh upstream fails the same skip again, and the
            // segment (then the player) stalls for good. So for a resume
            // (position != 0) re-request from position 0 instead and
            // discard the already-consumed prefix with plain sequential
            // reads: no skipFully is involved, so the 200 response is
            // consumed normally, and the bytes served afterwards are
            // exactly the ones requested. A full request (position 0)
            // keeps the plain same-spec retry. Only before any byte was
            // read: the sniffing below has not run yet, so the retry
            // cannot disturb it. Without a factory (unit tests, direct
            // construction) there is nothing to retry with. If the retry
            // also fails, its error propagates, exactly as today's
            // failure does.
            val factory = upstreamFactory ?: throw openError
            // Beta87: the position=0 open failure (HBO Family session 1
            // and the session-2 re-prepare) is a separate failure mode
            // from the resume-range skipFully failure — the server dies
            // on open, not on resume — so log what the server actually
            // did: the wrapped cause, the HTTP status when the failure
            // carries one, Cronet's connection status, and the URI, so
            // the next log proves whether the host answered at all.
            val openDetail = buildString {
                append("(${openError.javaClass.simpleName}) at ")
                append("position=${dataSpec.position} uri=${dataSpec.uri}")
                val cause = openError.cause
                if (cause != null) {
                    append(", cause=${cause.javaClass.simpleName}: ${cause.message}")
                }
                if (openError is HttpDataSource.InvalidResponseCodeException) {
                    append(", http=${openError.responseCode}")
                }
                if (openError is CronetDataSource.OpenException) {
                    append(", cronetStatus=${openError.cronetConnectionStatus}")
                }
            }
            Log.i(
                TAG,
                "FliXtended disguised segment open failed " +
                    "$openDetail, retrying once with a fresh upstream"
            )
            try {
                upstream.close()
            } catch (_: IOException) {
                // The failed source is being discarded; ignore close errors.
            }
            val fresh = factory.createDataSource()
            upstream = fresh
            for (listener in transferListeners) {
                fresh.addTransferListener(listener)
            }
            if (dataSpec.position == 0L) {
                fresh.open(dataSpec)
            } else {
                val fullLength = fresh.open(
                    dataSpec.buildUpon().setPosition(0)
                        .setLength(C.LENGTH_UNSET.toLong()).build()
                )
                var toSkip = dataSpec.position
                val scratch = ByteArray(READ_CHUNK_BYTES)
                while (toSkip > 0) {
                    val want = minOf(scratch.size.toLong(), toSkip).toInt()
                    val read = fresh.read(scratch, 0, want)
                    if (read == C.RESULT_END_OF_INPUT) throw openError
                    toSkip -= read
                }
                val available = if (fullLength == C.LENGTH_UNSET.toLong()) {
                    C.LENGTH_UNSET.toLong()
                } else {
                    maxOf(0L, fullLength - dataSpec.position)
                }
                if (dataSpec.length != C.LENGTH_UNSET.toLong() &&
                    available != C.LENGTH_UNSET.toLong()
                ) {
                    minOf(available, dataSpec.length)
                } else {
                    available
                }
            }
        }
        // A byte range of a disguised segment cannot be mapped onto its payload.
        if (dataSpec.position != 0L || dataSpec.length != C.LENGTH_UNSET.toLong()) {
            return length
        }

        val head = ByteArray(DisguisedSegmentUnwrapper.SNIFF_LENGTH)
        val headLength = readUpstreamFully(head)
        if (!DisguisedSegmentUnwrapper.isCandidate(head, headLength)) {
            serve(head, headLength, thenUpstream = true)
            return length
        }

        val initialCapacity =
            if (length in 1..MAX_SEGMENT_BYTES) length.toInt() else DEFAULT_CAPACITY
        val body = ByteArrayOutputStream(initialCapacity)
        body.write(head, 0, headLength)
        val chunk = ByteArray(READ_CHUNK_BYTES)
        while (true) {
            if (body.size() > MAX_SEGMENT_BYTES) {
                // Far larger than any live segment: stream it untouched.
                serve(body.toByteArray(), body.size(), thenUpstream = true)
                return length
            }
            val read = upstream.read(chunk, 0, chunk.size)
            if (read == C.RESULT_END_OF_INPUT) break
            body.write(chunk, 0, read)
        }

        val original = body.toByteArray()
        val ts = DisguisedSegmentUnwrapper.unwrap(original)
        if (ts == null) {
            Log.w(TAG, "Image-like HLS response hides no MPEG-TS; serving it unchanged")
            serve(original, original.size, thenUpstream = false)
            return original.size.toLong()
        }
        unwrapped = true
        serve(ts, ts.size, thenUpstream = false)
        return ts.size.toLong()
    }

    override fun read(buffer: ByteArray, offset: Int, length: Int): Int {
        if (length == 0) return 0
        val pending = buffered
        if (pending != null && bufferedPosition < bufferedLimit) {
            val count = minOf(length, bufferedLimit - bufferedPosition)
            System.arraycopy(pending, bufferedPosition, buffer, offset, count)
            bufferedPosition += count
            return count
        }
        return if (continueUpstream) {
            upstream.read(buffer, offset, length)
        } else {
            C.RESULT_END_OF_INPUT
        }
    }

    override fun getUri(): Uri? = upstream.uri

    override fun getResponseHeaders(): Map<String, List<String>> {
        val headers = upstream.responseHeaders
        if (!unwrapped) return headers
        // The upstream Content-Type (image/png, ...) and Content-Length describe
        // the disguise, not the payload now being served.
        val result = LinkedHashMap<String, List<String>>()
        for ((name, values) in headers) {
            // HttpURLConnection reports its status line under a null name;
            // String?.equals tolerates it and the entry is kept as-is.
            if (name.equals(CONTENT_TYPE, ignoreCase = true) ||
                name.equals(CONTENT_LENGTH, ignoreCase = true)
            ) {
                continue
            }
            result[name] = values
        }
        result[CONTENT_TYPE] = listOf(MPEG_TS_MIME_TYPE)
        return result
    }

    override fun close() {
        resetState()
        upstream.close()
    }

    private fun serve(bytes: ByteArray, limit: Int, thenUpstream: Boolean) {
        buffered = bytes
        bufferedPosition = 0
        bufferedLimit = limit
        continueUpstream = thenUpstream
    }

    private fun resetState() {
        buffered = null
        bufferedPosition = 0
        bufferedLimit = 0
        continueUpstream = true
        unwrapped = false
    }

    private fun readUpstreamFully(target: ByteArray): Int {
        var count = 0
        while (count < target.size) {
            val read = upstream.read(target, count, target.size - count)
            if (read == C.RESULT_END_OF_INPUT) break
            count += read
        }
        return count
    }

    private companion object {
        const val TAG = "BetterPlayer"
        const val CONTENT_TYPE = "Content-Type"
        const val CONTENT_LENGTH = "Content-Length"
        const val MPEG_TS_MIME_TYPE = "video/mp2t"
        const val MAX_SEGMENT_BYTES = 32 * 1024 * 1024
        const val DEFAULT_CAPACITY = 1024 * 1024
        const val READ_CHUNK_BYTES = 64 * 1024
    }
}
